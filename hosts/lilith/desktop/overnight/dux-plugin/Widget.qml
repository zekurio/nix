import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    PluginGlobalVar {
        id: shared
        varName: "active"
        defaultValue: false
    }

    readonly property bool active: shared.value
    property bool busy: false

    function toggle() {
        if (busy)
            return;
        busy = true;
        const start = !active;
        const cmdId = `overnight.switch.${Date.now()}.${Math.random()}`;
        // Returns once the LEDs have switched, which takes about two seconds.
        Proc.runCommand(cmdId, ["systemctl", "--user", start ? "start" : "stop", "overnight.service"], (stdout, exitCode) => {
            root.busy = false;
            PluginService.setGlobalVar("overnight", "refresh", Date.now());
            if (exitCode !== 0) {
                ToastService.showError(`Could not turn overnight mode ${start ? "on" : "off"}`);
                return;
            }
            // Input turns the monitor back on but leaves overnight mode on, so
            // a bumped desk or an agent moving the pointer does not end the
            // run. DMS's idle timeout turns the monitor off again.
            if (start)
                IdleService.requestMonitorOff();
        }, 0, 30000);
    }

    ccWidgetIcon: "bedtime"
    ccWidgetPrimaryText: "Overnight"
    ccWidgetSecondaryText: active ? "LEDs off, staying awake" : "Off"
    ccWidgetIsActive: active

    onCcWidgetToggled: toggle()

    pillClickAction: () => toggle()

    horizontalBarPill: Component {
        DIcon {
            name: "bedtime"
            filled: root.active
            color: root.active ? Theme.primary : Theme.surfaceVariantText
            size: root.iconSize
        }
    }

    verticalBarPill: Component {
        DIcon {
            name: "bedtime"
            filled: root.active
            color: root.active ? Theme.primary : Theme.surfaceVariantText
            size: root.iconSize
        }
    }
}
