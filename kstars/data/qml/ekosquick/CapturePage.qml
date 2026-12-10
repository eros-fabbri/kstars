/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts

// The capture sequence: make and edit its jobs, load or save it, start, pause or abort it, and follow it.
RowLayout {
    id: page
    spacing: Theme.padding

    readonly property var capture: ekos.capture
    property string fileMessage
    property bool fileMessageIsError: false

    function jobColor(state) {
        // Ekos::JOBStatus: idle, busy, error, aborted, done.
        switch (state) {
        case 1: return Theme.warning
        case 2: case 3: return Theme.danger
        case 4: return Theme.success
        default: return Theme.textMuted
        }
    }

    ColumnLayout {
        spacing: Theme.padding
        Layout.fillWidth: true
        Layout.fillHeight: true

        Card {
            title: qsTr("Latest frame")
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 3

            PreviewImage {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        Card {
            title: qsTr("Jobs")
            status: capture.sequence.length > 0 ? qsTr("%n job(s)", "", capture.sequence.length) : ""
            available: capture.available
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 2

            ListView {
                id: jobList
                model: capture.sequence
                clip: true
                spacing: 4
                Layout.fillWidth: true
                Layout.fillHeight: true
                ScrollBar.vertical: ScrollBar {}

                delegate: Rectangle {
                    id: jobRow
                    required property var modelData
                    required property int index
                    readonly property bool editing: jobEditor.editIndex === index
                    width: jobList.width
                    height: 42
                    radius: Theme.radius - 4
                    color: Theme.surfaceRaised
                    border.color: editing ? Theme.accent : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: Theme.spacing

                        Text {
                            text: (jobRow.index + 1) + "."
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontNormal
                            Layout.preferredWidth: 22
                        }
                        Text {
                            text: [jobRow.modelData.type, jobRow.modelData.filter].filter(t => t).join(" · ")
                            color: Theme.text
                            font.pixelSize: Theme.fontNormal
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: jobRow.modelData.exposure + " s × " + jobRow.modelData.count
                                  + (jobRow.modelData.iso ? "  ISO " + jobRow.modelData.iso
                                     : jobRow.modelData.gain >= 0 ? "  G " + jobRow.modelData.gain : "")
                                  + (jobRow.modelData.binning > 1 ? "  " + jobRow.modelData.binning + "×" + jobRow.modelData.binning : "")
                            color: Theme.text
                            font.features: Theme.tabular
                            font.pixelSize: Theme.fontSmall
                        }
                        Text {
                            text: jobRow.modelData.completed + "/" + jobRow.modelData.count
                            color: page.jobColor(jobRow.modelData.state)
                            font.features: Theme.tabular
                            font.pixelSize: Theme.fontSmall
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 60
                        }
                        ActionButton {
                            text: qsTr("Edit")
                            implicitHeight: 30
                            leftPadding: 10
                            rightPadding: 10
                            enabled: !capture.running && !capture.paused
                            onClicked: jobEditor.load(jobRow.index)
                        }
                        ConfirmButton {
                            text: "✕"
                            kind: "danger"
                            implicitHeight: 30
                            leftPadding: 10
                            rightPadding: 10
                            enabled: !capture.running && !capture.paused
                            question: qsTr("Remove job %1 from the sequence?").arg(jobRow.index + 1)
                            confirmText: qsTr("Remove")
                            onConfirmed: {
                                if (jobEditor.editIndex === jobRow.index)
                                    jobEditor.load(-1)
                                page.fileMessage = capture.removeJob(jobRow.index)
                                page.fileMessageIsError = page.fileMessage !== ""
                            }
                        }
                    }
                }
            }

            Text {
                visible: capture.sequence.length === 0
                text: qsTr("No jobs yet: add one on the right, or load a sequence.")
                color: Theme.textMuted
                font.pixelSize: Theme.fontNormal
                Layout.fillWidth: true
            }

            Text {
                visible: page.fileMessage !== ""
                text: page.fileMessage
                color: page.fileMessageIsError ? Theme.danger : Theme.success
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ActionButton {
                    text: qsTr("Load…")
                    enabled: !capture.running && !capture.paused
                    onClicked: sequenceDialog.open()
                }
                ActionButton {
                    text: qsTr("Save…")
                    enabled: capture.sequence.length > 0
                    onClicked: saveDialog.open()
                }
                Item { Layout.fillWidth: true }
                ConfirmButton {
                    text: qsTr("Clear")
                    kind: "danger"
                    enabled: capture.sequence.length > 0 && !capture.running && !capture.paused
                    question: qsTr("Remove every job of the sequence?")
                    confirmText: qsTr("Clear")
                    onConfirmed: {
                        jobEditor.load(-1)
                        page.fileMessage = capture.clearSequence()
                        page.fileMessageIsError = page.fileMessage !== ""
                    }
                }
            }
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
            title: qsTr("Sequence")
            status: capture.statusText
            statusColor: capture.running ? Theme.success : Theme.textMuted
            available: capture.available
            Layout.fillWidth: true

            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ValueLabel { caption: qsTr("Camera"); value: capture.camera; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Remaining"); value: capture.remaining }
            }

            FieldLabel { text: qsTr("Target") }
            InputField {
                text: capture.targetName
                placeholderText: qsTr("Used in file names")
                enabled: !capture.running
                onEditingFinished: capture.targetName = text
                Layout.fillWidth: true
            }

            ProgressLine {
                value: capture.progress
                Layout.fillWidth: true
            }
            ValueLabel { caption: qsTr("Job"); value: capture.activeJob; Layout.fillWidth: true }

            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ActionButton {
                    text: capture.running ? qsTr("Pause") : (capture.paused ? qsTr("Resume") : qsTr("Start"))
                    kind: capture.running ? "normal" : "primary"
                    enabled: capture.jobCount > 0
                    onClicked: capture.running ? capture.pause() : capture.start()
                    Layout.fillWidth: true
                }
                ConfirmButton {
                    text: qsTr("Abort")
                    kind: "danger"
                    enabled: capture.running || capture.paused
                    question: qsTr("Abort the sequence? The frame being exposed is lost.")
                    onConfirmed: capture.abort()
                    Layout.fillWidth: true
                }
            }
        }

        // Test frames with the settings of the job form below, as the Preview and Loop buttons of Classic Ekos.
        Card {
            id: previewCard
            title: qsTr("Preview")
            status: capture.looping ? qsTr("Looping") : capture.previewing ? qsTr("Exposing") : ""
            statusColor: Theme.success
            available: capture.available
            Layout.fillWidth: true

            property string message

            function run(loop) {
                const error = loop ? capture.startLoop(jobEditor.settings()) : capture.preview(jobEditor.settings())
                message = error || ""
            }

            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                ActionButton {
                    text: qsTr("Preview")
                    kind: "primary"
                    enabled: !capture.running && !capture.paused
                    onClicked: previewCard.run(false)
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: qsTr("Loop")
                    enabled: !capture.running && !capture.paused
                    onClicked: previewCard.run(true)
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: qsTr("Stop")
                    enabled: capture.previewing
                    onClicked: capture.stopPreview()
                    Layout.fillWidth: true
                }
            }
            Text {
                text: previewCard.message !== "" ? previewCard.message
                      : qsTr("One frame, or frames until Stop, with the type, exposure, filter, binning and ISO of the job form below. They are shown here, not added to the sequence.")
                color: previewCard.message !== "" ? Theme.danger : Theme.textMuted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        JobEditor {
            id: jobEditor
            capture: page.capture
            Layout.fillWidth: true
        }
    }
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: sequenceDialog
        title: qsTr("Load capture sequence")
        nameFilters: [qsTr("Ekos sequence (*.esq)")]
        onAccepted: {
            jobEditor.load(-1)
            const loaded = capture.loadSequence(selectedFile)
            page.fileMessageIsError = !loaded
            page.fileMessage = loaded ? "" : qsTr("Could not load %1").arg(selectedFile.toString())
        }
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: saveDialog
        title: qsTr("Save capture sequence")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "esq"
        nameFilters: [qsTr("Ekos sequence (*.esq)")]
        onAccepted: {
            const error = capture.saveSequence(selectedFile)
            page.fileMessageIsError = error !== ""
            page.fileMessage = error !== "" ? error : qsTr("Saved %1").arg(selectedFile.toString().replace("file://", ""))
        }
    }
}
