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
    implicitHeight: Theme.controlHeight
    leftPadding: 10
    rightPadding: 10

    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.background
        border.color: field.activeFocus ? Theme.accent : Theme.border
        opacity: field.enabled ? 1.0 : 0.5
    }
}
