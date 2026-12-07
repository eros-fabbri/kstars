/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// A caption above a value, for coordinates and measurements. An empty value shows a dash.
ColumnLayout {
    id: valueLabel

    property string caption
    property string value
    property bool large: false

    spacing: 2

    Text {
        text: valueLabel.caption
        color: Theme.textMuted
        font.pixelSize: Theme.fontSmall
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
    }
    Text {
        text: valueLabel.value !== "" ? valueLabel.value : "—"
        color: Theme.text
        font.family: Theme.monoFont
        font.pixelSize: valueLabel.large ? Theme.fontHuge : Theme.fontLarge
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
}
