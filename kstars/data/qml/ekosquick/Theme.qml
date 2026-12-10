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

    // Graphite with an amber accent, like an instrument panel; at night every color is a red.
    readonly property color background: nightMode ? "#080000" : "#101112"
    readonly property color surface: nightMode ? "#0e0101" : "#151618"
    readonly property color surfaceRaised: nightMode ? "#170303" : "#1d1e21"
    readonly property color border: nightMode ? "#2a0707" : "#2a2b2f"
    readonly property color text: nightMode ? "#d83a30" : "#dcd8d0"
    readonly property color textMuted: nightMode ? "#7a2219" : "#8c8981"
    readonly property color accent: nightMode ? "#e8392c" : "#d4a24c"
    readonly property color success: nightMode ? "#b8342a" : "#93b678"
    readonly property color warning: nightMode ? "#cc3a2e" : "#e0913f"
    readonly property color danger: nightMode ? "#ff3b2f" : "#d65a4a"
    readonly property color onAccent: nightMode ? "#080000" : "#17140f"

    // Panels and controls are nearly square.
    readonly property int radius: 4
    readonly property int controlRadius: 3
    readonly property int spacing: 10
    readonly property int padding: 14
    readonly property int controlHeight: 32

    readonly property int fontSmall: 12
    readonly property int fontNormal: 13
    readonly property int fontLarge: 15
    readonly property int fontHuge: 26
    // Figures of equal width in the system font, so numbers do not jump as they change.
    readonly property var tabular: ({ "tnum": 1 })
    readonly property string monoFont: "Menlo"
}
