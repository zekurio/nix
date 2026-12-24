import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    readonly property string ctl: "/run/current-system/sw/bin/strata-ctl"

    PluginGlobalVar {
        id: statusVar
        varName: "status"
        defaultValue: ({
                "unitActive": false,
                "state": "off",
                "activePreset": "qwen4",
                "model": "",
                "maxContext": 0,
                "vramUsedMib": 0,
                "vramTotalMib": 0,
                "lastDecodeTps": 0,
                "lastPromptTps": 0,
                "hitRate": 0,
                "recentSpeeds": [],
                "download": null
            })
    }

    PluginGlobalVar {
        id: inventoryVar
        varName: "inventory"
        defaultValue: ({
                "activePreset": "qwen4",
                "diskFreeGb": 0,
                "presets": [],
                "models": []
            })
    }

    PluginGlobalVar {
        id: inventoryLoadingVar
        varName: "inventoryLoading"
        defaultValue: false
    }

    readonly property var status: statusVar.value || ({})
    readonly property var inventory: inventoryVar.value || ({})
    readonly property bool inventoryLoading: !!inventoryLoadingVar.value
    readonly property string state: status.state || "off"
    readonly property bool active: state !== "off"
    readonly property var download: status.download || null
    readonly property bool downloading: !!(download && download.active)
    property bool busy: false

    function refreshStatus() {
        PluginService.setGlobalVar("strata", "refresh", Date.now());
    }

    function refreshAll() {
        PluginService.setGlobalVar("strata", "refresh", Date.now());
        PluginService.setGlobalVar("strata", "refreshInventory", Date.now());
    }

    function runAction(args, errorMsg, okMsg, refreshInv) {
        if (busy)
            return;
        busy = true;
        const cmdId = `strata.act.${Date.now()}.${Math.random()}`;
        Proc.runCommand(cmdId, [ctl].concat(args), (stdout, exitCode) => {
            root.busy = false;
            if (exitCode !== 0)
                ToastService.showError(errorMsg);
            else if (okMsg)
                ToastService.showInfo(okMsg);
            if (refreshInv)
                root.refreshAll();
            else
                root.refreshStatus();
        }, 0, 45000);
    }

    function toggle() {
        const start = !active;
        runAction([start ? "start" : "stop"], `Could not ${start ? "start" : "stop"} Strata`, "", false);
    }

    function switchPreset(name) {
        runAction(["switch", name], `Could not switch to preset ${name}`, `Loading preset ${name}`, true);
    }

    function deletePreset(name) {
        runAction(["delete-preset", name], `Could not delete preset ${name}`, "", true);
    }

    function downloadModel(family, model, context) {
        runAction(["download", family, model, context || "128k"], `Could not start download for ${model}`, `Preparing ${model}...`, false);
    }

    function cancelDownload() {
        runAction(["cancel-download"], "Could not cancel download", "Download cancelled", true);
    }

    function clearDownload() {
        runAction(["clear-download"], "Could not clear download status", "", false);
    }

    ccWidgetIcon: "layers"
    ccWidgetPrimaryText: "Strata"
    ccWidgetSecondaryText: {
        if (downloading) {
            const phase = download.phaseLabel || "Working";
            const hasPct = typeof download.percent === "number" && !isNaN(download.percent);
            return hasPct ? `${phase} ${download.percent}%` : `${phase}...`;
        }
        if (state === "ready") {
            const preset = status.activePreset || status.model || "Running";
            return status.lastDecodeTps > 0 ? `${preset} • ${status.lastDecodeTps} tok/s` : preset;
        }
        if (state === "loading")
            return "Loading model...";
        return "Off";
    }
    ccWidgetIsActive: active

    onCcWidgetToggled: toggle()
    onCcWidgetExpanded: refreshAll()

    // Left-click on the bar pill opens the full popout; right-click toggles.
    pillRightClickAction: () => toggle()

    popoutWidth: 440
    popoutHeight: 540
    popoutContent: Component {
        StrataPanel {
            widgetRoot: root
            showHeader: true
            implicitHeight: 520
            height: implicitHeight
        }
    }

    ccDetailHeight: 460
    ccDetailContent: Component {
        Item {
            readonly property string title: "Strata"
            readonly property Item headerActions: DActionButton {
                buttonSize: Theme.iconButtonSize
                iconSize: Theme.iconSize
                iconName: "sync"
                iconColor: Theme.surfaceText
                Accessible.name: "Refresh"
                onClicked: root.refreshAll()
            }

            StrataPanel {
                anchors.fill: parent
                widgetRoot: root
                showHeader: false
            }
        }
    }

    ccExpandedContent: Component {
        CcTileActions {
            actions: (root.inventory.presets || []).map(p => ({
                        text: p.name,
                        icon: "layers",
                        active: root.active && p.name === (root.status.activePreset || ""),
                        enabled: !root.busy,
                        trigger: () => root.switchPreset(p.name)
                    }))
        }
    }

    horizontalBarPill: Component {
        DIcon {
            name: "layers"
            filled: root.state === "ready"
            color: (root.active || root.downloading) ? Theme.primary : Theme.surfaceVariantText
            opacity: (root.state === "loading" || root.downloading) ? 0.55 : 1.0
            size: root.iconSize
        }
    }

    verticalBarPill: Component {
        DIcon {
            name: "layers"
            filled: root.state === "ready"
            color: (root.active || root.downloading) ? Theme.primary : Theme.surfaceVariantText
            opacity: (root.state === "loading" || root.downloading) ? 0.55 : 1.0
            size: root.iconSize
        }
    }
}
