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
            font.weight: Font.DemiBold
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

        ColumnLayout {
            spacing: Theme.padding
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop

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
                        // Plan the object for tonight instead of going there now.
                        text: qsTr("Schedule")
                        enabled: targetField.text.trim() !== ""
                        onClicked: Nav.planTarget(targetField.text.trim())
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
                Layout.fillWidth: true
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
                    ToggleSwitch {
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
                        // No question: stopping the mount must be immediate.
                        text: qsTr("Stop mount")
                        kind: "danger"
                        onClicked: mount.abort()
                        Layout.fillWidth: true
                    }
                }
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
            id: safetyCard
            title: qsTr("Meridian flip and limits")
            status: mount.flipStatus
            available: mount.available
            Layout.preferredWidth: 400
            Layout.alignment: Qt.AlignTop

            readonly property var safety: mount.safety

            // Writes a number field, then shows the value the mount kept.
            function setNumber(key, field) {
                const value = Number(field.text.replace(",", "."))
                if (field.text !== "" && !isNaN(value) && value !== safety[key])
                    mount.setSafety(key, value)
                field.text = Number(safetyCard.safety[key]).toFixed(key === "maxHourAngle" ? 2 : 1)
            }

            ColumnLayout {
                spacing: Theme.padding
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 6
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop

                    CheckRow {
                        text: qsTr("Meridian flip")
                        hint: qsTr("Flip when the target passes the meridian")
                        checked: safetyCard.safety.flip === true
                        onToggled: mount.setSafety("flip", checked)
                        Layout.fillWidth: true
                    }
                    FieldLabel { text: qsTr("Degrees past the meridian") }
                    InputField {
                        id: flipField
                        text: Number(safetyCard.safety.flipOffset || 0).toFixed(1)
                        enabled: safetyCard.safety.flip === true
                        validator: RegularExpressionValidator { regularExpression: /[0-9]{0,3}([.,][0-9]*)?/ }
                        onEditingFinished: safetyCard.setNumber("flipOffset", flipField)
                        Layout.fillWidth: true
                    }
                }

                ColumnLayout {
                    spacing: 6
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop

                    CheckRow {
                        text: qsTr("Altitude limits")
                        hint: qsTr("Stop the mount outside these altitudes")
                        checked: safetyCard.safety.altitudeLimits === true
                        onToggled: mount.setSafety("altitudeLimits", checked)
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: Theme.spacing
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 6
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            FieldLabel { text: qsTr("Minimum (°)") }
                            InputField {
                                id: minAltField
                                text: Number(safetyCard.safety.minAltitude || 0).toFixed(1)
                                enabled: safetyCard.safety.altitudeLimits === true
                                validator: RegularExpressionValidator { regularExpression: /-?[0-9]{0,2}([.,][0-9]*)?/ }
                                onEditingFinished: safetyCard.setNumber("minAltitude", minAltField)
                                Layout.fillWidth: true
                            }
                        }
                        ColumnLayout {
                            spacing: 6
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            FieldLabel { text: qsTr("Maximum (°)") }
                            InputField {
                                id: maxAltField
                                text: Number(safetyCard.safety.maxAltitude || 90).toFixed(1)
                                enabled: safetyCard.safety.altitudeLimits === true
                                validator: RegularExpressionValidator { regularExpression: /-?[0-9]{0,2}([.,][0-9]*)?/ }
                                onEditingFinished: safetyCard.setNumber("maxAltitude", maxAltField)
                                Layout.fillWidth: true
                            }
                        }
                    }
                }

                ColumnLayout {
                    spacing: 6
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop

                    CheckRow {
                        text: qsTr("Hour angle limit")
                        hint: qsTr("Stop tracking this far past the meridian")
                        checked: safetyCard.safety.haLimit === true
                        onToggled: mount.setSafety("haLimit", checked)
                        Layout.fillWidth: true
                    }
                    FieldLabel { text: qsTr("Hours past the meridian") }
                    InputField {
                        id: haField
                        text: Number(safetyCard.safety.maxHourAngle || 0).toFixed(2)
                        enabled: safetyCard.safety.haLimit === true
                        validator: RegularExpressionValidator { regularExpression: /-?[0-9]?([.,][0-9]*)?/ }
                        onEditingFinished: safetyCard.setNumber("maxHourAngle", haField)
                        Layout.fillWidth: true
                    }
                }
            }
        }

    }

    Item { Layout.fillHeight: true }
}
