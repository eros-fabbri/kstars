/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma Singleton

import QtQuick

// Colors, sizes and fonts of the Ekos interface. Night mode turns everything red to keep dark adaptation.
QtObject {
    property bool nightMode: false
    // How bright the whole interface is, 0.15 to 1; lower it at the telescope to keep dark adaptation.
    property real brightness: 1.0

    readonly property color background: nightMode ? "#0a0000" : "#0e1116"
    readonly property color surface: nightMode ? "#140303" : "#161b22"
    readonly property color surfaceRaised: nightMode ? "#1e0505" : "#1f2630"
    readonly property color border: nightMode ? "#3a0a0a" : "#2a323d"
    readonly property color text: nightMode ? "#e04040" : "#e6edf3"
    readonly property color textMuted: nightMode ? "#902828" : "#8b97a6"
    readonly property color accent: nightMode ? "#ff3030" : "#4c8dff"
    readonly property color success: nightMode ? "#c03030" : "#3fb950"
    readonly property color warning: nightMode ? "#d04040" : "#d29922"
    readonly property color danger: nightMode ? "#ff2020" : "#f85149"
    readonly property color onAccent: nightMode ? "#0a0000" : "#ffffff"

    readonly property int radius: 10
    readonly property int spacing: 12
    readonly property int padding: 16

    readonly property int fontSmall: 12
    readonly property int fontNormal: 14
    readonly property int fontLarge: 18
    readonly property int fontHuge: 28
    readonly property string monoFont: "Menlo"
}
