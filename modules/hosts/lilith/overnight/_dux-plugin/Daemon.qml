import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Reads the unit's state once for every widget instance and shares it as the
// "active" global variable, as the HDR toggle's daemon does.
PluginComponent {
    id: root

    readonly property string pid: "overnight"

    // Also catches the unit being started or stopped from a terminal.
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    // The widgets bump "refresh" after switching.
    Connections {
        target: PluginService
        function onGlobalVarChanged(pluginId, varName) {
            if (pluginId === root.pid && varName === "refresh")
                root.poll();
        }
    }

    function poll() {
        // is-active exits non-zero for an inactive unit, so only its output counts.
        Proc.runCommand(`${pid}.status`, ["systemctl", "--user", "is-active", "overnight.service"], stdout => {
            const active = stdout.trim() === "active";
            if (PluginService.getGlobalVar(root.pid, "active", false) !== active)
                PluginService.setGlobalVar(root.pid, "active", active);
        }, 0);
    }
}
