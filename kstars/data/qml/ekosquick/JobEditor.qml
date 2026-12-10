/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

// The form of a capture job: frame type, filter, exposure, count, delay, ISO or gain, and binning. It adds a
// job, or changes the one at editIndex.
Card {
    id: editor

    property var capture
    // -1 adds a new job.
    property int editIndex: -1
    readonly property var options: capture.jobOptions
    readonly property var types: options.types ? Array.from(options.types) : []
    readonly property var filters: options.filters ? Array.from(options.filters) : []
    readonly property var isos: options.isos ? Array.from(options.isos) : []
    readonly property var binnings: {
        const list = []
        for (let i = 1; i <= (options.binMax || 1); ++i)
            list.push(i + "×" + i)
        return list
    }
    property string message
    readonly property var uploads: options.uploads ? Array.from(options.uploads) : []

    title: editIndex < 0 ? qsTr("New job") : qsTr("Job %1").arg(editIndex + 1)
    available: capture.available && types.length > 0
    unavailableText: qsTr("Connect a camera to make capture jobs")

    // Fills the form from a job, or with the last values for a new one.
    function load(index) {
        editIndex = index
        message = ""
        if (index < 0)
            return
        const job = capture.jobSettings(index)
        typeBox.currentIndex = Math.max(0, types.indexOf(job.type))
        filterBox.currentIndex = Math.max(0, filters.indexOf(job.filter))
        exposureField.text = String(job.exposure)
        countField.text = String(job.count)
        delayField.text = String(job.delay)
        isoBox.currentIndex = Math.max(0, isos.indexOf(job.iso))
        gainField.text = job.gain >= 0 ? String(job.gain) : ""
        binBox.currentIndex = Math.max(0, job.binning - 1)
        directoryField.text = job.directory || ""
        formatField.text = job.format || ""
        suffixField.text = String(job.suffix || 3)
        uploadBox.currentIndex = Math.max(0, job.upload || 0)
        remoteField.text = job.remoteDirectory || ""
    }

    // A new job starts with the folder and name format of Classic Ekos' job editor.
    function loadFileDefaults() {
        if (directoryField.text === "")
            directoryField.text = options.directory || ""
        if (formatField.text === "")
            formatField.text = options.format || ""
        if (suffixField.text === "")
            suffixField.text = String(options.suffix || 3)
        if (remoteField.text === "")
            remoteField.text = options.remoteDirectory || ""
        if (options.upload !== undefined && editIndex < 0)
            uploadBox.currentIndex = options.upload
    }
    onOptionsChanged: loadFileDefaults()
    Component.onCompleted: loadFileDefaults()

    function settings() {
        return {
            type: typeBox.currentText,
            filter: filters.length > 0 ? filterBox.currentText : "",
            exposure: Number(exposureField.text.replace(",", ".")),
            count: parseInt(countField.text) || 0,
            delay: parseInt(delayField.text) || 0,
            iso: isos.length > 0 ? isoBox.currentText : "",
            gain: gainField.text !== "" ? Number(gainField.text.replace(",", ".")) : -1,
            binning: binBox.currentIndex + 1,
            directory: directoryField.text.trim(),
            format: formatField.text.trim(),
            suffix: parseInt(suffixField.text) || 3,
            upload: uploads.length > 0 ? uploadBox.currentIndex : -1,
            remoteDirectory: remoteField.text.trim()
        }
    }

    function apply() {
        const error = editIndex < 0 ? capture.addJob(settings()) : capture.updateJob(editIndex, settings())
        message = error
        if (error === "" && editIndex >= 0)
            editIndex = -1
    }

    GridLayout {
        columns: 2
        columnSpacing: Theme.spacing
        rowSpacing: 6
        enabled: !capture.running && !capture.paused
        Layout.fillWidth: true

        FieldLabel { text: qsTr("Type") }
        FieldLabel { text: qsTr("Filter") }
        ChoiceBox {
            id: typeBox
            model: editor.types
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        ChoiceBox {
            id: filterBox
            // Without a filter wheel the box stays, so that the grid keeps its columns.
            enabled: editor.filters.length > 0
            model: editor.filters.length > 0 ? editor.filters : [qsTr("None")]
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }

        FieldLabel { text: qsTr("Exposure (s)"); Layout.topMargin: 4 }
        FieldLabel { text: qsTr("Count"); Layout.topMargin: 4 }
        InputField {
            id: exposureField
            text: "120"
            inputMethodHints: Qt.ImhFormattedNumbersOnly
            validator: RegularExpressionValidator { regularExpression: /[0-9]*[.,]?[0-9]*/ }
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        InputField {
            id: countField
            text: "20"
            validator: IntValidator { bottom: 1; top: 100000 }
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }

        FieldLabel {
            text: editor.isos.length > 0 ? qsTr("ISO") : qsTr("Gain")
            visible: editor.isos.length > 0 || editor.options.hasGain === true
            Layout.topMargin: 4
        }
        FieldLabel { text: qsTr("Binning"); Layout.topMargin: 4 }
        Item {
            visible: editor.isos.length > 0 || editor.options.hasGain === true
            implicitHeight: 40
            Layout.fillWidth: true
            Layout.preferredWidth: 1

            ChoiceBox {
                id: isoBox
                anchors.fill: parent
                visible: editor.isos.length > 0
                model: editor.isos
            }
            InputField {
                id: gainField
                anchors.fill: parent
                visible: editor.isos.length === 0
                placeholderText: qsTr("Camera default")
                validator: RegularExpressionValidator { regularExpression: /[0-9]*[.,]?[0-9]*/ }
            }
        }
        ChoiceBox {
            id: binBox
            model: editor.binnings
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }

        FieldLabel { text: qsTr("Delay between frames (s)"); Layout.columnSpan: 2; Layout.topMargin: 4 }
        InputField {
            id: delayField
            text: "0"
            validator: IntValidator { bottom: 0; top: 3600 }
            Layout.columnSpan: 2
            Layout.fillWidth: true
        }

        // Where the frames go.
        FieldLabel { text: qsTr("Folder"); Layout.columnSpan: 2; Layout.topMargin: 4 }
        RowLayout {
            spacing: 8
            Layout.columnSpan: 2
            Layout.fillWidth: true

            InputField {
                id: directoryField
                placeholderText: qsTr("Folder on this computer")
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Browse…")
                onClicked: folderDialog.open()
            }
        }

        FieldLabel { text: qsTr("File name"); Layout.topMargin: 4 }
        FieldLabel { text: qsTr("Number digits"); Layout.topMargin: 4 }
        InputField {
            id: formatField
            placeholderText: "/%t/%T/%F/%t_%T_%F_%e"
            Layout.fillWidth: true
            Layout.preferredWidth: 2
        }
        InputField {
            id: suffixField
            validator: IntValidator { bottom: 1; top: 10 }
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        Text {
            text: qsTr("%t target · %T type · %F filter · %e exposure · %D date · %B binning · %I ISO · %G gain · %P pier side")
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.columnSpan: 2
            Layout.fillWidth: true
        }

        FieldLabel {
            text: qsTr("Save the frames")
            visible: editor.uploads.length > 0
            Layout.columnSpan: 2
            Layout.topMargin: 4
        }
        ChoiceBox {
            id: uploadBox
            visible: editor.uploads.length > 0
            // Locally (on this computer), remotely (where the INDI server runs), or both.
            model: [qsTr("On this computer"), qsTr("Where INDI runs"), qsTr("Both")]
            Layout.columnSpan: 2
            Layout.fillWidth: true
        }
        InputField {
            id: remoteField
            visible: editor.uploads.length > 0 && uploadBox.currentIndex > 0
            placeholderText: qsTr("Folder where INDI runs")
            Layout.columnSpan: 2
            Layout.fillWidth: true
        }
    }

    FolderDialog {
        // At night the dialog is drawn by the interface, in red, not by the system in white.
        options: Theme.nightMode ? FolderDialog.DontUseNativeDialog : 0
        id: folderDialog
        title: qsTr("Folder for the frames")
        onAccepted: directoryField.text = decodeURIComponent(selectedFolder.toString().replace(/^file:\/\//, ""))
    }

    Text {
        visible: editor.message !== ""
        text: editor.message
        color: Theme.danger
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
            enabled: !editor.capture.running && !editor.capture.paused && exposureField.text !== ""
                     && countField.text !== ""
            onClicked: editor.apply()
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
    }
}
