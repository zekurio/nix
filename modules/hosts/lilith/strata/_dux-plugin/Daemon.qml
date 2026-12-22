import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Polls strata-ctl once for every bar, popout, and control center instance and
// shares status and inventory through PluginService global vars.
PluginComponent {
    id: root

    readonly property string pid: "strata"
    readonly property string ctl: "/run/current-system/sw/bin/strata-ctl"
    property string lastState: "off"
    property bool wasDownloading: false

    // `dms ipc call strata status` prints "off", "loading", or "ready".
    IpcHandler {
        target: "strata"

        function status(): string {
            return root.lastState;
        }
    }

    // Poll faster while a model is loading or downloading.
    Timer {
        interval: (root.lastState === "loading" || root.wasDownloading) ? 2000 : 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pollStatus()
    }

    Component.onCompleted: {
        root.pollInventory();
    }

    Connections {
        target: PluginService
        function onGlobalVarChanged(pluginId, varName) {
            if (pluginId !== root.pid)
                return;
            if (varName === "refresh")
                root.pollStatus();
            else if (varName === "refreshInventory")
                root.pollInventory();
        }
    }

    function pollStatus() {
        Proc.runCommand(`${pid}.status`, [ctl, "status"], (stdout, exitCode) => {
            if (exitCode !== 0 || !stdout.trim())
                return;
            try {
                const data = JSON.parse(stdout);
                const state = data.state || "off";
                const downloading = !!(data.download && data.download.active);
                const finishedDownload = root.wasDownloading && !downloading;
                root.lastState = state;
                root.wasDownloading = downloading;
                PluginService.setGlobalVar(root.pid, "status", data);
                if (finishedDownload)
                    root.pollInventory();
            } catch (e) {}
        }, 0);
    }

    function pollInventory() {
        PluginService.setGlobalVar(root.pid, "inventoryLoading", true);
        Proc.runCommand(`${pid}.inventory`, [ctl, "inventory"], (stdout, exitCode) => {
            PluginService.setGlobalVar(root.pid, "inventoryLoading", false);
            if (exitCode !== 0 || !stdout.trim())
                return;
            try {
                const data = JSON.parse(stdout);
                PluginService.setGlobalVar(root.pid, "inventory", data);
            } catch (e) {}
        }, 0, 15000);
    }
}
