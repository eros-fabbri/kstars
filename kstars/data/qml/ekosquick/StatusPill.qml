/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// A small label with a colored dot for an EkosBridge.Status value.
Rectangle {
    id: pill

    property string label
    property int status: EkosBridge.Idle

    readonly property color dotColor: status === EkosBridge.Success ? Theme.success
                                      : status === EkosBridge.Pending ? Theme.warning
                                      : status === EkosBridge.Error ? Theme.danger
                                      : Theme.textMuted

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 24
    radius: height / 2
    color: Theme.surfaceRaised
    border.color: Theme.border

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
            id: dot
            implicitWidth: 9
            implicitHeight: 9
            radius: 4.5
            color: pill.dotColor

            // Blinks while the status is pending.
            SequentialAnimation on opacity {
                running: pill.status === EkosBridge.Pending
                loops: Animation.Infinite
                NumberAnimation { to: 0.3; duration: 600 }
                NumberAnimation { to: 1.0; duration: 600 }
                onRunningChanged: if (!running) dot.opacity = 1.0
            }
        }
        Text {
            text: pill.label
            color: Theme.text
            font.pixelSize: Theme.fontSmall
        }
    }
}
