/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// A flat button. "kind" picks its color: "normal", "primary" or "danger" (outlined in red).
Button {
    id: button

    property string kind: "normal"

    readonly property color fillColor: kind === "primary" ? Theme.accent
                                       : kind === "danger" ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.14)
                                       : Theme.surfaceRaised

    implicitHeight: Theme.controlHeight
    leftPadding: 14
    rightPadding: 14
    font.pixelSize: Theme.fontNormal
    hoverEnabled: true

    contentItem: Text {
        text: button.text
        font: button.font
        color: button.kind === "primary" ? Theme.onAccent : button.kind === "danger" ? Theme.danger : Theme.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: Theme.controlRadius
        color: button.fillColor
        border.color: button.kind === "danger" ? Theme.danger : button.kind === "normal" ? Theme.border : "transparent"
        opacity: button.enabled ? (button.down ? 0.75 : (button.hovered ? 0.9 : 1.0)) : 0.35
    }
}
