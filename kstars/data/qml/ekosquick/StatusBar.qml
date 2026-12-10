/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// Always at the bottom of the window: what the mount, capture, guiding, focus and scheduler are doing now.
// Each part opens its page.
Rectangle {
    id: bar

    signal openPage(int page)

    implicitHeight: 34
    color: Theme.surface

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.border
    }

    component Part: Item {
        id: part
        property string caption
        property string value
        property color valueColor: Theme.text
        property int page: 0
        property real progress: -1
        visible: value !== ""
        implicitWidth: row.implicitWidth + 24
        implicitHeight: bar.implicitHeight
        Layout.fillHeight: true

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: Theme.controlRadius
            color: hover.hovered ? Theme.surfaceRaised : "transparent"
        }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: part.caption
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: part.value
                color: part.valueColor
                font.pixelSize: Theme.fontSmall
                font.features: Theme.tabular
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                visible: part.progress >= 0
                width: 50
                height: 4
                radius: 2
                color: Theme.surfaceRaised
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, part.progress))
                    height: parent.height
                    radius: 2
                    color: Theme.accent
                }
            }
        }
        HoverHandler { id: hover }
        TapHandler { onTapped: bar.openPage(part.page) }
    }

    component Divider: Rectangle {
        Layout.preferredWidth: 1
        Layout.preferredHeight: 16
        Layout.alignment: Qt.AlignVCenter
        color: Theme.border
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.spacing
        anchors.rightMargin: Theme.spacing
        spacing: 2

        Part {
            caption: qsTr("Mount")
            value: ekos.mount.available ? ekos.mount.statusText : ""
            valueColor: ekos.mount.tracking ? Theme.success : ekos.mount.slewing ? Theme.warning : Theme.text
            page: 1
        }
        Part {
            // The flip status says what it is, e.g. "Meridian flip in 01h 12m".
            caption: ""
            value: ekos.mount.available ? ekos.mount.flipStatus : ""
            page: 1
        }
        Divider { visible: ekos.capture.available }
        Part {
            caption: qsTr("Capture")
            value: !ekos.capture.available ? ""
                   : ekos.capture.running || ekos.capture.paused
                     ? (ekos.capture.activeJob + (ekos.capture.remaining !== "" ? "  " + ekos.capture.remaining : ""))
                     : ekos.capture.statusText
            valueColor: ekos.capture.running ? Theme.success : Theme.text
            progress: ekos.capture.running || ekos.capture.paused ? ekos.capture.progress : -1
            page: 2
        }
        Divider { visible: ekos.guide.available }
        Part {
            caption: qsTr("Guide")
            value: !ekos.guide.available ? ""
                   : ekos.guide.guiding && ekos.guide.rmsTotal > 0 ? "RMS " + ekos.guide.rmsTotal.toFixed(2) + "″"
                   : ekos.guide.statusText
            valueColor: !ekos.guide.guiding ? Theme.text
                        : ekos.guide.rmsTotal > 2 ? Theme.danger : ekos.guide.rmsTotal > 1 ? Theme.warning : Theme.success
            page: 5
        }
        Divider { visible: ekos.focus.available && ekos.focus.hfr > 0 }
        Part {
            caption: qsTr("HFR")
            value: ekos.focus.available && ekos.focus.hfr > 0 ? ekos.focus.hfr.toFixed(2) : ""
            page: 3
        }
        Item { Layout.fillWidth: true }
        Part {
            caption: qsTr("Scheduler")
            value: !ekos.scheduler.available ? ""
                   : ekos.scheduler.running && ekos.scheduler.currentTarget !== "" ? ekos.scheduler.currentTarget
                   : ekos.scheduler.statusText
            valueColor: ekos.scheduler.running ? Theme.success : Theme.text
            page: 6
        }
        Part {
            caption: ""
            value: Qt.formatTime(clock.now, "HH:mm")
            valueColor: Theme.textMuted
            page: 6
        }
    }

    Timer {
        id: clock
        property date now: new Date()
        interval: 15000
        running: true
        repeat: true
        onTriggered: now = new Date()
    }
}
