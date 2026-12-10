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

    implicitHeight: Theme.controlHeight
    implicitWidth: row.implicitWidth + 8
    color: "transparent"

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Rectangle {
            id: dot
            implicitWidth: 7
            implicitHeight: 7
            radius: 3.5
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
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
    }
}
