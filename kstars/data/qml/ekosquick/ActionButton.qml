/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// A flat button. "kind" picks its color: "normal", "primary" or "danger".
Button {
    id: button

    property string kind: "normal"

    readonly property color fillColor: kind === "primary" ? Theme.accent
                                       : kind === "danger" ? Theme.danger
                                       : Theme.surfaceRaised

    implicitHeight: 40
    leftPadding: 18
    rightPadding: 18
    font.pixelSize: Theme.fontNormal
    hoverEnabled: true

    contentItem: Text {
        text: button.text
        font: button.font
        color: button.kind === "normal" ? Theme.text : Theme.onAccent
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: Theme.radius - 2
        color: button.fillColor
        border.color: button.kind === "normal" ? Theme.border : "transparent"
        opacity: button.enabled ? (button.down ? 0.75 : (button.hovered ? 0.9 : 1.0)) : 0.35
    }
}
