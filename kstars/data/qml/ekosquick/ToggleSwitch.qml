/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// An on/off switch in the colors of the theme, red in night mode like the rest of the interface.
Switch {
    id: control

    padding: 0
    implicitWidth: 36
    implicitHeight: 20

    indicator: Rectangle {
        x: control.leftPadding
        y: (control.height - height) / 2
        implicitWidth: 36
        implicitHeight: 20
        radius: Theme.controlRadius
        color: control.checked ? Theme.accent : Theme.surfaceRaised
        border.width: 1
        border.color: control.checked ? Theme.accent : Theme.border
        opacity: control.enabled ? 1.0 : 0.4

        Rectangle {
            width: 14
            height: 14
            radius: 2
            y: 3
            x: control.checked ? parent.width - width - 3 : 3
            color: control.checked ? Theme.onAccent : Theme.textMuted

            Behavior on x {
                NumberAnimation { duration: 120 }
            }
        }
    }
    contentItem: Item {}
}
