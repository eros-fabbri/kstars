/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// When the night starts and ends for the scheduler, and what it does around it.
Card {
    id: options

    property var scheduler
    readonly property var night: scheduler.nightSettings

    title: qsTr("Night options")
    available: scheduler.available

    function setNumber(key, field) {
        const value = Number(field.text.replace(",", "."))
        if (!isNaN(value) && value !== options.night[key])
            scheduler.setNightSetting(key, value)
        field.text = String(options.night[key])
    }

    GridLayout {
        columns: 2
        columnSpacing: Theme.spacing
        rowSpacing: 6
        enabled: !options.scheduler.running
        Layout.fillWidth: true

        FieldLabel { text: qsTr("Dusk offset (h)") }
        FieldLabel { text: qsTr("Dawn offset (h)") }
        InputField {
            id: duskField
            text: String(options.night.duskOffset)
            validator: RegularExpressionValidator { regularExpression: /-?[0-9]?([.,][0-9]*)?/ }
            onEditingFinished: options.setNumber("duskOffset", duskField)
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        InputField {
            id: dawnField
            text: String(options.night.dawnOffset)
            validator: RegularExpressionValidator { regularExpression: /-?[0-9]?([.,][0-9]*)?/ }
            onEditingFinished: options.setNumber("dawnOffset", dawnField)
            Layout.fillWidth: true
            Layout.preferredWidth: 1
        }
        FieldLabel { text: qsTr("Stop before dawn (min)"); Layout.columnSpan: 2; Layout.topMargin: 4 }
        InputField {
            id: preDawnField
            text: String(options.night.preDawn)
            validator: IntValidator { bottom: 0; top: 300 }
            onEditingFinished: options.setNumber("preDawn", preDawnField)
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.columnSpan: 1
        }
    }

    CheckRow {
        text: qsTr("Startup procedure")
        hint: qsTr("Unpark the mount and open the caps before the first job")
        checked: options.night.startupProcedure
        enabled: !options.scheduler.running
        onToggled: options.scheduler.setNightSetting("startupProcedure", checked)
        Layout.fillWidth: true
    }
    CheckRow {
        text: qsTr("Shutdown procedure")
        hint: qsTr("Park the mount and close the caps after the last job, or at dawn")
        checked: options.night.shutdownProcedure
        enabled: !options.scheduler.running
        onToggled: options.scheduler.setNightSetting("shutdownProcedure", checked)
        Layout.fillWidth: true
    }
    CheckRow {
        text: qsTr("Remember job progress")
        hint: qsTr("Count the frames already on disk for each job")
        checked: options.night.rememberProgress
        enabled: !options.scheduler.running
        onToggled: options.scheduler.setNightSetting("rememberProgress", checked)
        Layout.fillWidth: true
    }
}
