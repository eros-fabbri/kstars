/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// The night plan: the astronomical night with the scheduled jobs, the scheduler controls and the job list.
ColumnLayout {
    id: page
    spacing: Theme.padding

    readonly property var scheduler: ekos.scheduler

    // While the night is in progress the next dusk is tomorrow's: the current night started a day earlier.
    readonly property date nightStart: scheduler.nightInProgress
                                       ? new Date(scheduler.dusk.getTime() - 24 * 3600 * 1000)
                                       : scheduler.dusk

    function statusColor(state) {
        // Ekos::SchedulerJobStatus: idle, evaluation, scheduled, busy, error, aborted, invalid, complete.
        switch (state) {
        case 2: return Theme.accent
        case 3: return Theme.warning
        case 4: case 6: return Theme.danger
        case 5: return Theme.warning
        case 7: return Theme.success
        default: return Theme.textMuted
        }
    }

    Card {
        title: scheduler.nightInProgress ? qsTr("Tonight") : qsTr("Next night")
        status: scheduler.statusText
        statusColor: scheduler.running ? Theme.success : scheduler.state === SchedulerBridge.Aborted
                                                         ? Theme.danger : Theme.textMuted
        available: scheduler.available
        Layout.fillWidth: true

        NightTimeline {
            nightStart: page.nightStart
            nightEnd: scheduler.dawn
            jobs: scheduler.jobs
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            ValueLabel {
                caption: qsTr("Current target")
                value: scheduler.currentTarget
                Layout.fillWidth: true
            }

            ActionButton {
                text: scheduler.state === SchedulerBridge.Paused ? qsTr("Resume") : qsTr("Start")
                kind: "primary"
                enabled: !scheduler.running && scheduler.jobs.length > 0
                onClicked: scheduler.start()
            }
            ActionButton {
                text: qsTr("Pause")
                enabled: scheduler.state === SchedulerBridge.Running
                onClicked: scheduler.pause()
            }
            ActionButton {
                text: qsTr("Stop")
                kind: "danger"
                enabled: scheduler.running || scheduler.state === SchedulerBridge.Paused
                onClicked: scheduler.stop()
            }
            ActionButton {
                text: qsTr("Load schedule…")
                enabled: !scheduler.running
                onClicked: scheduleDialog.open()
            }
            ActionButton {
                text: qsTr("Re-evaluate")
                enabled: !scheduler.running && scheduler.jobs.length > 0
                onClicked: scheduler.evaluate()
            }
        }
        Text {
            id: loadError
            visible: text !== ""
            color: Theme.danger
            font.pixelSize: Theme.fontSmall
        }
    }

    Card {
        title: qsTr("Jobs")
        status: scheduler.jobs.length > 0 ? qsTr("%n job(s)", "", scheduler.jobs.length) : ""
        available: scheduler.available
        Layout.fillWidth: true
        Layout.fillHeight: true

        // Column headers.
        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true
            visible: scheduler.jobs.length > 0

            Repeater {
                model: [
                    { text: qsTr("Target"), width: -1 },
                    { text: qsTr("Status"), width: 110 },
                    { text: qsTr("Altitude"), width: 80 },
                    { text: qsTr("Start"), width: 120 },
                    { text: qsTr("End"), width: 120 },
                    { text: qsTr("Frames"), width: 150 }
                ]
                delegate: Text {
                    required property var modelData
                    text: modelData.text
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontSmall
                    font.capitalization: Font.AllUppercase
                    Layout.fillWidth: modelData.width < 0
                    Layout.preferredWidth: modelData.width < 0 ? 1 : modelData.width
                }
            }
        }

        ListView {
            id: jobList
            model: scheduler.jobs
            clip: true
            spacing: 4
            Layout.fillWidth: true
            Layout.fillHeight: true
            ScrollBar.vertical: ScrollBar {}

            delegate: Rectangle {
                id: jobRow
                required property var modelData
                width: jobList.width
                height: 52
                radius: Theme.radius - 4
                color: Theme.surfaceRaised

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: Theme.spacing

                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1

                        Text {
                            text: jobRow.modelData.name
                            color: Theme.text
                            font.pixelSize: Theme.fontNormal
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: jobRow.modelData.sequence
                            visible: text !== ""
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontSmall
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        text: jobRow.modelData.status
                        color: page.statusColor(jobRow.modelData.state)
                        font.pixelSize: Theme.fontNormal
                        Layout.preferredWidth: 110
                    }
                    Text {
                        text: jobRow.modelData.altitude.toFixed(0) + "°"
                        color: jobRow.modelData.altitude < jobRow.modelData.minAltitude ? Theme.warning : Theme.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontNormal
                        Layout.preferredWidth: 80
                    }
                    Text {
                        text: jobRow.modelData.startup || "—"
                        color: Theme.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontNormal
                        elide: Text.ElideRight
                        Layout.preferredWidth: 120
                    }
                    Text {
                        text: jobRow.modelData.end || "—"
                        color: Theme.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontNormal
                        elide: Text.ElideRight
                        Layout.preferredWidth: 120
                    }
                    ColumnLayout {
                        spacing: 4
                        // The progress line fills this column, which must not take the row's free space.
                        Layout.fillWidth: false
                        Layout.preferredWidth: 150

                        Text {
                            text: jobRow.modelData.frames
                            color: Theme.text
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.fontSmall
                        }
                        ProgressLine {
                            value: jobRow.modelData.progress * 100
                            color: Theme.border
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

        Text {
            visible: scheduler.jobs.length === 0
            text: qsTr("No jobs. Load a schedule (.esl), or add jobs in Classic Ekos.")
            color: Theme.textMuted
            font.pixelSize: Theme.fontNormal
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    FileDialog {
        id: scheduleDialog
        title: qsTr("Load schedule")
        nameFilters: [qsTr("Ekos schedule (*.esl)")]
        onAccepted: {
            loadError.text = scheduler.loadSchedule(selectedFile)
                    ? "" : qsTr("Could not load %1").arg(selectedFile.toString())
        }
    }
}
