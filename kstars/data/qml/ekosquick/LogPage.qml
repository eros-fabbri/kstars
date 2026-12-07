/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// The Ekos log, newest message first.
Card {
    title: qsTr("Ekos log")

    ListView {
        id: list
        model: ekos.log
        clip: true
        spacing: 2
        Layout.fillWidth: true
        Layout.fillHeight: true
        ScrollBar.vertical: ScrollBar {}

        delegate: Text {
            required property string modelData
            width: list.width - 12
            text: modelData
            color: Theme.text
            font.family: Theme.monoFont
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        }
    }
}
