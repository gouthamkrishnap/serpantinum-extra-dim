import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables

SettingsCard {
    id: card

    Repeater {
        model: card.plugin.main ? card.plugin.main.screens : []

        SettingsGroup {
            id: group

            required property string modelData
            readonly property string screenName: modelData
            readonly property var saved: (card.plugin.main ? card.plugin.main.outputs[screenName] : null) || ({})
            readonly property bool dimOn: saved.on === true
            readonly property int level: saved.level !== undefined ? saved.level : 50
            readonly property bool allowed: card.plugin.permissions.has("exec")
            readonly property string problem: !allowed ? card.plugin.t("no_exec", "Allow running programs to use this")
                : card.plugin.main && card.plugin.main.missing ? card.plugin.t("missing", "Not installed:") + " " + card.plugin.main.missing : ""
            property int pending: 50

            function apply(on, value) {
                delay.stop();
                if (card.plugin.main) card.plugin.main.set(screenName, on, value);
            }

            rootObj: card.rootObj
            settingId: "extradim_" + screenName
            section: screenName
            searchKeywords: "extra dim brightness darker night " + screenName
            icon: "󰃞"
            iconTextColor: card.plugin.theme.subtext0
            title: card.plugin.t("title", "Extra dim") + " · " + screenName
            description: problem || card.plugin.t("desc", "Dim the screen below its lowest brightness")
            expanded: dimOn

            PluginSwitch {
                id: toggle
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                enabled: group.allowed
                onToggled: c => {
                    const value = delay.running ? group.pending : group.level;
                    group.apply(c, c && value === 0 ? 50 : value);
                }

                Binding {
                    target: toggle
                    property: "checked"
                    value: group.dimOn
                }
            }

            subSettings: [
                SettingsRow {
                    rootObj: card.rootObj
                    settingId: "extradim_level_" + group.screenName
                    section: group.screenName
                    baseColor: Qt.alpha(card.plugin.theme.surface1, 0.35)
                    icon: "󰃟"
                    title: card.plugin.t("intensity", "Intensity")
                    description: card.plugin.t("intensity_desc", "How much darker the screen gets")

                    PluginSlider {
                        id: slider
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: card.plugin.s(220)
                        enabled: group.allowed
                        defaultValue: 50
                        from: 0
                        to: 100
                        stepSize: 1
                        showValueBubble: true
                        valueFormatter: v => Math.round(v) + "%"
                        onMoved: val => {
                            group.pending = Math.round(val);
                            delay.restart();
                        }
                        onDragFinished: if (delay.running) group.apply(group.dimOn, group.pending)

                        Binding {
                            target: slider
                            property: "value"
                            value: group.level
                        }

                        Timer {
                            id: delay
                            interval: 100
                            onTriggered: group.apply(group.dimOn, group.pending)
                        }
                    }
                }
            ]
        }
    }
}
