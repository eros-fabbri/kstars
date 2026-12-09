/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// A frame from Ekos with the tools to judge it: zoom (wheel, pinch, double click), fit or 100%,
// auto stretch, the stars Ekos finds with their HFR, the nine-panel view of corners and center to see
// tilt and coma, and the statistics with the histogram. "frame" is an ImageBridge.
Rectangle {
    id: viewer

    property var frame: ekos.preview
    property string emptyText: qsTr("No image yet")
    // Measure the stars of every new frame, e.g. to focus by hand.
    property bool showStars: false
    property bool showInfo: false
    property bool corners: false
    property bool fit: true
    property real zoom: 1

    readonly property int imageWidth: frame ? frame.imageWidth : 0
    readonly property int imageHeight: frame ? frame.imageHeight : 0
    readonly property bool hasImage: !!frame && frame.revision > 0 && imageWidth > 0
    readonly property real fitZoom: hasImage ? Math.min(flick.width / imageWidth, flick.height / imageHeight) : 1
    readonly property real scaleNow: fit ? fitZoom : zoom
    // A frame may give its own URL (the interface tests do); Ekos frames come from the image provider.
    readonly property string url: !hasImage ? ""
                                  : frame.url !== undefined ? frame.url
                                  : "image://ekos/" + frame.name + "/" + frame.revision + (Theme.nightMode ? "/night" : "")

    color: "black"
    radius: Theme.radius - 2
    clip: true

    function zoomAt(factor, px, py) {
        if (!hasImage)
            return
        const old = scaleNow
        const next = Math.max(Math.min(fitZoom, 1) * 0.5, Math.min(8, old * factor))
        // The image point under the cursor stays under the cursor.
        const ix = (flick.contentX + px - canvas.x) / old
        const iy = (flick.contentY + py - canvas.y) / old
        zoom = next
        fit = next <= fitZoom * 1.001
        if (!fit) {
            flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, ix * next - px))
            flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, iy * next - py))
        }
    }
    function showActualSize() {
        zoomAt(1 / scaleNow, flick.width / 2, flick.height / 2)
    }

    onShowStarsChanged: if (showStars && frame) frame.findStars()
    Connections {
        target: viewer.frame
        function onImageChanged() {
            if (viewer.showStars && viewer.hasImage && viewer.frame.stars.length === 0)
                viewer.frame.findStars()
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 1
        visible: !viewer.corners
        contentWidth: Math.max(width, canvas.width)
        contentHeight: Math.max(height, canvas.height)
        interactive: !viewer.fit
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Item {
            id: canvas
            width: viewer.imageWidth * viewer.scaleNow
            height: viewer.imageHeight * viewer.scaleNow
            x: Math.max(0, (flick.width - width) / 2)
            y: Math.max(0, (flick.height - height) / 2)

            Image {
                anchors.fill: parent
                // The provider reads Ekos objects, so it must run in the GUI thread.
                asynchronous: false
                // The revision is in the URL, so a cached image is always the right one.
                cache: true
                fillMode: Image.Stretch
                smooth: viewer.scaleNow < 1.5
                source: viewer.url
            }

            Repeater {
                model: viewer.showStars && viewer.frame ? viewer.frame.stars : []
                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property real r: Math.max(5, modelData.hfr * 3 * viewer.scaleNow)
                    x: modelData.x * viewer.scaleNow
                    y: modelData.y * viewer.scaleNow

                    Rectangle {
                        x: -parent.r
                        y: -parent.r
                        width: parent.r * 2
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.accent
                    }
                    Text {
                        visible: viewer.frame.stars.length <= 60 || viewer.scaleNow >= 0.5 || index < 15
                        x: parent.r + 2
                        y: -parent.r - 2
                        text: modelData.hfr > 0 ? modelData.hfr.toFixed(2) : ""
                        color: Theme.accent
                        font.pixelSize: Theme.fontSmall
                        style: Text.Outline
                        styleColor: "black"
                    }
                }
            }

            WheelHandler {
                target: null
                onWheel: function(event) {
                    const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                    if (dy === 0)
                        return
                    const p = canvas.mapToItem(flick, point.position.x, point.position.y)
                    viewer.zoomAt(dy > 0 ? 1.2 : 1 / 1.2, p.x, p.y)
                }
            }
            TapHandler {
                onDoubleTapped: function(eventPoint) {
                    if (viewer.fit) {
                        const p = canvas.mapToItem(flick, eventPoint.position.x, eventPoint.position.y)
                        viewer.zoomAt(1 / viewer.scaleNow, p.x, p.y)
                    } else {
                        viewer.fit = true
                    }
                }
            }
        }

        PinchHandler {
            target: null
            property real startZoom: 1
            onActiveChanged: if (active) startZoom = viewer.scaleNow
            onActiveScaleChanged: {
                if (!active)
                    return
                const factor = startZoom * activeScale / viewer.scaleNow
                viewer.zoomAt(factor, centroid.position.x - flick.contentX, centroid.position.y - flick.contentY)
            }
        }
    }

    // Corners, edges and center side by side at full resolution, to check tilt, coma and focus.
    Grid {
        id: panels
        visible: viewer.corners && viewer.hasImage
        anchors.centerIn: parent
        columns: 3
        spacing: 2
        readonly property real cell: Math.floor(Math.min((viewer.width - 8) / 3, (viewer.height - 8) / 3))
        readonly property real crop: Math.max(1, Math.min(viewer.imageWidth, viewer.imageHeight) / 6)

        Repeater {
            model: panels.visible ? 9 : 0
            delegate: Item {
                required property int index
                readonly property int col: index % 3
                readonly property int row: Math.floor(index / 3)
                readonly property real cx: col === 0 ? 0 : col === 1 ? (viewer.imageWidth - panels.crop) / 2 : viewer.imageWidth - panels.crop
                readonly property real cy: row === 0 ? 0 : row === 1 ? (viewer.imageHeight - panels.crop) / 2 : viewer.imageHeight - panels.crop
                readonly property real s: panels.cell / panels.crop
                width: panels.cell
                height: panels.cell
                clip: true

                Image {
                    x: -parent.cx * parent.s
                    y: -parent.cy * parent.s
                    width: viewer.imageWidth * parent.s
                    height: viewer.imageHeight * parent.s
                    asynchronous: false
                    cache: true
                    smooth: parent.s < 1.5
                    source: viewer.url
                }
            }
        }
    }

    Text {
        visible: !viewer.hasImage
        anchors.centerIn: parent
        text: viewer.emptyText
        color: Theme.textMuted
        font.pixelSize: Theme.fontNormal
    }

    component ToolChip: Rectangle {
        id: chip
        property string text
        property bool checked: false
        property bool busy: false
        signal clicked()
        implicitWidth: label.implicitWidth + 20
        implicitHeight: 30
        radius: 6
        color: checked ? Theme.accent : Qt.rgba(0, 0, 0, 0.65)
        border.width: 1
        border.color: checked ? Theme.accent : Theme.border

        Text {
            id: label
            anchors.centerIn: parent
            text: chip.busy ? "…" : chip.text
            color: chip.checked ? Theme.onAccent : Theme.text
            font.pixelSize: Theme.fontSmall
        }
        TapHandler {
            onTapped: chip.clicked()
        }
    }

    Row {
        visible: viewer.hasImage
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 8
        spacing: 6

        ToolChip {
            text: viewer.fit ? qsTr("Fit") : Math.round(viewer.scaleNow * 100) + "%"
            checked: viewer.fit
            onClicked: viewer.fit ? viewer.showActualSize() : viewer.fit = true
        }
        ToolChip {
            text: qsTr("Stretch")
            checked: viewer.frame ? viewer.frame.stretched : false
            onClicked: viewer.frame.stretched = !viewer.frame.stretched
        }
        ToolChip {
            text: qsTr("Stars")
            checked: viewer.showStars
            busy: viewer.frame ? viewer.frame.findingStars : false
            onClicked: viewer.showStars = !viewer.showStars
        }
        ToolChip {
            text: qsTr("Corners")
            checked: viewer.corners
            onClicked: viewer.corners = !viewer.corners
        }
        ToolChip {
            text: qsTr("Info")
            checked: viewer.showInfo
            onClicked: viewer.showInfo = !viewer.showInfo
        }
    }

    // Statistics and histogram of the frame.
    Rectangle {
        id: infoPanel
        visible: viewer.showInfo && viewer.hasImage
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 8
        width: 250
        height: info.implicitHeight + 20
        radius: 8
        color: Qt.rgba(0, 0, 0, 0.75)
        border.color: Theme.border

        readonly property var stats: viewer.frame ? viewer.frame.statistics : ({})

        ColumnLayout {
            id: info
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            Canvas {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                property var bins: viewer.frame ? viewer.frame.histogram : []
                property color barColor: Theme.accent
                onBinsChanged: requestPaint()
                onBarColorChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.fillStyle = barColor
                    const n = bins.length
                    for (let i = 0; i < n; ++i) {
                        const h = bins[i] * height
                        ctx.fillRect(i * width / n, height - h, Math.max(1, width / n - 1), h)
                    }
                }
            }

            GridLayout {
                columns: 2
                columnSpacing: 12
                rowSpacing: 2
                Layout.fillWidth: true

                Repeater {
                    model: {
                        const s = infoPanel.stats
                        const n = v => v === undefined ? "—" : Number(v).toFixed(Math.abs(v) >= 100 ? 0 : 3)
                        return [
                            qsTr("Size"), s.width ? s.width + " × " + s.height : "—",
                            qsTr("Median"), n(s.median),
                            qsTr("Mean"), n(s.mean),
                            qsTr("Std. dev."), n(s.stdDev),
                            qsTr("Min / max"), s.min === undefined ? "—" : n(s.min) + " / " + n(s.max),
                            qsTr("Stars"), s.stars === undefined || s.stars < 0 ? qsTr("not measured") : String(s.stars),
                            qsTr("HFR"), s.hfr === undefined || s.hfr < 0 ? "—" : Number(s.hfr).toFixed(2)
                        ]
                    }
                    delegate: Text {
                        required property var modelData
                        required property int index
                        text: modelData
                        color: index % 2 === 0 ? Theme.textMuted : Theme.text
                        font.pixelSize: Theme.fontSmall
                        Layout.fillWidth: index % 2 === 1
                        horizontalAlignment: index % 2 === 1 ? Text.AlignRight : Text.AlignLeft
                    }
                }
            }
        }
    }
}
