/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kstars.ekosquick

// The Ekos equipment profile. It can only change while INDI is stopped.
ChoiceBox {
    model: ekos.profiles
    currentIndex: Math.max(0, ekos.profiles.indexOf(ekos.currentProfile))
    enabled: ekos.indiStatus === EkosBridge.Idle

    onActivated: function(index) {
        ekos.currentProfile = ekos.profiles[index]
    }
}
