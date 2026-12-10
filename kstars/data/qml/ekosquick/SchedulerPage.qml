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
    property string fileMessage
    property bool fileMessageIsError: false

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

        AltitudeChart {
            visible: scheduler.altitudes.length > 0 || (scheduler.moon.values !== undefined)
            nightStart: page.nightStart
            nightEnd: scheduler.dawn
            sampleStart: scheduler.altitudeStart
            sampleStep: scheduler.altitudeStep
            curves: scheduler.altitudes
            moon: scheduler.moon
            Layout.fillWidth: true
            Layout.preferredHeight: 130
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
            ConfirmButton {
                text: qsTr("Stop")
                kind: "danger"
                enabled: scheduler.running || scheduler.state === SchedulerBridge.Paused
                question: qsTr("Stop the scheduler? The current job ends, and the shutdown procedure runs if it is set.")
                onConfirmed: scheduler.stop()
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

    RowLayout {
        spacing: Theme.padding
        Layout.fillWidth: true
        Layout.fillHeight: true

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
                    { text: qsTr("Status"), width: 90 },
                    { text: qsTr("Alt."), width: 50 },
                    { text: qsTr("Start"), width: 64 },
                    { text: qsTr("End"), width: 64 },
                    { text: qsTr("Frames"), width: 100 },
                    { text: "", width: 112 }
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
                required property int index
                width: jobList.width
                height: 52
                radius: Theme.radius - 4
                color: Theme.surfaceRaised
                border.color: jobEditor.editIndex === index ? Theme.accent : "transparent"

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
                            font.weight: Font.DemiBold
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
                        elide: Text.ElideRight
                        Layout.preferredWidth: 90
                    }
                    Text {
                        text: jobRow.modelData.altitude.toFixed(0) + "°"
                        color: jobRow.modelData.altitude < jobRow.modelData.minAltitude ? Theme.warning : Theme.text
                        font.features: Theme.tabular
                        font.pixelSize: Theme.fontNormal
                        Layout.preferredWidth: 50
                    }
                    Text {
                        text: jobRow.modelData.startup || "—"
                        color: Theme.text
                        font.features: Theme.tabular
                        font.pixelSize: Theme.fontNormal
                        elide: Text.ElideRight
                        Layout.preferredWidth: 64
                    }
                    Text {
                        text: jobRow.modelData.end || "—"
                        color: Theme.text
                        font.features: Theme.tabular
                        font.pixelSize: Theme.fontNormal
                        elide: Text.ElideRight
                        Layout.preferredWidth: 64
                    }
                    ColumnLayout {
                        spacing: 4
                        // The progress line fills this column, which must not take the row's free space.
                        Layout.fillWidth: false
                        Layout.preferredWidth: 100

                        Text {
                            text: jobRow.modelData.frames
                            color: Theme.text
                            font.features: Theme.tabular
                            font.pixelSize: Theme.fontSmall
                        }
                        ProgressLine {
                            value: jobRow.modelData.progress * 100
                            color: Theme.border
                            Layout.fillWidth: true
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Layout.preferredWidth: 112

                        ActionButton {
                            text: qsTr("Edit")
                            enabled: !scheduler.running
                            onClicked: jobEditor.load(jobRow.index)
                        }
                        ConfirmButton {
                            text: "✕"
                            kind: "danger"
                            enabled: !scheduler.running
                            question: qsTr("Remove %1 from the schedule?").arg(jobRow.modelData.name)
                            confirmText: qsTr("Remove")
                            onConfirmed: {
                                if (jobEditor.editIndex === jobRow.index)
                                    jobEditor.load(-1)
                                page.fileMessage = scheduler.removeJob(jobRow.index)
                                page.fileMessageIsError = page.fileMessage !== ""
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: scheduler.jobs.length === 0
            text: qsTr("No jobs. Add one with the form, or load a schedule (.esl).")
            color: Theme.textMuted
            font.pixelSize: Theme.fontNormal
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            Text {
                text: page.fileMessage
                color: page.fileMessageIsError ? Theme.danger : Theme.success
                font.pixelSize: Theme.fontSmall
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Save schedule…")
                enabled: scheduler.jobs.length > 0
                onClicked: saveDialog.open()
            }
        }
    }

    ScrollView {
        id: sideColumn
        clip: true
        contentWidth: availableWidth
        Layout.preferredWidth: 360
        // Scrolls instead of making the page taller than the window.
        Layout.preferredHeight: 0
        Layout.fillHeight: true

        ColumnLayout {
            width: sideColumn.availableWidth
            spacing: Theme.padding

            TargetEditor {
                id: jobEditor
                scheduler: page.scheduler
                Layout.fillWidth: true
            }
            Connections {
                target: Nav
                function onPlanTarget(name) { jobEditor.planNew(name) }
            }
            NightOptions {
                scheduler: page.scheduler
                Layout.fillWidth: true
            }
        }
    }
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: saveDialog
        title: qsTr("Save schedule")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "esl"
        nameFilters: [qsTr("Ekos schedule (*.esl)")]
        onAccepted: {
            const error = scheduler.saveSchedule(selectedFile)
            page.fileMessageIsError = error !== ""
            page.fileMessage = error !== "" ? error : qsTr("Saved %1").arg(selectedFile.toString().split("/").pop())
        }
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: scheduleDialog
        title: qsTr("Load schedule")
        nameFilters: [qsTr("Ekos schedule (*.esl)")]
        onAccepted: {
            loadError.text = scheduler.loadSchedule(selectedFile)
                    ? "" : qsTr("Could not load %1").arg(selectedFile.toString())
        }
    }
}
