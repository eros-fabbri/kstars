/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// The night at a glance: the latest frame, and the state and main controls of every module.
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
            title: qsTr("Mount")
            status: ekos.mount.statusText
            statusColor: ekos.mount.tracking ? Theme.success : ekos.mount.slewing ? Theme.warning : Theme.textMuted
            available: ekos.mount.available
            Layout.fillWidth: true

            RowLayout {
                spacing: Theme.spacing
                ValueLabel { caption: qsTr("RA"); value: ekos.mount.ra; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Dec"); value: ekos.mount.dec; Layout.fillWidth: true }
            }
            RowLayout {
                spacing: Theme.spacing
                ActionButton {
                    text: ekos.mount.parked ? qsTr("Unpark") : qsTr("Park")
                    enabled: ekos.mount.canPark
                    onClicked: ekos.mount.parked ? ekos.mount.unpark() : ekos.mount.park()
                    Layout.fillWidth: true
                }
                ActionButton {
                    // No question: stopping the mount must be immediate.
                    text: qsTr("Stop mount")
                    kind: "danger"
                    onClicked: ekos.mount.abort()
                    Layout.fillWidth: true
                }
            }
        }

        Card {
            title: qsTr("Capture")
            status: ekos.capture.statusText
            statusColor: ekos.capture.running ? Theme.success : Theme.textMuted
            available: ekos.capture.available
            Layout.fillWidth: true

            ProgressLine {
                value: ekos.capture.progress
                Layout.fillWidth: true
            }
            RowLayout {
                spacing: Theme.spacing
                ValueLabel { caption: qsTr("Job"); value: ekos.capture.activeJob; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Remaining"); value: ekos.capture.remaining }
            }
            RowLayout {
                spacing: Theme.spacing
                ActionButton {
                    text: ekos.capture.running ? qsTr("Pause") : (ekos.capture.paused ? qsTr("Resume") : qsTr("Start"))
                    kind: ekos.capture.running ? "normal" : "primary"
                    enabled: ekos.capture.jobCount > 0
                    onClicked: ekos.capture.running ? ekos.capture.pause() : ekos.capture.start()
                    Layout.fillWidth: true
                }
                ConfirmButton {
                    text: qsTr("Abort")
                    kind: "danger"
                    enabled: ekos.capture.running || ekos.capture.paused
                    question: qsTr("Abort the sequence? The frame being exposed is lost.")
                    onConfirmed: ekos.capture.abort()
                    Layout.fillWidth: true
                }
            }
        }

        Card {
            title: qsTr("Guide")
            status: ekos.guide.statusText
            statusColor: ekos.guide.guiding ? Theme.success : Theme.textMuted
            available: ekos.guide.available
            Layout.fillWidth: true

            RowLayout {
                spacing: Theme.spacing
                ValueLabel { caption: qsTr("RMS RA"); value: ekos.guide.guiding ? ekos.guide.rmsRA.toFixed(2) + "\"" : ""; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("RMS Dec"); value: ekos.guide.guiding ? ekos.guide.rmsDE.toFixed(2) + "\"" : ""; Layout.fillWidth: true }
                ValueLabel { caption: qsTr("Total"); value: ekos.guide.guiding ? ekos.guide.rmsTotal.toFixed(2) + "\"" : ""; Layout.fillWidth: true }
            }
        }

        Card {
            title: qsTr("Align")
            status: ekos.align.statusText
            available: ekos.align.available
            Layout.fillWidth: true

            RowLayout {
                spacing: Theme.spacing
                ValueLabel {
                    caption: qsTr("Last solution")
                    value: ekos.align.hasSolution ? ekos.align.solutionRA + "  " + ekos.align.solutionDec : ""
                    Layout.fillWidth: true
                }
            }
            ActionButton {
                text: ekos.align.busy ? qsTr("Abort") : qsTr("Capture & Solve")
                kind: ekos.align.busy ? "danger" : "primary"
                onClicked: ekos.align.busy ? ekos.align.abort() : ekos.align.captureAndSolve()
                Layout.fillWidth: true
            }
        }

        Item { Layout.fillHeight: true }
    }
}
