/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// Plate solving (capture and solve, then sync or slew to the target, and the last solution), and the polar
// alignment assistant.
ColumnLayout {
    spacing: Theme.padding

    readonly property var align: ekos.align

    RowLayout {
        spacing: 8

        Repeater {
            model: [qsTr("Plate solving"), qsTr("Polar alignment")]
            delegate: ActionButton {
                required property string modelData
                required property int index
                text: modelData
                kind: tabs.currentIndex === index ? "primary" : "normal"
                onClicked: tabs.currentIndex = index
            }
        }
    }

    StackLayout {
        id: tabs
        Layout.fillWidth: true
        Layout.fillHeight: true

    RowLayout {
        spacing: Theme.padding

    Card {
        title: qsTr("Latest frame")
        Layout.fillWidth: true
        Layout.fillHeight: true

        PreviewImage {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    ColumnLayout {
        spacing: Theme.padding
        Layout.preferredWidth: 380
        Layout.maximumWidth: 420
        Layout.fillHeight: true

        Card {
            title: qsTr("Plate solving")
            status: align.statusText
            statusColor: align.busy ? Theme.warning : Theme.textMuted
            available: align.available
            Layout.fillWidth: true

            Text {
                text: qsTr("AFTER SOLVING")
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
                font.letterSpacing: 0.8
            }

            ButtonGroup { id: actionGroup }

            Repeater {
                model: [
                    { action: AlignBridge.SyncAction, label: qsTr("Sync the mount") },
                    { action: AlignBridge.SlewToTargetAction, label: qsTr("Sync, then slew to the target") },
                    { action: AlignBridge.NothingAction, label: qsTr("Only solve") }
                ]
                delegate: RadioButton {
                    id: choice
                    required property var modelData
                    ButtonGroup.group: actionGroup
                    checked: align.solverAction === modelData.action
                    enabled: !align.busy
                    onClicked: align.solverAction = modelData.action
                    spacing: 10
                    indicator: Rectangle {
                        x: choice.leftPadding
                        y: (choice.height - height) / 2
                        implicitWidth: 18
                        implicitHeight: 18
                        radius: 9
                        color: "transparent"
                        border.width: 2
                        border.color: choice.checked ? Theme.accent : Theme.border
                        opacity: choice.enabled ? 1.0 : 0.5

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.accent
                            visible: choice.checked
                        }
                    }
                    contentItem: Text {
                        text: choice.modelData.label
                        color: Theme.text
                        font.pixelSize: Theme.fontNormal
                        leftPadding: choice.indicator.width + choice.spacing
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            ActionButton {
                text: align.busy ? qsTr("Abort") : qsTr("Capture & Solve")
                kind: align.busy ? "danger" : "primary"
                onClicked: align.busy ? align.abort() : align.captureAndSolve()
                Layout.fillWidth: true
            }
        }

        Card {
            title: qsTr("Last solution")
            available: align.available
            Layout.fillWidth: true

            GridLayout {
                columns: 2
                columnSpacing: Theme.padding
                rowSpacing: Theme.spacing
                Layout.fillWidth: true

                ValueLabel { caption: qsTr("RA"); value: align.solutionRA; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Dec"); value: align.solutionDec; Layout.fillWidth: true }
                ValueLabel {
                    caption: qsTr("Position angle")
                    value: align.hasSolution ? align.positionAngle.toFixed(2) + "°" : ""
                    Layout.fillWidth: true
                }
                ValueLabel {
                    caption: qsTr("Pixel scale")
                    value: align.hasSolution ? align.pixelScale.toFixed(2) + "\"/px" : ""
                    Layout.fillWidth: true
                }
                ValueLabel { caption: qsTr("Field of view"); value: align.fieldOfView; Layout.fillWidth: true }
                ValueLabel {
                    caption: qsTr("Target error")
                    value: align.hasSolution ? align.targetError.toFixed(1) + "\"" : ""
                    Layout.fillWidth: true
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
    }

    PolarPanel {}
    }
}
