/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import org.kde.kstars.ekosquick

// The Ekos equipment profile. It can only change while INDI is stopped.
ComboBox {
    id: box

    model: ekos.profiles
    currentIndex: Math.max(0, ekos.profiles.indexOf(ekos.currentProfile))
    enabled: ekos.indiStatus === EkosBridge.Idle
    implicitHeight: 40
    font.pixelSize: Theme.fontNormal

    onActivated: function(index) {
        ekos.currentProfile = ekos.profiles[index]
    }

    contentItem: Text {
        leftPadding: 14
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
        radius: Theme.radius - 2
        color: Theme.surfaceRaised
        border.color: box.activeFocus ? Theme.accent : Theme.border
        opacity: box.enabled ? 1.0 : 0.5
    }

    delegate: ItemDelegate {
        id: entry
        required property string modelData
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
        radius: Theme.radius - 2
    }
}
