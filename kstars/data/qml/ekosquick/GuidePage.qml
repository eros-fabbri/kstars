/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// Autoguiding: calibrate, guide, dither and stop, with the RMS error and its recent history.
ColumnLayout {
    spacing: Theme.padding

    readonly property var guide: ekos.guide

    Card {
        title: qsTr("Guiding")
        status: guide.statusText
        statusColor: guide.guiding ? Theme.success : guide.busy ? Theme.warning : Theme.textMuted
        available: guide.available
        Layout.fillWidth: true

        RowLayout {
            spacing: Theme.padding * 2
            Layout.fillWidth: true

            ValueLabel { caption: qsTr("RMS RA"); value: guide.guiding ? guide.rmsRA.toFixed(2) + "\"" : ""; large: true; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("RMS Dec"); value: guide.guiding ? guide.rmsDE.toFixed(2) + "\"" : ""; large: true; Layout.fillWidth: true }
            ValueLabel { caption: qsTr("RMS total"); value: guide.guiding ? guide.rmsTotal.toFixed(2) + "\"" : ""; large: true; Layout.fillWidth: true }
        }

        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            ActionButton {
                text: qsTr("Guide")
                kind: "primary"
                enabled: !guide.busy
                onClicked: guide.guide()
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
            ActionButton {
                text: qsTr("Calibrate")
                enabled: !guide.busy
                onClicked: guide.calibrate()
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
            ActionButton {
                text: qsTr("Dither")
                enabled: guide.guiding
                onClicked: guide.dither()
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
            ActionButton {
                text: qsTr("Stop")
                kind: "danger"
                enabled: guide.busy
                onClicked: guide.abort()
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
        }
    }

    Card {
        title: qsTr("RMS history")
        available: guide.available
        Layout.fillWidth: true
        Layout.fillHeight: true

        RmsChart {
            guide: ekos.guide
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
