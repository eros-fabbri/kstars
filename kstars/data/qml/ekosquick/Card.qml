/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// A panel with a title, an optional status on the right, and content laid out in a column. When "available"
// is false, the content is replaced by a message saying the module is not running.
Rectangle {
    id: card

    property string title
    property string status
    property color statusColor: Theme.textMuted
    property bool available: true
    property string unavailableText: qsTr("Start Ekos to use this module")
    default property alias content: body.data

    color: Theme.surface
    radius: Theme.radius
    border.color: Theme.border
    implicitHeight: column.implicitHeight + 2 * Theme.padding
    implicitWidth: column.implicitWidth + 2 * Theme.padding

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Theme.padding
        spacing: Theme.spacing

        RowLayout {
            Layout.fillWidth: true
            visible: card.title !== ""

            Text {
                text: card.title
                color: Theme.text
                font.pixelSize: Theme.fontLarge
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                text: card.status
                visible: card.available && card.status !== ""
                color: card.statusColor
                font.pixelSize: Theme.fontSmall
            }
        }
        // A hairline under the title, as on a printed form.
        Rectangle {
            visible: card.title !== ""
            color: Theme.border
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.leftMargin: -Theme.padding
            Layout.rightMargin: -Theme.padding
        }

        ColumnLayout {
            id: body
            visible: card.available
            spacing: Theme.spacing
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        Text {
            visible: !card.available
            text: card.unavailableText
            color: Theme.textMuted
            font.pixelSize: Theme.fontNormal
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 48
        }
    }
}
