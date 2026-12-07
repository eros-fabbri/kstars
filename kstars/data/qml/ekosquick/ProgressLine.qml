/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// A thin progress bar. "value" goes from 0 to 100.
Rectangle {
    id: line

    property real value: 0

    implicitHeight: 6
    radius: height / 2
    color: Theme.surfaceRaised

    Rectangle {
        width: parent.width * Math.max(0, Math.min(100, line.value)) / 100
        height: parent.height
        radius: parent.radius
        color: Theme.accent

        Behavior on width {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }
    }
}
