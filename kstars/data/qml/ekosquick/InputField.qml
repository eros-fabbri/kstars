/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// A text field in the colors of the theme.
TextField {
    id: field

    color: Theme.text
    placeholderTextColor: Theme.textMuted
    selectionColor: Theme.accent
    selectedTextColor: Theme.onAccent
    font.pixelSize: Theme.fontNormal
    implicitHeight: 40
    leftPadding: 12
    rightPadding: 12

    background: Rectangle {
        radius: Theme.radius - 2
        color: Theme.surfaceRaised
        border.color: field.activeFocus ? Theme.accent : Theme.border
        opacity: field.enabled ? 1.0 : 0.5
    }
}
