/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// The polar alignment assistant: three images with RA rotations in between measure where the RA axis points,
// then the refresh shows the remaining error while the altitude and azimuth knobs are turned.
RowLayout {
    id: panel
    spacing: Theme.padding

    readonly property var align: ekos.align
    readonly property int stage: align.polarStage
    readonly property bool running: stage !== 0
    readonly property var error: align.polarError
    readonly property var settings: align.polarSettings
    // Under 20" an arrow is not worth following, as in Classic Ekos.
    readonly property real minError: 20 / 3600

    // Signed degrees as ±D° MM' SS".
    function dms(degrees) {
        const sign = degrees < 0 ? "−" : "+"
        let seconds = Math.round(Math.abs(degrees) * 3600)
        const d = Math.floor(seconds / 3600)
        seconds -= d * 3600
        const m = Math.floor(seconds / 60)
        const s = seconds - m * 60
        return sign + d + "° " + String(m).padStart(2, "0") + "' " + String(s).padStart(2, "0") + "\""
    }
    // Which step of the four the stage belongs to: the three images, then the adjustment.
    function step(stage) {
        if (stage === 0) return -1
        if (stage <= 5) return 0
        if (stage <= 9) return 1
        if (stage <= 11) return 2
        return 3
    }
    function errorColor(degrees) {
        const minutes = Math.abs(degrees) * 60
        return minutes < 1 ? Theme.success : minutes < 5 ? Theme.warning : Theme.danger
    }

    ColumnLayout {
        spacing: Theme.padding
        Layout.fillWidth: true
        Layout.fillHeight: true

        Card {
            title: panel.error.updated ? qsTr("Remaining error") : qsTr("Polar error")
            status: panel.running ? align.polarStageText : ""
            statusColor: Theme.warning
            available: align.available
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Progress through the procedure.
            RowLayout {
                spacing: 8
                Layout.fillWidth: true

                Repeater {
                    model: [qsTr("Image 1"), qsTr("Image 2"), qsTr("Image 3"), qsTr("Adjust the knobs")]
                    delegate: ColumnLayout {
                        id: stepItem
                        required property string modelData
                        required property int index
                        readonly property int current: panel.step(panel.stage)
                        spacing: 4
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1

                        Rectangle {
                            implicitHeight: 4
                            radius: 2
                            color: stepItem.current > stepItem.index ? Theme.success
                                   : stepItem.current === stepItem.index ? Theme.accent : Theme.border
                            Layout.fillWidth: true
                        }
                        Text {
                            text: stepItem.modelData
                            color: stepItem.current === stepItem.index ? Theme.text : Theme.textMuted
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                }
            }

            Item { implicitHeight: Theme.padding }

            // Total error.
            ColumnLayout {
                spacing: 2
                Layout.alignment: Qt.AlignHCenter

                Text {
                    text: panel.error.measured ? panel.dms(panel.error.total).substring(1) : "—"
                    color: panel.error.measured ? panel.errorColor(panel.error.total) : Theme.textMuted
                    font.features: Theme.tabular
                    font.pixelSize: 44
                    Layout.alignment: Qt.AlignHCenter
                }
                Text {
                    text: panel.error.measured ? qsTr("total error") : qsTr("not measured yet")
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontSmall
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            Item { implicitHeight: Theme.padding }

            // Azimuth and altitude, with the arrows of Classic Ekos.
            RowLayout {
                spacing: Theme.padding * 2
                Layout.fillWidth: true

                Repeater {
                    model: [
                        { key: "azimuth", label: qsTr("Azimuth"), plus: "←", minus: "→" },
                        { key: "altitude", label: qsTr("Altitude"), plus: "↓", minus: "↑" }
                    ]
                    delegate: Rectangle {
                        id: axis
                        required property var modelData
                        readonly property real value: panel.error.measured ? panel.error[modelData.key] : 0
                        radius: Theme.radius - 2
                        color: Theme.surfaceRaised
                        implicitHeight: 96
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.padding
                            spacing: Theme.padding

                            Text {
                                text: !panel.error.measured || Math.abs(axis.value) < panel.minError ? "✓"
                                      : axis.value > 0 ? axis.modelData.plus : axis.modelData.minus
                                visible: panel.error.measured === true
                                color: panel.errorColor(axis.value)
                                font.pixelSize: 40
                                Layout.preferredWidth: 48
                                horizontalAlignment: Text.AlignHCenter
                            }
                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true
                                Text {
                                    text: axis.modelData.label
                                    color: Theme.textMuted
                                    font.pixelSize: Theme.fontSmall
                                    font.capitalization: Font.AllUppercase
                                }
                                Text {
                                    text: panel.error.measured ? panel.dms(axis.value) : "—"
                                    color: Theme.text
                                    font.features: Theme.tabular
                                    font.pixelSize: Theme.fontLarge
                                }
                            }
                        }
                    }
                }
            }

            Text {
                text: qsTr("Arrows point as in Classic Ekos. The correction triangle over the image is in Classic Ekos.")
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true }
        }
    }

    ColumnLayout {
        spacing: Theme.padding
        Layout.preferredWidth: 380
        Layout.maximumWidth: 420
        Layout.fillHeight: true

        Card {
            title: qsTr("Polar alignment")
            available: align.available && align.polarAvailable
            unavailableText: align.available ? qsTr("Needs an equatorial mount in the optical train")
                                             : qsTr("Start Ekos to align")
            Layout.fillWidth: true

            Text {
                text: align.polarMessage !== "" ? align.polarMessage
                      : qsTr("Point the mount near the pole, or anywhere with 60° of free sky to the west or east. Ekos takes three images, rotating the RA axis between them.")
                color: Theme.text
                font.pixelSize: Theme.fontNormal
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ActionButton {
                visible: align.polarAwaitingRotation
                text: qsTr("I rotated the RA axis")
                kind: "primary"
                onClicked: align.polarRotationDone()
                Layout.fillWidth: true
            }
            ActionButton {
                visible: panel.stage === 12
                text: qsTr("Start adjusting")
                kind: "primary"
                onClicked: align.startPolarRefresh()
                Layout.fillWidth: true
            }
            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ActionButton {
                    text: qsTr("Start")
                    kind: panel.running ? "normal" : "primary"
                    enabled: !panel.running
                    onClicked: align.startPolarAlignment()
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
                ActionButton {
                    text: panel.stage >= 13 ? qsTr("Done") : qsTr("Stop")
                    kind: panel.stage >= 13 ? "primary" : "danger"
                    enabled: panel.running
                    onClicked: align.stopPolarAlignment()
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
            }
        }

        Card {
            title: qsTr("Settings")
            available: align.available && align.polarAvailable
            Layout.fillWidth: true

            GridLayout {
                columns: 2
                columnSpacing: Theme.spacing
                rowSpacing: 6
                enabled: !panel.running
                Layout.fillWidth: true

                FieldLabel { text: qsTr("Rotate towards") }
                FieldLabel { text: qsTr("Rotation (°)") }
                ChoiceBox {
                    model: [qsTr("West"), qsTr("East")]
                    currentIndex: panel.settings.direction === "east" ? 1 : 0
                    onActivated: function(index) { align.setPolarSetting("direction", index === 1 ? "east" : "west") }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
                InputField {
                    id: rotationField
                    text: String(panel.settings.rotation || 30)
                    validator: IntValidator { bottom: panel.settings.rotationMin || 1; top: panel.settings.rotationMax || 90 }
                    onEditingFinished: align.setPolarSetting("rotation", parseInt(text))
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }

                FieldLabel { text: qsTr("Mount speed"); visible: speedBox.count > 0; Layout.columnSpan: 2; Layout.topMargin: 4 }
                ChoiceBox {
                    id: speedBox
                    visible: count > 0
                    model: panel.settings.speeds || []
                    currentIndex: panel.settings.speed === undefined ? -1 : panel.settings.speed
                    onActivated: function(index) { align.setPolarSetting("speed", index) }
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                }
            }

            CheckRow {
                text: qsTr("Rotate by hand")
                hint: qsTr("For mounts without goto: Ekos waits while you turn the RA axis")
                checked: panel.settings.manualSlew === true
                enabled: !panel.running
                onToggled: align.setPolarSetting("manualSlew", checked)
                Layout.fillWidth: true
            }

            GridLayout {
                columns: 2
                columnSpacing: Theme.spacing
                rowSpacing: 6
                enabled: panel.stage === 0 || panel.stage === 12
                Layout.fillWidth: true

                FieldLabel { text: qsTr("While adjusting") }
                FieldLabel { text: qsTr("Exposure (s)") }
                ChoiceBox {
                    model: [qsTr("Plate solve"), qsTr("Move a star"), qsTr("Move a star, compute error")]
                    currentIndex: panel.settings.refreshAlgorithm || 0
                    onActivated: function(index) { align.setPolarSetting("refreshAlgorithm", index) }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 2
                }
                InputField {
                    id: exposureField
                    text: String(panel.settings.exposure || 2)
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,3}([.,][0-9]*)?/ }
                    onEditingFinished: align.setPolarSetting("exposure", Number(text.replace(",", ".")))
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
