/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Mount position, goto by name, manual moves, park and tracking.
ColumnLayout {
    id: page
    spacing: Theme.padding

    // A direction button of the move pad: the mount moves while it is held down.
    component PadButton: AbstractButton {
        id: padButton
        property string direction
        implicitWidth: 64
        implicitHeight: 52
        enabled: mount.available && !mount.parked
        text: direction
        onPressedChanged: mount.move(direction, pressed)
        onCanceled: mount.move(direction, false)

        background: Rectangle {
            radius: Theme.radius - 2
            color: padButton.pressed ? Theme.accent : padButton.hovered ? Theme.border : Theme.surfaceRaised
            border.color: Theme.border
            opacity: padButton.enabled ? 1 : 0.4
        }
        contentItem: Text {
            text: padButton.text
            color: padButton.pressed ? Theme.background : Theme.text
            font.pixelSize: Theme.fontLarge
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Never leave the mount moving when the page or the window goes away while a button is held.
    onVisibleChanged: if (!visible) mount.stopMoving()
    Connections {
        target: page.Window.window
        function onActiveChanged() {
            if (page.Window.window && !page.Window.window.active)
                mount.stopMoving()
        }
    }

    readonly property var mount: ekos.mount

    Card {
        title: qsTr("Position")
        status: mount.statusText
        statusColor: mount.tracking ? Theme.success : mount.slewing ? Theme.warning : Theme.textMuted
        available: mount.available
        Layout.fillWidth: true

        GridLayout {
            columns: 3
            columnSpacing: Theme.padding * 2
            rowSpacing: Theme.padding
            Layout.fillWidth: true

            ValueLabel { caption: qsTr("Right ascension"); value: mount.ra; large: true; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("Declination"); value: mount.dec; large: true; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("Hour angle"); value: mount.hourAngle; large: true; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("Altitude"); value: mount.alt; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("Azimuth"); value: mount.az; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("Pier side"); value: mount.pierSide; Layout.fillWidth: true }
        }
    }

    RowLayout {
        spacing: Theme.padding
        Layout.fillWidth: true

        Card {
            title: qsTr("Go to")
            available: mount.available
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop

            Text {
                text: qsTr("Object name, as in the KStars catalogs: M 42, NGC 7000, Vega…")
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                TextField {
                    id: targetField
                    placeholderText: qsTr("Target")
                    color: Theme.text
                    placeholderTextColor: Theme.textMuted
                    font.pixelSize: Theme.fontNormal
                    implicitHeight: 40
                    Layout.fillWidth: true
                    background: Rectangle {
                        radius: Theme.radius - 2
                        color: Theme.surfaceRaised
                        border.color: targetField.activeFocus ? Theme.accent : Theme.border
                    }
                    onAccepted: goButton.go()
                }
                ActionButton {
                    id: goButton
                    text: qsTr("Slew")
                    kind: "primary"
                    enabled: targetField.text.trim() !== "" && !mount.parked
                    onClicked: go()

                    function go() {
                        if (!enabled)
                            return
                        if (!mount.gotoTarget(targetField.text))
                            gotoError.text = qsTr("Unknown object: %1").arg(targetField.text.trim())
                        else
                            gotoError.text = ""
                    }
                }
            }
            Text {
                id: gotoError
                visible: text !== ""
                color: Theme.danger
                font.pixelSize: Theme.fontSmall
            }
        }

        Card {
            title: qsTr("Move")
            available: mount.available
            unavailableText: qsTr("Connect the mount to move it")
            Layout.preferredWidth: 250
            Layout.alignment: Qt.AlignTop

            Text {
                text: qsTr("Hold a direction down to move.")
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
                Layout.fillWidth: true
            }
            GridLayout {
                columns: 3
                rowSpacing: 6
                columnSpacing: 6
                Layout.alignment: Qt.AlignHCenter

                Item { implicitWidth: 64; implicitHeight: 52 }
                PadButton { direction: "N" }
                Item { implicitWidth: 64; implicitHeight: 52 }
                PadButton { direction: "W" }
                ActionButton {
                    text: "■"
                    kind: "danger"
                    implicitWidth: 64
                    implicitHeight: 52
                    onClicked: {
                        mount.stopMoving()
                        mount.abort()
                    }
                }
                PadButton { direction: "E" }
                Item { implicitWidth: 64; implicitHeight: 52 }
                PadButton { direction: "S" }
                Item { implicitWidth: 64; implicitHeight: 52 }
            }

            FieldLabel { text: qsTr("Speed"); visible: mount.slewRates.length > 0 }
            ChoiceBox {
                visible: mount.slewRates.length > 0
                model: mount.slewRates
                currentIndex: mount.slewRate
                onActivated: function(index) { mount.slewRate = index }
                Layout.fillWidth: true
            }
        }

        Card {
            title: qsTr("Control")
            available: mount.available
            Layout.preferredWidth: 360
            Layout.alignment: Qt.AlignTop

            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                Text {
                    text: qsTr("Tracking")
                    color: Theme.text
                    font.pixelSize: Theme.fontNormal
                    Layout.fillWidth: true
                }
                Switch {
                    id: trackingSwitch
                    checked: mount.tracking
                    enabled: !mount.parked
                    onToggled: {
                        mount.setTracking(checked)
                        // Toggling replaced the binding: follow the mount again, which confirms the change.
                        checked = Qt.binding(function() { return mount.tracking })
                    }
                }
            }
            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ActionButton {
                    text: mount.parked ? qsTr("Unpark") : qsTr("Park")
                    enabled: mount.canPark
                    onClicked: mount.parked ? mount.unpark() : mount.park()
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: qsTr("Stop")
                    kind: "danger"
                    onClicked: mount.abort()
                    Layout.fillWidth: true
                }
            }
        }
    }

    Item { Layout.fillHeight: true }
}
