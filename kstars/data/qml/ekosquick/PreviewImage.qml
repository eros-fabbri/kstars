/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// The latest image Ekos received. The revision in the source makes QML reload it for every new frame.
Rectangle {
    color: "black"
    radius: Theme.radius - 2
    clip: true

    Image {
        id: image
        anchors.fill: parent
        anchors.margins: 1
        // The provider reads Ekos objects, so it must run in the GUI thread: no asynchronous loading.
        asynchronous: false
        cache: false
        // Full frames can be 24 MP or more: load them at screen size.
        sourceSize: Qt.size(2048, 2048)
        fillMode: Image.PreserveAspectFit
        smooth: true
        // In night mode the provider renders the frame in red instead of white stars.
        source: ekos.previewRevision > 0
                ? "image://ekos/preview/" + ekos.previewRevision + (Theme.nightMode ? "/night" : "")
                : ""
    }

    Text {
        visible: ekos.previewRevision === 0
        anchors.centerIn: parent
        text: qsTr("No image yet")
        color: Theme.textMuted
        font.pixelSize: Theme.fontNormal
    }
}
