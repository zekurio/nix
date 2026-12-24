import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets

// Shared full view rendered inside both the bar popout and the Control Center
// detail page.
Item {
    id: panel

    required property var widgetRoot
    property bool showHeader: false

    readonly property var status: widgetRoot.status
    readonly property var inventory: widgetRoot.inventory
    readonly property bool inventoryLoading: widgetRoot.inventoryLoading
    readonly property string state: widgetRoot.state
    readonly property bool active: widgetRoot.active
    readonly property var download: status.download || null
    readonly property bool downloading: !!(download && download.active)
    readonly property var presets: inventory.presets || []
    readonly property var allModels: inventory.models || []
    readonly property var installedModels: allModels.filter(m => m.installed)

    property int tabIndex: 0
    property string searchQuery: ""
    property string expandedModelKey: ""
    property string selectedContext: "128k"

    readonly property var filteredCatalog: {
        const q = searchQuery.trim().toLowerCase();
        return allModels.filter(m => {
            if (q.length === 0)
                return m.verdict !== "no";
            const hay = `${m.title} ${m.family} ${m.model} ${m.about}`.toLowerCase();
            return hay.indexOf(q) !== -1;
        });
    }

    function formatContext(ctx) {
        if (!ctx || ctx <= 0)
            return "";
        return ctx >= 1024 ? `${Math.round(ctx / 1024)}K` : `${ctx}`;
    }

    function formatGib(mib) {
        return (mib / 1024).toFixed(1);
    }

    function verdictColor(verdict) {
        if (verdict === "fits")
            return Theme.primary;
        if (verdict === "tight")
            return Theme.warning;
        return Theme.surfaceVariantText;
    }

    function verdictLabel(verdict) {
        if (verdict === "fits")
            return "Fits";
        if (verdict === "tight")
            return "Tight";
        if (verdict === "slower")
            return "Slower";
        return "Too big";
    }

    DFlickable {
        anchors.fill: parent
        contentHeight: mainColumn.height
        clip: true

        Column {
            id: mainColumn
            width: parent.width
            spacing: CcMetrics.detailContentGap

            // Bar popout header (Control Center renders its own header bar).
            Item {
                visible: panel.showHeader
                width: parent.width
                height: Theme.buttonHeightXS

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS

                    DIcon {
                        name: "layers"
                        filled: panel.state === "ready"
                        color: panel.active ? Theme.primary : Theme.surfaceText
                        size: Theme.iconSizeLarge
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: "Strata"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                DActionButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Theme.buttonHeightXS
                    iconSize: Theme.iconSizeSmall
                    iconName: "sync"
                    iconColor: Theme.surfaceText
                    onClicked: panel.widgetRoot.refreshAll()
                }
            }

            // Primary server control + live telemetry
            CcGroup {
                CcToggleRow {
                    iconName: "layers"
                    iconColor: panel.active ? Theme.primary : Theme.surfaceText
                    text: {
                        if (panel.state === "ready")
                            return panel.status.model || "Running";
                        if (panel.state === "loading")
                            return "Loading model...";
                        return "Strata stopped";
                    }
                    description: {
                        const preset = panel.status.activePreset || "qwen4";
                        const parts = [`Preset: ${preset}`];
                        if (panel.status.maxContext > 0)
                            parts.push(panel.formatContext(panel.status.maxContext));
                        if (panel.status.vramTotalMib > 0)
                            parts.push(`VRAM ${panel.formatGib(panel.status.vramUsedMib)}/${panel.formatGib(panel.status.vramTotalMib)} GiB`);
                        return parts.join(" • ");
                    }
                    checked: panel.active
                    onToggled: () => panel.widgetRoot.toggle()
                }

                // Indeterminate progress bar while strata.service loads weights into VRAM
                Item {
                    visible: panel.state === "loading" && !panel.downloading
                    width: parent.width
                    height: loadingBarCol.implicitHeight

                    Column {
                        id: loadingBarCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: Theme.spacingXS

                        Rectangle {
                            id: srvIndetTrack
                            width: parent.width
                            height: 6
                            radius: 3
                            color: Theme.withAlpha(Theme.surfaceVariant, 0.45)
                            clip: true

                            Rectangle {
                                id: srvIndetThumb
                                width: Math.max(48, parent.width * 0.32)
                                height: parent.height
                                radius: parent.radius
                                color: Theme.primary

                                SequentialAnimation on x {
                                    running: srvIndetTrack.visible && panel.visible && CcMetrics.animationsEnabled
                                    loops: Animation.Infinite
                                    NumberAnimation {
                                        from: -srvIndetThumb.width
                                        to: srvIndetTrack.width
                                        duration: 1350
                                        easing.type: Easing.InOutCubic
                                    }
                                }
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: "Loading model layers into VRAM..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                        }
                    }
                }

                // Live speed + sparkline when serving
                Item {
                    visible: panel.state === "ready"
                    width: parent.width
                    height: metricsCol.implicitHeight + Theme.spacingM * 2

                    Column {
                        id: metricsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: CcMetrics.rowPaddingH
                        anchors.rightMargin: CcMetrics.rowPaddingH
                        spacing: Theme.spacingXS

                        Row {
                            width: parent.width
                            spacing: Theme.spacingM

                            StyledText {
                                id: decodeSpeedText
                                text: panel.status.lastDecodeTps > 0 ? `${panel.status.lastDecodeTps} tok/s` : "Idle"
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.SemiBold
                                color: Theme.primary
                            }

                            StyledText {
                                visible: panel.status.lastPromptTps > 0
                                text: `Prompt ${Math.round(panel.status.lastPromptTps)} tok/s`
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                anchors.baseline: decodeSpeedText.baseline
                            }

                            StyledText {
                                visible: panel.status.hitRate > 0
                                text: `Cache ${panel.status.hitRate}%`
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                anchors.baseline: decodeSpeedText.baseline
                            }
                        }

                        DSparkline {
                            visible: (panel.status.recentSpeeds || []).length >= 2
                            width: parent.width
                            height: 28
                            values: panel.status.recentSpeeds || []
                            lineColor: Theme.primary
                        }
                    }
                }

                // Quick actions strip
                Item {
                    width: parent.width
                    height: actionFlow.implicitHeight + Theme.spacingS * 2

                    Flow {
                        id: actionFlow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: CcMetrics.rowPaddingH
                        anchors.rightMargin: CcMetrics.rowPaddingH
                        spacing: Theme.spacingS

                        DButton {
                            text: "Monitor"
                            iconName: "terminal"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            enabled: panel.state === "ready"
                            onClicked: Quickshell.execDetached(["kitty", "-e", "strata", "monitor", "--url", "http://127.0.0.1:8080"])
                        }

                        DButton {
                            text: "Terminal setup"
                            iconName: "tune"
                            variant: "outlined"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: Quickshell.execDetached(["kitty", "-e", "strata", "launch"])
                        }
                    }
                }
            }

            // Active download / layer loading progress or last error
            CcGroup {
                visible: panel.downloading || !!(panel.download && panel.download.error)

                Item {
                    id: dlCard
                    width: parent.width
                    height: dlCol.implicitHeight

                    readonly property bool hasPct: panel.downloading && typeof panel.download.percent === "number" && !isNaN(panel.download.percent)
                    readonly property int pctValue: hasPct ? Math.max(0, Math.min(100, Math.round(panel.download.percent))) : 0
                    readonly property bool hasSize: panel.downloading && typeof panel.download.doneGb === "number" && typeof panel.download.totalGb === "number" && panel.download.totalGb > 0
                    readonly property string phaseTitle: {
                        if (!panel.download)
                            return "";
                        if (!panel.downloading)
                            return `Setup failed: ${panel.download.model || ""}`;
                        const phase = panel.download.phaseLabel || "Preparing";
                        return panel.download.model ? `${phase}: ${panel.download.model}` : phase;
                    }
                    readonly property string metricText: {
                        if (!panel.downloading)
                            return "";
                        if (hasPct && hasSize)
                            return `${panel.download.doneGb.toFixed(1)} / ${panel.download.totalGb.toFixed(1)} GB (${pctValue}%)`;
                        if (hasPct)
                            return `${pctValue}%`;
                        return "";
                    }

                    Column {
                        id: dlCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: Theme.spacingS

                        Row {
                            width: parent.width
                            spacing: Theme.spacingS

                            DLoadingIndicator {
                                id: dlSpinner
                                visible: panel.downloading && !dlCard.hasPct
                                running: visible && panel.visible
                                size: Theme.iconSizeSmall + 2
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                width: Math.max(0, parent.width - dlActionBtn.width - parent.spacing - (dlSpinner.visible ? dlSpinner.width + parent.spacing : 0) - (dlMetric.visible ? dlMetric.implicitWidth + parent.spacing : 0))
                                anchors.verticalCenter: parent.verticalCenter
                                text: dlCard.phaseTitle
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Medium
                                color: panel.downloading ? Theme.surfaceText : Theme.error
                                elide: Text.ElideRight
                            }

                            StyledText {
                                id: dlMetric
                                visible: dlCard.metricText.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: dlCard.metricText
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.primary
                            }

                            DActionButton {
                                id: dlActionBtn
                                buttonSize: Theme.buttonHeightXS
                                iconSize: Theme.iconSizeSmall
                                iconName: "close"
                                iconColor: Theme.surfaceText
                                onClicked: panel.downloading ? panel.widgetRoot.cancelDownload() : panel.widgetRoot.clearDownload()
                            }
                        }

                        // Determinate progress bar (downloading files/drafter/engine)
                        Rectangle {
                            id: detTrack
                            visible: panel.downloading && dlCard.hasPct
                            width: parent.width
                            height: 6
                            radius: 3
                            color: Theme.withAlpha(Theme.surfaceVariant, 0.45)
                            clip: true

                            Rectangle {
                                height: parent.height
                                radius: parent.radius
                                color: Theme.primary
                                width: Math.max(parent.height, parent.width * (dlCard.pctValue / 100.0))

                                Behavior on width {
                                    enabled: CcMetrics.animationsEnabled
                                    NumberAnimation {
                                        duration: 240
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }

                        // Indeterminate progress bar (checking, preparing, loading layers)
                        Rectangle {
                            id: indetTrack
                            visible: panel.downloading && !dlCard.hasPct
                            width: parent.width
                            height: 6
                            radius: 3
                            color: Theme.withAlpha(Theme.surfaceVariant, 0.45)
                            clip: true

                            Rectangle {
                                id: indetThumb
                                width: Math.max(48, parent.width * 0.32)
                                height: parent.height
                                radius: parent.radius
                                color: Theme.primary

                                SequentialAnimation on x {
                                    running: indetTrack.visible && panel.visible && CcMetrics.animationsEnabled
                                    loops: Animation.Infinite
                                    NumberAnimation {
                                        from: -indetThumb.width
                                        to: indetTrack.width
                                        duration: 1350
                                        easing.type: Easing.InOutCubic
                                    }
                                }
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: panel.downloading ? (panel.download.detail || "") : (panel.download ? panel.download.error : "")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Section switcher
            DFilterChips {
                width: parent.width
                currentIndex: panel.tabIndex
                showCounts: true
                model: [
                    {
                        "label": "Presets",
                        "count": panel.presets.length
                    },
                    {
                        "label": "Installed",
                        "count": panel.installedModels.length
                    },
                    {
                        "label": "Download",
                        "count": panel.filteredCatalog.length
                    }
                ]
                onSelectionChanged: index => panel.tabIndex = index
            }

            // Tab 0: Presets
            CcEmptyState {
                visible: panel.tabIndex === 0 && panel.presets.length === 0
                iconName: "tune"
                title: "No saved presets yet"
            }

            CcGroup {
                visible: panel.tabIndex === 0 && panel.presets.length > 0

                Repeater {
                    model: panel.presets

                    CcListRow {
                        id: presetRow
                        required property var modelData

                        readonly property bool isSelected: modelData.name === (panel.status.activePreset || "")
                        readonly property bool isRunning: isSelected && panel.active

                        active: isSelected
                        title: modelData.name
                        subtitle: {
                            const parts = [`${modelData.family} ${modelData.model}`];
                            if (modelData.context > 0)
                                parts.push(panel.formatContext(modelData.context));
                            if (modelData.vision)
                                parts.push(`vision ${modelData.vision}`);
                            return parts.join(" • ");
                        }
                        trailingBadge: isRunning ? (panel.state === "ready" ? "Running" : "Loading") : (isSelected ? "Selected" : "")
                        trailingBadgeColor: isRunning ? Theme.primary : Theme.surfaceVariantText
                        clickable: true
                        onClicked: panel.widgetRoot.switchPreset(modelData.name)

                        leading: CcStatusDot {
                            color: presetRow.isRunning ? Theme.primary : Theme.surfaceVariantText
                        }

                        DActionButton {
                            visible: panel.presets.length > 1 && !presetRow.isRunning
                            anchors.verticalCenter: parent.verticalCenter
                            buttonSize: Theme.buttonHeightXS
                            iconSize: Theme.iconSizeSmall
                            iconName: "delete_outline"
                            iconColor: Theme.surfaceVariantText
                            onClicked: panel.widgetRoot.deletePreset(presetRow.modelData.name)
                        }
                    }
                }
            }

            // Tab 1: Installed models
            CcEmptyState {
                visible: panel.tabIndex === 1 && panel.installedModels.length === 0
                iconName: "inventory_2"
                title: panel.inventoryLoading ? "Loading models..." : "No installed models"
            }

            CcGroup {
                visible: panel.tabIndex === 1 && panel.installedModels.length > 0

                Repeater {
                    model: panel.installedModels

                    CcListRow {
                        id: instRow
                        required property var modelData

                        title: modelData.title
                        subtitle: {
                            const parts = [panel.verdictLabel(modelData.verdict)];
                            if (modelData.needVramGb > 0)
                                parts.push(`VRAM ~${modelData.needVramGb} GB`);
                            if (modelData.needRamGb > 0)
                                parts.push(`RAM ~${modelData.needRamGb} GB`);
                            return parts.join(" • ");
                        }
                        trailingBadge: "Installed"
                        trailingBadgeColor: Theme.primary
                        clickable: true
                        onClicked: panel.widgetRoot.downloadModel(modelData.family, modelData.model, panel.selectedContext)

                        DActionButton {
                            anchors.verticalCenter: parent.verticalCenter
                            buttonSize: Theme.buttonHeightXS
                            iconSize: Theme.iconSizeSmall
                            iconName: "play_arrow"
                            iconColor: Theme.primary
                            enabled: !panel.downloading
                            onClicked: panel.widgetRoot.downloadModel(instRow.modelData.family, instRow.modelData.model, panel.selectedContext)
                        }
                    }
                }
            }

            // Tab 2: Download catalog
            DSearchField {
                visible: panel.tabIndex === 2
                width: parent.width
                placeholderText: panel.inventory.diskFreeGb > 0 ? `Search models (${panel.inventory.diskFreeGb} GB free)...` : "Search models..."
                text: panel.searchQuery
                onTextEdited: panel.searchQuery = text
            }

            CcEmptyState {
                visible: panel.tabIndex === 2 && panel.filteredCatalog.length === 0
                iconName: "search_off"
                title: panel.inventoryLoading ? "Loading catalog..." : "No matching models"
            }

            CcGroup {
                visible: panel.tabIndex === 2 && panel.filteredCatalog.length > 0

                Repeater {
                    model: panel.filteredCatalog

                    CcListRow {
                        id: catRow
                        required property var modelData

                        readonly property string rowKey: `${modelData.family}:${modelData.model}`
                        readonly property bool isExpanded: panel.expandedModelKey === rowKey

                        title: modelData.title
                        subtitle: {
                            const parts = [];
                            if (modelData.installed)
                                parts.push("Installed");
                            else if (modelData.downloadGb > 0)
                                parts.push(`${modelData.downloadGb} GB`);
                            if (modelData.images)
                                parts.push("vision");
                            if (modelData.recommended)
                                parts.push("recommended");
                            return parts.join(" • ");
                        }
                        trailingBadge: panel.verdictLabel(modelData.verdict)
                        trailingBadgeColor: panel.verdictColor(modelData.verdict)
                        clickable: true
                        onClicked: panel.expandedModelKey = isExpanded ? "" : rowKey

                        body: Column {
                            width: parent.width
                            spacing: Theme.spacingS
                            visible: catRow.isExpanded

                            StyledText {
                                width: parent.width
                                visible: (catRow.modelData.about || "").length > 0
                                text: catRow.modelData.about || ""
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                wrapMode: Text.WordWrap
                            }

                            Row {
                                width: parent.width
                                spacing: Theme.spacingS

                                DDropdown {
                                    anchors.verticalCenter: parent.verticalCenter
                                    compactMode: true
                                    dropdownWidth: 96
                                    currentValue: panel.selectedContext
                                    options: ["32k", "64k", "128k", "256k"]
                                    onValueChanged: value => panel.selectedContext = value
                                }

                                DButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: catRow.modelData.installed ? "Launch preset" : "Download & launch"
                                    iconName: catRow.modelData.installed ? "play_arrow" : "download"
                                    variant: "filled"
                                    buttonHeight: Theme.buttonHeightXS
                                    enabled: !panel.downloading
                                    onClicked: {
                                        panel.widgetRoot.downloadModel(catRow.modelData.family, catRow.modelData.model, panel.selectedContext);
                                        panel.expandedModelKey = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
