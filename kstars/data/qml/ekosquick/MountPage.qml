/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Mount position, goto by name, park and tracking.
ColumnLayout {
    spacing: Theme.padding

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
