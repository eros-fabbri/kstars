/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// A label with a switch on the right, for an on/off setting.
RowLayout {
    id: row

    property alias text: label.text
    property alias checked: toggle.checked
    property string hint
    signal toggled()

    spacing: Theme.spacing

    ColumnLayout {
        spacing: 2
        Layout.fillWidth: true

        Text {
            id: label
            color: Theme.text
            font.pixelSize: Theme.fontNormal
            Layout.fillWidth: true
        }
        Text {
            visible: row.hint !== ""
            text: row.hint
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
    ToggleSwitch {
        id: toggle
        onToggled: row.toggled()
    }
}
