/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts

// The capture sequence: load it, start, pause or abort it, and follow its progress.
RowLayout {
    spacing: Theme.padding

    readonly property var capture: ekos.capture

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
            title: qsTr("Sequence")
            status: capture.statusText
            statusColor: capture.running ? Theme.success : Theme.textMuted
            available: capture.available
            Layout.fillWidth: true

            ValueLabel { caption: qsTr("Camera"); value: capture.camera; Layout.fillWidth: true }

            ColumnLayout {
                spacing: 4
                Layout.fillWidth: true

                Text {
                    text: qsTr("TARGET")
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontSmall
                    font.letterSpacing: 0.8
                }
                TextField {
                    id: targetField
                    text: capture.targetName
                    placeholderText: qsTr("Used in file names")
                    color: Theme.text
                    placeholderTextColor: Theme.textMuted
                    font.pixelSize: Theme.fontNormal
                    implicitHeight: 40
                    enabled: !capture.running
                    Layout.fillWidth: true
                    background: Rectangle {
                        radius: Theme.radius - 2
                        color: Theme.surfaceRaised
                        border.color: targetField.activeFocus ? Theme.accent : Theme.border
                    }
                    onEditingFinished: capture.targetName = text
                }
            }

            ProgressLine {
                value: capture.progress
                Layout.fillWidth: true
            }
            RowLayout {
                spacing: Theme.spacing
                ValueLabel { caption: qsTr("Job"); value: capture.activeJob; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Remaining"); value: capture.remaining }
            }
            RowLayout {
                spacing: Theme.spacing
                ValueLabel { caption: qsTr("Jobs"); value: capture.jobCount > 0 ? String(capture.jobCount) : ""; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Pending"); value: capture.jobCount > 0 ? String(capture.pendingJobCount) : ""; Layout.fillWidth: true }
            }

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
                ActionButton {
                    text: qsTr("Abort")
                    kind: "danger"
                    enabled: capture.running || capture.paused
                    onClicked: capture.abort()
                    Layout.fillWidth: true
                }
            }
            ActionButton {
                text: qsTr("Load sequence…")
                enabled: !capture.running
                onClicked: sequenceDialog.open()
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

        Item { Layout.fillHeight: true }
    }

    FileDialog {
        id: sequenceDialog
        title: qsTr("Load capture sequence")
        nameFilters: [qsTr("Ekos sequence (*.esq)")]
        onAccepted: {
            loadError.text = capture.loadSequence(selectedFile)
                    ? "" : qsTr("Could not load %1").arg(selectedFile.toString())
        }
    }
}
