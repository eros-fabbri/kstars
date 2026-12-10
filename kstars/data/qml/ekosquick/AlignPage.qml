/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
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

    // Scrolls instead of making the page taller than the window.
    ScrollView {
        id: sideColumn
        clip: true
        contentWidth: availableWidth
        Layout.preferredWidth: 380
        Layout.maximumWidth: 420
        Layout.preferredHeight: 0
        Layout.fillHeight: true

    ColumnLayout {
        width: sideColumn.availableWidth
        spacing: Theme.padding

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
            ActionButton {
                text: qsTr("Load an image and go there…")
                enabled: !align.busy
                onClicked: imageDialog.open()
                Layout.fillWidth: true
            }
            Text {
                id: loadError
                visible: text !== ""
                color: Theme.danger
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        Card {
            id: solverCard
            title: qsTr("Capture settings")
            available: align.available
            Layout.fillWidth: true

            readonly property var solver: align.solverSettings
            readonly property var isos: solver.isos ? Array.from(solver.isos) : []
            readonly property var filters: solver.filters ? Array.from(solver.filters) : []

            GridLayout {
                columns: 2
                columnSpacing: Theme.spacing
                rowSpacing: 6
                enabled: !align.busy
                Layout.fillWidth: true

                FieldLabel { text: qsTr("Exposure (s)") }
                FieldLabel { text: qsTr("Binning") }
                InputField {
                    id: alignExposure
                    text: String(solverCard.solver.exposure || 1)
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,3}([.,][0-9]*)?/ }
                    onEditingFinished: {
                        align.setSolverSetting("exposure", Number(text.replace(",", ".")))
                        text = String(solverCard.solver.exposure)
                    }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
                ChoiceBox {
                    model: solverCard.solver.binnings || []
                    currentIndex: solverCard.solver.binning === undefined ? -1 : solverCard.solver.binning
                    onActivated: function(index) { align.setSolverSetting("binning", index) }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }

                FieldLabel {
                    text: solverCard.isos.length > 0 ? qsTr("ISO") : qsTr("Gain")
                    Layout.topMargin: 4
                }
                FieldLabel { text: qsTr("Filter"); Layout.topMargin: 4 }
                Item {
                    implicitHeight: 40
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1

                    ChoiceBox {
                        anchors.fill: parent
                        visible: solverCard.isos.length > 0
                        model: solverCard.isos
                        currentIndex: solverCard.isos.indexOf(solverCard.solver.iso)
                        onActivated: function(index) { align.setSolverSetting("iso", solverCard.isos[index]) }
                    }
                    InputField {
                        id: alignGain
                        anchors.fill: parent
                        visible: solverCard.isos.length === 0
                        enabled: solverCard.solver.hasGain === true
                        text: solverCard.solver.hasGain ? String(solverCard.solver.gain) : ""
                        placeholderText: qsTr("None")
                        validator: RegularExpressionValidator { regularExpression: /[0-9]*([.,][0-9]*)?/ }
                        onEditingFinished: align.setSolverSetting("gain", Number(text.replace(",", ".")))
                    }
                }
                ChoiceBox {
                    // Without a filter wheel the box stays, so that the grid keeps its columns.
                    enabled: solverCard.filters.length > 0
                    model: solverCard.filters.length > 0 ? solverCard.filters : [qsTr("None")]
                    currentIndex: Math.max(0, solverCard.filters.indexOf(solverCard.solver.filter))
                    onActivated: function(index) { align.setSolverSetting("filter", solverCard.filters[index]) }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }

                FieldLabel { text: qsTr("Accuracy (\")"); Layout.topMargin: 4 }
                FieldLabel { text: qsTr("Settle after slew (ms)"); Layout.topMargin: 4 }
                InputField {
                    id: accuracyField
                    text: String(solverCard.solver.accuracy || 30)
                    validator: IntValidator { bottom: 1; top: 1200 }
                    onEditingFinished: align.setSolverSetting("accuracy", parseInt(text))
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
                InputField {
                    id: settlingField
                    text: String(solverCard.solver.settling || 0)
                    validator: IntValidator { bottom: 0; top: 15000 }
                    onEditingFinished: align.setSolverSetting("settling", parseInt(text))
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                }
            }
            CheckRow {
                text: qsTr("Subtract a dark frame")
                checked: solverCard.solver.darkFrame === true
                enabled: !align.busy
                onToggled: align.setSolverSetting("darkFrame", checked)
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

    }
    }
    }

    PolarPanel {}
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: imageDialog
        title: qsTr("Load an image")
        nameFilters: [qsTr("Images (*.fits *.fit *.fts *.xisf *.jpg *.jpeg *.png *.cr2 *.cr3 *.nef *.arw *.dng)")]
        onAccepted: {
            loadError.text = align.loadAndSlew(selectedFile) ? "" : qsTr("Could not load %1").arg(selectedFile.toString())
        }
    }
}
