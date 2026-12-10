/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// The live video of the capture camera, as its INDI driver streams it (the live view of a DSLR or a
// mirrorless, the video of a planetary camera): to frame a target or focus on a bright star by eye.
RowLayout {
    id: liveView

    readonly property var live: ekos.live
    property bool fit: true
    property real zoom: 1
    property bool crosshair: true

    readonly property bool hasImage: live.revision > 0 && live.imageWidth > 0
    readonly property real fitZoom: hasImage ? Math.min(flick.width / live.imageWidth, flick.height / live.imageHeight) : 1
    readonly property real scaleNow: fit ? fitZoom : zoom

    spacing: Theme.padding

    Card {
        title: qsTr("Live view")
        status: liveView.live.active ? qsTr("Streaming") : ""
        statusColor: Theme.success
        available: ekos.running
        unavailableText: qsTr("Connect the devices to see the live video of the camera")
        Layout.preferredWidth: 320
        Layout.alignment: Qt.AlignTop

        ValueLabel {
            caption: qsTr("Camera")
            value: liveView.live.camera
            Layout.fillWidth: true
        }
        Text {
            visible: !liveView.live.available && liveView.live.camera !== ""
            text: qsTr("The INDI driver of this camera has no live video.")
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8
            Layout.fillWidth: true

            ActionButton {
                text: liveView.live.active ? qsTr("Stop live") : qsTr("Start live")
                kind: liveView.live.active ? "normal" : "primary"
                enabled: liveView.live.available || liveView.live.active
                Layout.fillWidth: true
                onClicked: liveView.live.active ? liveView.live.stop() : liveView.live.start()
            }
        }

        GridLayout {
            columns: 2
            columnSpacing: Theme.spacing
            rowSpacing: 4
            Layout.fillWidth: true

            ValueLabel {
                caption: qsTr("Frames per second")
                value: liveView.live.active && liveView.live.fps > 0 ? liveView.live.fps.toFixed(1) : ""
                Layout.fillWidth: true
            }
            ValueLabel {
                caption: qsTr("Frame size")
                value: liveView.hasImage ? liveView.live.imageWidth + " × " + liveView.live.imageHeight : ""
                Layout.fillWidth: true
            }
        }

        FieldLabel { text: qsTr("Exposure of each frame (s)") }
        RowLayout {
            spacing: 8
            Layout.fillWidth: true

            InputField {
                id: exposureField
                text: liveView.live.exposure > 0 ? String(liveView.live.exposure) : ""
                placeholderText: qsTr("As the driver sets it")
                validator: DoubleValidator { bottom: 0.0001; top: 60 }
                Layout.fillWidth: true
                onAccepted: liveView.live.setExposure(Number(text))
            }
            ActionButton {
                text: qsTr("Set")
                enabled: liveView.live.available && exposureField.acceptableInput
                onClicked: liveView.live.setExposure(Number(exposureField.text))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: qsTr("Crosshair")
                color: Theme.text
                font.pixelSize: Theme.fontNormal
                Layout.fillWidth: true
            }
            ToggleSwitch {
                checked: liveView.crosshair
                onToggled: liveView.crosshair = checked
            }
        }

        Text {
            text: liveView.live.error !== "" ? liveView.live.error
                  : qsTr("A DSLR or a mirrorless streams its live view: few frames per second, enough to frame and to focus on a bright star. Scroll or pinch to zoom, double-click to fit.")
            color: liveView.live.error !== "" ? Theme.danger : Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    Rectangle {
        color: "black"
        border.color: Theme.border
        radius: Theme.radius
        clip: true
        Layout.fillWidth: true
        Layout.fillHeight: true

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 1
            contentWidth: Math.max(width, canvas.width)
            contentHeight: Math.max(height, canvas.height)
            boundsBehavior: Flickable.StopAtBounds
            interactive: !liveView.fit

            Item {
                id: canvas
                width: liveView.hasImage ? liveView.live.imageWidth * liveView.scaleNow : 0
                height: liveView.hasImage ? liveView.live.imageHeight * liveView.scaleNow : 0
                x: Math.max(0, (flick.width - width) / 2)
                y: Math.max(0, (flick.height - height) / 2)

                Image {
                    anchors.fill: parent
                    source: !liveView.hasImage ? ""
                            : liveView.live.url !== undefined ? liveView.live.url
                            : "image://ekos/live/" + liveView.live.revision + (Theme.nightMode ? "/night" : "")
                    cache: false
                    // In Ekos Remote each frame arrives a moment later: keep the previous one meanwhile.
                    retainWhileLoading: true
                    smooth: liveView.scaleNow < 1
                    fillMode: Image.Stretch
                }

                // A crosshair in the middle of the frame, to center a star.
                Item {
                    visible: liveView.crosshair && liveView.hasImage
                    anchors.fill: parent
                    Rectangle { width: 1; height: parent.height; x: parent.width / 2; color: Theme.accent; opacity: 0.6 }
                    Rectangle { width: parent.width; height: 1; y: parent.height / 2; color: Theme.accent; opacity: 0.6 }
                    Rectangle {
                        width: Math.min(parent.width, parent.height) / 6
                        height: width
                        radius: width / 2
                        anchors.centerIn: parent
                        color: "transparent"
                        border.color: Theme.accent
                        opacity: 0.6
                    }
                }
            }
        }

        WheelHandler {
            target: null
            onWheel: function(event) {
                liveView.zoomBy(event.angleDelta.y > 0 ? 1.25 : 0.8)
            }
        }
        PinchHandler {
            target: null
            property real startZoom: 1
            onActiveChanged: if (active) startZoom = liveView.scaleNow
            onActiveScaleChanged: if (active) liveView.setZoom(startZoom * activeScale)
        }
        TapHandler {
            onDoubleTapped: liveView.fit = !liveView.fit
        }

        Text {
            visible: !liveView.hasImage
            anchors.centerIn: parent
            text: liveView.live.active ? qsTr("Waiting for the first frame…") : qsTr("Live view is off")
            color: Theme.textMuted
            font.pixelSize: Theme.fontNormal
        }
        Text {
            visible: liveView.hasImage
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 8
            text: liveView.fit ? qsTr("Fit") : Math.round(liveView.scaleNow * 100) + "%"
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
        }
    }

    function setZoom(value) {
        // Keep the middle of the view where it is.
        const cx = canvas.width > 0 ? (flick.contentX + flick.width / 2 - canvas.x) / canvas.width : 0.5
        const cy = canvas.height > 0 ? (flick.contentY + flick.height / 2 - canvas.y) / canvas.height : 0.5
        zoom = Math.max(fitZoom, Math.min(4, value))
        fit = zoom <= fitZoom + 0.001
        Qt.callLater(function() {
            flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, cx * canvas.width - flick.width / 2))
            flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, cy * canvas.height - flick.height / 2))
        })
    }
    function zoomBy(factor) {
        setZoom(scaleNow * factor)
    }
}
