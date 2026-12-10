/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Focusing: autofocus, single frames, a loop of frames to focus by hand and manual moves, with the focus frame
// and its stars, the HFR history and the autofocus curve; and the autofocus settings.
ColumnLayout {
    spacing: Theme.padding

    readonly property var focuser: ekos.focus

    RowLayout {
        spacing: 8

        Repeater {
            model: [qsTr("Focus"), qsTr("Settings"), qsTr("Live view")]
            delegate: ActionButton {
                required property string modelData
                required property int index
                text: modelData
                kind: tabs.currentIndex === index ? "primary" : "normal"
                onClicked: tabs.currentIndex = index
            }
        }
        Text {
            visible: tabs.currentIndex === 1 && focuser.train !== ""
            text: qsTr("Optical train: %1").arg(focuser.train)
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            Layout.leftMargin: Theme.spacing
        }
    }

    StackLayout {
        id: tabs
        Layout.fillWidth: true
        Layout.fillHeight: true

    RowLayout {
        spacing: Theme.padding

        ScrollView {
            id: focusSide
            clip: true
            contentWidth: availableWidth
            Layout.preferredWidth: 380
            Layout.fillHeight: true
            Layout.preferredHeight: 0

            ColumnLayout {
                width: focusSide.availableWidth
                spacing: Theme.padding

                Card {
                    title: qsTr("Focus")
                    status: focuser.statusText
                    statusColor: focuser.busy ? Theme.warning : Theme.textMuted
                    available: focuser.available
                    Layout.fillWidth: true

                    GridLayout {
                        columns: 2
                        columnSpacing: Theme.padding
                        rowSpacing: Theme.spacing
                        Layout.fillWidth: true

                        ValueLabel {
                            caption: qsTr("HFR")
                            value: focuser.hfr > 0 ? focuser.hfr.toFixed(2) : ""
                            large: true
                            Layout.fillWidth: true
                        }
                        ValueLabel {
                            caption: qsTr("Position")
                            value: focuser.position > 0 ? String(focuser.position) : ""
                            large: true
                            Layout.fillWidth: true
                        }
                        ValueLabel {
                            caption: qsTr("Temperature")
                            value: focuser.hasTemperature ? focuser.temperature.toFixed(1) + " °C" : ""
                            Layout.fillWidth: true
                        }
                        ValueLabel {
                            visible: focuser.trains.length <= 1
                            caption: qsTr("Optical train")
                            value: focuser.train
                            Layout.fillWidth: true
                        }
                        ColumnLayout {
                            // With several focusers, choose the train to work on.
                            visible: focuser.trains.length > 1
                            spacing: 2
                            Layout.fillWidth: true

                            FieldLabel { text: qsTr("Optical train") }
                            ChoiceBox {
                                model: focuser.trains
                                currentIndex: Math.max(0, Array.from(focuser.trains).indexOf(focuser.train))
                                enabled: !focuser.busy
                                onActivated: function(index) { focuser.train = focuser.trains[index] }
                                Layout.fillWidth: true
                            }
                        }
                    }

                    ActionButton {
                        text: focuser.autofocusRunning ? qsTr("Abort autofocus") : qsTr("Autofocus")
                        kind: focuser.autofocusRunning ? "danger" : "primary"
                        enabled: focuser.autofocusRunning || !focuser.busy
                        onClicked: focuser.autofocusRunning ? focuser.abort() : focuser.autoFocus()
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: Theme.spacing
                        Layout.fillWidth: true

                        ActionButton {
                            text: qsTr("One frame")
                            enabled: !focuser.busy
                            onClicked: focuser.capture()
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                        ActionButton {
                            text: qsTr("Loop")
                            kind: focuser.framing ? "primary" : "normal"
                            enabled: !focuser.busy
                            onClicked: focuser.startFraming()
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                        ActionButton {
                            text: qsTr("Stop")
                            enabled: focuser.busy && !focuser.autofocusRunning
                            onClicked: focuser.abort()
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                    }
                    Text {
                        text: qsTr("Loop captures frames until Stop: turn the focus by hand and watch the HFR fall.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontSmall
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: text !== ""
                        text: focuser.lastResult
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontSmall
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                Card {
                    title: qsTr("Move focuser")
                    available: focuser.available
                    Layout.fillWidth: true

                    Text {
                        text: qsTr("Steps for each move; leave empty for the step size set in Ekos.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontSmall
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: Theme.spacing
                        Layout.fillWidth: true

                        InputField {
                            id: stepsField
                            placeholderText: qsTr("Steps")
                            validator: IntValidator { bottom: 1; top: 1000000 }
                            inputMethodHints: Qt.ImhDigitsOnly
                            Layout.preferredWidth: 110
                        }
                        ActionButton {
                            text: qsTr("◀ In")
                            enabled: !focuser.busy
                            onClicked: focuser.focusIn(parseInt(stepsField.text) || 0)
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                        ActionButton {
                            text: qsTr("Out ▶")
                            enabled: !focuser.busy
                            onClicked: focuser.focusOut(parseInt(stepsField.text) || 0)
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                    }
                }

                Card {
                    title: qsTr("HFR history")
                    available: focuser.available
                    Layout.fillWidth: true

                    LineChart {
                        values: focuser.history
                        decimals: 1
                        Layout.fillWidth: true
                        Layout.preferredHeight: 130
                    }
                }

                Card {
                    title: qsTr("Autofocus curve")
                    available: focuser.available
                    Layout.fillWidth: true

                    FocusCurve {
                        points: focuser.curve
                        Layout.fillWidth: true
                        Layout.preferredHeight: 180
                    }
                }
            }
        }

        Card {
            title: qsTr("Focus frame")
            status: focuser.hfr > 0 ? qsTr("HFR %1").arg(focuser.hfr.toFixed(2)) : ""
            Layout.fillWidth: true
            Layout.fillHeight: true

            PreviewImage {
                frame: focuser.image
                showStars: true
                emptyText: qsTr("Capture a frame, or start the loop")
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }

    ScrollView {
        id: settingsView
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: settingsView.availableWidth
            spacing: Theme.padding

            Text {
                visible: !focuser.available || focuser.settings.length === 0
                text: qsTr("Connect a focuser to change its autofocus settings.")
                color: Theme.textMuted
                font.pixelSize: Theme.fontNormal
            }
            Text {
                visible: focusSettings.message !== ""
                text: focusSettings.message
                color: Theme.danger
                font.pixelSize: Theme.fontSmall
                Layout.fillWidth: true
            }
            SettingsForm {
                id: focusSettings
                fields: focuser.settings
                target: focuser
                editable: !focuser.busy && !focuser.autofocusRunning
                Layout.fillWidth: true
            }
        }
    }

    LiveView {}
    }
}
