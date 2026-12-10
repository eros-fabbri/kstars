/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic

// A drop-down list of strings in the colors of the theme.
ComboBox {
    id: box

    implicitHeight: Theme.controlHeight
    font.pixelSize: Theme.fontNormal

    contentItem: Text {
        leftPadding: 10
        rightPadding: box.indicator.width + 8
        text: box.displayText
        font: box.font
        color: Theme.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        x: box.width - width - 12
        y: (box.height - height) / 2
        text: "▾"
        color: Theme.textMuted
        font.pixelSize: Theme.fontNormal
    }

    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.background
        border.color: box.activeFocus ? Theme.accent : Theme.border
        opacity: box.enabled ? 1.0 : 0.5
    }

    delegate: ItemDelegate {
        id: entry
        required property var modelData
        required property int index
        width: box.width
        highlighted: box.highlightedIndex === index

        contentItem: Text {
            text: entry.modelData
            color: Theme.text
            font: box.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: entry.highlighted ? Theme.surfaceRaised : Theme.surface
        }
    }

    popup.background: Rectangle {
        color: Theme.surface
        border.color: Theme.border
        radius: Theme.controlRadius
    }
}
