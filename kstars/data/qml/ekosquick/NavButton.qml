/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// An entry of the navigation rail. "symbol" is a short glyph shown above the label.
AbstractButton {
    id: nav

    property string symbol
    property bool active: false

    implicitWidth: 84
    implicitHeight: 68
    hoverEnabled: true

    background: Rectangle {
        radius: Theme.radius
        color: nav.active ? Theme.surfaceRaised : (nav.hovered ? Theme.surface : "transparent")
        border.color: nav.active ? Theme.border : "transparent"

        Rectangle {
            visible: nav.active
            width: 3
            height: parent.height * 0.5
            radius: 1.5
            color: Theme.accent
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    contentItem: Column {
        spacing: 4

        Text {
            text: nav.symbol
            color: nav.active ? Theme.accent : Theme.textMuted
            font.pixelSize: 22
            anchors.horizontalCenter: parent.horizontalCenter
        }
        Text {
            text: nav.text
            color: nav.active ? Theme.text : Theme.textMuted
            font.pixelSize: Theme.fontSmall
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
