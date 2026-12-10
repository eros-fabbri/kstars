/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

// The form of a scheduler job: target, capture sequence, constraints, steps and completion. It adds a job,
// or replaces the one at editIndex.
Card {
    id: editor

    property var scheduler
    // -1 adds a new job.
    property int editIndex: -1
    property string message
    // A hint rather than an error.
    property bool messageIsHint: false
    property var job: scheduler.jobSettings(-1)
    readonly property var completions: ["once", "repeat", "loop", "until"]

    title: editIndex < 0 ? qsTr("New job") : qsTr("Edit %1").arg(job.name)
    available: scheduler.available
    unavailableText: qsTr("Start Ekos to plan the night")

    // A new job for this target, e.g. from the Go to of the Mount page.
    function planNew(name) {
        load(-1)
        nameField.text = name
        message = qsTr("Pick the capture sequence, then add the job.")
        messageIsHint = true
    }

    function load(index) {
        editIndex = index
        message = ""
        messageIsHint = false
        job = scheduler.jobSettings(index)
        nameField.text = job.name
        sequenceField.text = job.sequence
        altitudeField.text = job.minAltitude > 0 ? String(job.minAltitude) : ""
        moonField.text = job.moonSeparation > 0 ? String(job.moonSeparation) : ""
        twilightRow.checked = job.twilight
        trackRow.checked = job.track
        focusRow.checked = job.focus
        alignRow.checked = job.align
        guideRow.checked = job.guide
        completionBox.currentIndex = Math.max(0, completions.indexOf(job.completion))
        repeatsField.text = String(job.repeats)
        startupBox.currentIndex = job.startup === "at" ? 1 : 0
        startField.text = job.startTime || ""
        finishField.text = job.finishTime || ""
    }

    function settings() {
        return {
            name: nameField.text.trim(),
            sequence: sequenceField.text.trim(),
            minAltitude: Number(altitudeField.text.replace(",", ".")) || 0,
            moonSeparation: Number(moonField.text.replace(",", ".")) || 0,
            twilight: twilightRow.checked,
            track: trackRow.checked,
            focus: focusRow.checked,
            align: alignRow.checked,
            guide: guideRow.checked,
            completion: completions[completionBox.currentIndex],
            repeats: parseInt(repeatsField.text) || 1,
            startup: startupBox.currentIndex === 1 ? "at" : "asap",
            startTime: startField.text.trim(),
            finishTime: finishField.text.trim()
        }
    }

    function apply() {
        message = scheduler.saveJob(editIndex, settings())
        messageIsHint = false
        if (message === "")
            load(-1)
    }

    Component.onCompleted: load(-1)

    ColumnLayout {
        spacing: 6
        enabled: !editor.scheduler.running
        Layout.fillWidth: true

        FieldLabel { text: qsTr("Target") }
        InputField {
            id: nameField
            placeholderText: qsTr("Name from the catalogs, e.g. M 31")
            Layout.fillWidth: true
        }
        Text {
            visible: editor.editIndex >= 0 && editor.job.ra !== ""
            text: qsTr("RA %1 · Dec %2").arg(editor.job.ra).arg(editor.job.dec)
            color: Theme.textMuted
            font.features: Theme.tabular
            font.pixelSize: Theme.fontSmall
        }

        FieldLabel { text: qsTr("Capture sequence"); Layout.topMargin: 4 }
        RowLayout {
            spacing: 8
            Layout.fillWidth: true

            InputField {
                id: sequenceField
                placeholderText: qsTr("A .esq file")
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Browse…")
                onClicked: sequenceDialog.open()
            }
        }

        GridLayout {
            columns: 2
            columnSpacing: Theme.spacing
            rowSpacing: 6
            Layout.fillWidth: true
            Layout.topMargin: 4

            FieldLabel { text: qsTr("Min. altitude (°)") }
            FieldLabel { text: qsTr("Moon separation (°)") }
            InputField {
                id: altitudeField
                placeholderText: qsTr("None")
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}([.,][0-9]*)?/ }
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
            InputField {
                id: moonField
                placeholderText: qsTr("None")
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,3}([.,][0-9]*)?/ }
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }

        }

        FieldLabel { text: qsTr("Start"); Layout.topMargin: 4 }
        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            ChoiceBox {
                id: startupBox
                model: [qsTr("As soon as possible"), qsTr("At")]
                Layout.fillWidth: true
            }
            InputField {
                id: startField
                visible: startupBox.currentIndex === 1
                placeholderText: "YYYY-MM-DD HH:MM"
                inputMask: "9999-99-99 99:99"
                Layout.preferredWidth: 160
            }
        }

        FieldLabel { text: qsTr("When done"); Layout.topMargin: 4 }
        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            ChoiceBox {
                id: completionBox
                model: [qsTr("Run the sequence once"), qsTr("Repeat it"), qsTr("Loop until stopped"), qsTr("Loop until")]
                Layout.fillWidth: true
            }
            InputField {
                id: repeatsField
                visible: completionBox.currentIndex === 1
                text: "1"
                validator: IntValidator { bottom: 1; top: 1000 }
                Layout.preferredWidth: 64
            }
            Text {
                visible: completionBox.currentIndex === 1
                text: qsTr("times")
                color: Theme.textMuted
                font.pixelSize: Theme.fontNormal
            }
            InputField {
                id: finishField
                visible: completionBox.currentIndex === 3
                placeholderText: "YYYY-MM-DD HH:MM"
                inputMask: "9999-99-99 99:99"
                Layout.preferredWidth: 160
            }
        }

        CheckRow {
            id: twilightRow
            text: qsTr("Only in astronomical night")
            Layout.fillWidth: true
            Layout.topMargin: 4
        }
        FieldLabel { text: qsTr("Steps before capture"); Layout.topMargin: 4 }
        GridLayout {
            columns: 2
            columnSpacing: Theme.padding
            rowSpacing: 4
            Layout.fillWidth: true

            CheckRow { id: trackRow; text: qsTr("Track"); Layout.fillWidth: true; Layout.preferredWidth: 1 }
            CheckRow { id: focusRow; text: qsTr("Focus"); Layout.fillWidth: true; Layout.preferredWidth: 1 }
            CheckRow { id: alignRow; text: qsTr("Align"); Layout.fillWidth: true; Layout.preferredWidth: 1 }
            CheckRow { id: guideRow; text: qsTr("Guide"); Layout.fillWidth: true; Layout.preferredWidth: 1 }
        }
    }

    Text {
        visible: editor.message !== ""
        text: editor.message
        color: editor.messageIsHint ? Theme.textMuted : Theme.danger
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    RowLayout {
        spacing: Theme.spacing
        Layout.fillWidth: true

        ActionButton {
            visible: editor.editIndex >= 0
            text: qsTr("Cancel")
            onClicked: editor.load(-1)
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        ActionButton {
            text: editor.editIndex < 0 ? qsTr("Add job") : qsTr("Apply")
            kind: "primary"
            enabled: !editor.scheduler.running && nameField.text.trim() !== "" && sequenceField.text.trim() !== ""
            onClicked: editor.apply()
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
    }

    FileDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FileDialog.DontUseNativeDialog : 0
        id: sequenceDialog
        title: qsTr("Capture sequence")
        nameFilters: [qsTr("Ekos sequence (*.esq)")]
        onAccepted: {
            // A local path, as the scheduler stores it.
            sequenceField.text = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""))
        }
    }
}
