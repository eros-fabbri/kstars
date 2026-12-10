/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// An entry of the navigation rail: a line icon and the page name on one row.
AbstractButton {
    id: nav

    property string iconName
    property bool active: false
    // Something went wrong on this page and the user has not dismissed it.
    property bool alert: false

    implicitWidth: 156
    implicitHeight: 36
    hoverEnabled: true

    background: Rectangle {
        color: nav.active ? Theme.surfaceRaised : (nav.hovered ? Qt.rgba(Theme.surfaceRaised.r, Theme.surfaceRaised.g, Theme.surfaceRaised.b, 0.5) : "transparent")

        Rectangle {
            visible: nav.active
            width: 2
            height: parent.height
            color: Theme.accent
        }
    }

    contentItem: Item {
        Icon {
            id: glyph
            name: nav.iconName
            color: nav.active ? Theme.accent : Theme.textMuted
            width: 18
            height: 18
            x: Theme.padding
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: nav.text
            color: nav.active ? Theme.text : Theme.textMuted
            font.pixelSize: Theme.fontNormal
            anchors.left: glyph.right
            anchors.leftMargin: 10
            anchors.right: marker.left
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
        }
        Rectangle {
            id: marker
            visible: nav.alert
            width: 7
            height: 7
            radius: 3.5
            color: Theme.danger
            anchors.right: parent.right
            anchors.rightMargin: Theme.padding
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
