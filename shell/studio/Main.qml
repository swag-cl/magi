/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

QQC2.ApplicationWindow {
    id: window

    // Two versions of the settings to compare: the one in use and the other one.
    property string slot: "A"
    property var slots: ({})

    function use(name: string): void {
        if (name === slot) {
            return;
        }
        const saved = Object.assign({}, slots);
        saved[slot] = sound.profile;
        slots = saved;
        slot = name;
        if (saved[name]) {
            sound.set(Object.assign({}, saved[name], { enabled: true }));
        }
    }

    visible: true
    width: Kirigami.Units.gridUnit * 52
    height: Kirigami.Units.gridUnit * 37
    minimumWidth: Kirigami.Units.gridUnit * 34
    minimumHeight: Kirigami.Units.gridUnit * 24
    title: i18nc("@title:window", "Sound Studio")
    color: Kirigami.Theme.backgroundColor

    MagiAudio {
        id: sound
        active: window.visible
        // Another output has other settings: A and B start again.
        readonly property string output: dsp?.output ?? ""
        onOutputChanged: {
            window.slots = {};
            window.slot = "A";
            curve.selected = -1;
        }
    }

    FileDialog {
        id: importer
        title: i18nc("@title:window", "Import an Equalizer")
        nameFilters: [i18nc("@item:inlistbox file filter", "AutoEq or Equalizer APO (%1)", "*.txt")]
        onAccepted: sound.command("import", decodeURIComponent(selectedFile.toString().replace("file://", "")))
    }

    QQC2.Popup {
        id: saver
        parent: saveButton
        y: parent.height + Kirigami.Units.smallSpacing
        x: parent.width - width
        padding: Kirigami.Units.largeSpacing
        onOpened: nameField.forceActiveFocus()

        function save(): void {
            if (nameField.text.trim() !== "") {
                sound.command("save", nameField.text.trim());
                nameField.text = "";
                close();
            }
        }

        RowLayout {
            QQC2.TextField {
                id: nameField
                placeholderText: i18nc("@info:placeholder", "Name of the preset")
                onAccepted: saver.save()
            }
            QQC2.Button {
                text: i18nc("@action:button", "Save")
                onClicked: saver.save()
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 2
                    text: sound.status.device ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                SignalPath {
                    Layout.fillWidth: true
                    audio: sound
                }
            }
            Segments {
                enabled: sound.enabled_
                value: window.slot
                options: [
                    { value: "A", text: "A", tip: i18nc("@info:tooltip", "Compare two versions of the settings") },
                    { value: "B", text: "B", tip: i18nc("@info:tooltip", "Compare two versions of the settings") },
                ]
                onChosen: value => window.use(value)
            }
            PC3.ToolButton {
                text: "Bypass"
                checkable: true
                checked: sound.bypass
                enabled: sound.enabled_
                onToggled: sound.setBypass(checked)
            }
            PC3.ToolButton {
                text: i18nc("@action:button", "Import…")
                onClicked: importer.open()
            }
            PC3.ToolButton {
                id: saveButton
                // Only when there is something of one's own to keep.
                visible: sound.enabled_ && (sound.profile?.preset ?? "") === "" || saver.visible
                text: i18nc("@action:button", "Save…")
                onClicked: saver.open()
            }
            PC3.Switch {
                checked: sound.enabled_
                Accessible.name: i18nc("@option:check", "Sound settings")
                onToggled: sound.set({ enabled: checked })
            }
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            contentItem: Flickable {
                contentHeight: column.implicitHeight
                clip: true

                ColumnLayout {
                    id: column
                    width: parent.width
                    spacing: Kirigami.Units.largeSpacing

                    SoundCard {
                        Layout.fillWidth: true

                        ColumnLayout {
                            width: parent.width
                            spacing: Kirigami.Units.largeSpacing

                            PresetPanel {
                                Layout.fillWidth: true
                                audio: sound
                            }
                            EqCurve {
                                id: curve
                                Layout.fillWidth: true
                                implicitHeight: Kirigami.Units.gridUnit * 14
                                audio: sound
                                editable: true
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.gridUnit * 2

                                EqBand {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    audio: sound
                                    curve: curve
                                }
                                ToneControls {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    audio: sound
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.largeSpacing

                        Repeater {
                            model: [["compressor", "limiter"], ["loudness", "spatial"]]

                            ColumnLayout {
                                id: side
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                spacing: Kirigami.Units.largeSpacing

                                Repeater {
                                    model: side.modelData

                                    SoundCard {
                                        id: card
                                        required property string modelData
                                        Layout.fillWidth: true
                                        SoundModule {
                                            width: parent.width
                                            audio: sound
                                            key: card.modelData
                                            pro: true
                                            collapsible: false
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
}
