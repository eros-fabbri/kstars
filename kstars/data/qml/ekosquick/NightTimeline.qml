/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// The astronomical night from dusk to dawn, with the scheduled jobs on it and a mark at the current time.
ColumnLayout {
    id: timeline

    // Start and end of the night shown.
    property date nightStart
    property date nightEnd
    // Maps with name, startTime and endTime.
    property var jobs: []
    // Updated every minute, for the current time mark.
    property date now: new Date()

    readonly property bool valid: !isNaN(nightStart.getTime()) && !isNaN(nightEnd.getTime())
                                  && nightEnd > nightStart
    readonly property real span: valid ? nightEnd - nightStart : 1

    function fraction(time) {
        return Math.max(0, Math.min(1, (time - nightStart) / span))
    }
    function hhmm(time) {
        return Qt.formatTime(time, "hh:mm")
    }

    spacing: 6

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: timeline.now = new Date()
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 44

        Rectangle {
            id: bar
            anchors.fill: parent
            radius: Theme.radius - 4
            color: Theme.surfaceRaised
            border.color: Theme.border
        }

        Repeater {
            model: timeline.valid ? timeline.jobs : []
            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool scheduled: modelData.startTime !== undefined
                                                  && !isNaN(new Date(modelData.startTime).getTime())
                readonly property real startX: scheduled ? timeline.fraction(new Date(modelData.startTime)) : 0
                readonly property real endX: {
                    if (!scheduled)
                        return 0
                    const end = new Date(modelData.endTime)
                    return isNaN(end.getTime()) ? 1 : timeline.fraction(end)
                }

                visible: scheduled && endX > startX
                x: startX * bar.width
                width: Math.max(2, (endX - startX) * bar.width)
                y: 4
                height: bar.height - 8
                radius: 4
                color: Theme.accent
                opacity: index % 2 === 0 ? 0.85 : 0.6

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    text: parent.modelData.name
                    color: Theme.onAccent
                    font.pixelSize: Theme.fontSmall
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
        }

        // Current time.
        Rectangle {
            visible: timeline.valid && timeline.now > timeline.nightStart && timeline.now < timeline.nightEnd
            x: timeline.fraction(timeline.now) * bar.width - 1
            width: 2
            height: parent.height + 8
            y: -4
            color: Theme.warning
        }

        Text {
            anchors.centerIn: parent
            visible: !timeline.valid
            text: qsTr("Night times are not available")
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: timeline.valid

        Text {
            text: qsTr("Dusk %1").arg(timeline.hhmm(timeline.nightStart))
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
        Item { Layout.fillWidth: true }
        Text {
            text: qsTr("Dawn %1").arg(timeline.hhmm(timeline.nightEnd))
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
    }
}
