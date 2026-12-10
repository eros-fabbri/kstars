/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// The latest thing that went wrong (guide star lost, plate solving or autofocus failed, a sequence aborted...),
// until it is dismissed, with a way to the page concerned.
Rectangle {
    id: banner

    // Page index of each alert source.
    readonly property var pageOf: ({ mount: 1, capture: 2, focus: 3, align: 4, guide: 5, scheduler: 6, equipment: 7 })
    readonly property var latest: ekos.alerts.length > 0 ? ekos.alerts[ekos.alerts.length - 1] : null
    signal openPage(int page)

    visible: latest !== null
    implicitHeight: visible ? 44 : 0
    color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.16)

    Rectangle {
        width: 4
        height: parent.height
        color: Theme.danger
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.padding + 4
        anchors.rightMargin: Theme.padding
        spacing: Theme.spacing

        Text {
            text: "⚠"
            color: Theme.danger
            font.pixelSize: Theme.fontLarge
        }
        Text {
            text: banner.latest ? banner.latest.time + "  " + banner.latest.text : ""
            color: Theme.text
            font.pixelSize: Theme.fontNormal
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Text {
            visible: ekos.alerts.length > 1
            text: qsTr("%n more", "", ekos.alerts.length - 1)
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
        ActionButton {
            text: qsTr("Show")
            implicitHeight: 30
            onClicked: banner.openPage(banner.pageOf[banner.latest.source] || 0)
        }
        ActionButton {
            text: ekos.alerts.length > 1 ? qsTr("Dismiss all") : qsTr("Dismiss")
            implicitHeight: 30
            onClicked: ekos.alerts.length > 1 ? ekos.dismissAllAlerts() : ekos.dismissAlert(banner.latest.id)
        }
    }
}
