/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtCore
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// The experimental Ekos interface. "ekos" is the EkosBridge context property set by EkosQuick::Window.
ApplicationWindow {
    id: window

    width: 1280
    height: 820
    minimumWidth: 980
    minimumHeight: 640
    title: ekos.standalone ? qsTr("KStars — Ekos") : qsTr("Ekos")
    color: Theme.background

    // The colors of the theme for the stock controls too, e.g. the file dialogs drawn at night.
    palette.window: Theme.surface
    palette.windowText: Theme.text
    palette.base: Theme.surfaceRaised
    palette.alternateBase: Theme.surface
    palette.text: Theme.text
    palette.button: Theme.surfaceRaised
    palette.buttonText: Theme.text
    palette.highlight: Theme.accent
    palette.highlightedText: Theme.onAccent
    palette.placeholderText: Theme.textMuted
    palette.light: Theme.border
    palette.mid: Theme.border
    palette.dark: Theme.background
    palette.shadow: Theme.background

    // Night mode and brightness are kept for the next session.
    property bool nightMode: false
    property real brightness: 1.0
    Settings {
        category: "EkosQuick"
        property alias nightMode: window.nightMode
        property alias brightness: window.brightness
    }
    Component.onCompleted: {
        Theme.nightMode = nightMode
        Theme.brightness = brightness
    }
    Connections {
        target: Theme
        function onNightModeChanged() { window.nightMode = Theme.nightMode }
        function onBrightnessChanged() { window.brightness = Theme.brightness }
    }

    // Dims everything, popups included, without catching any click.
    Rectangle {
        parent: Overlay.overlay
        anchors.fill: parent
        z: 1000000
        color: "black"
        opacity: 1 - Math.max(0.15, Math.min(1, Theme.brightness))
        visible: opacity > 0
    }

    readonly property var pages: [
        { name: qsTr("Session"), symbol: "◎", source: "" },
        { name: qsTr("Mount"), symbol: "⌖", source: "mount" },
        { name: qsTr("Capture"), symbol: "◉", source: "capture" },
        { name: qsTr("Focus"), symbol: "◐", source: "focus" },
        { name: qsTr("Align"), symbol: "✦", source: "align" },
        { name: qsTr("Guide"), symbol: "⊕", source: "guide" },
        { name: qsTr("Scheduler"), symbol: "☷", source: "scheduler" },
        { name: qsTr("Equipment"), symbol: "⚙", source: "equipment" },
        { name: qsTr("Log"), symbol: "≡", source: "" }
    ]
    // The alert sources the user has not dismissed yet.
    readonly property var alertSources: Array.from(ekos.alerts).map(a => a.source)
    property int currentPage: 0

    Repeater {
        model: window.pages.length
        delegate: Item {
            required property int index
            Shortcut {
                sequence: "Ctrl+" + (index + 1)
                onActivated: window.currentPage = index
            }
        }
    }

    Connections {
        target: Nav
        function onOpenPage(page) { window.currentPage = page }
        function onPlanTarget(name) { window.currentPage = 6 }
    }

    Shortcut {
        sequence: "Ctrl+N"
        onActivated: Theme.nightMode = !Theme.nightMode
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Navigation rail
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 100
            color: Theme.surface

            Rectangle {
                width: 1
                height: parent.height
                anchors.right: parent.right
                color: Theme.border
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: Theme.padding
                anchors.bottomMargin: Theme.padding
                spacing: 6

                Text {
                    text: "EKOS"
                    color: Theme.accent
                    font.pixelSize: Theme.fontLarge
                    font.bold: true
                    font.letterSpacing: 3
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: Theme.spacing
                }

                // Scrolls when the window is too short for every page.
                ListView {
                    id: navList
                    model: window.pages
                    spacing: 4
                    clip: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: navList.width
                        height: navButton.implicitHeight

                        NavButton {
                            id: navButton
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.modelData.name
                            symbol: parent.modelData.symbol
                            active: window.currentPage === parent.index
                            alert: parent.modelData.source !== "" && window.alertSources.indexOf(parent.modelData.source) >= 0
                            onClicked: window.currentPage = parent.index
                        }
                    }
                }

                // Brightness of the whole interface.
                Slider {
                    id: brightnessSlider
                    from: 0.15
                    to: 1
                    value: Theme.brightness
                    onMoved: Theme.brightness = value
                    Layout.preferredWidth: 76
                    Layout.alignment: Qt.AlignHCenter

                    background: Rectangle {
                        x: brightnessSlider.leftPadding
                        y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                        width: brightnessSlider.availableWidth
                        height: 4
                        radius: 2
                        color: Theme.surfaceRaised

                        Rectangle {
                            width: brightnessSlider.visualPosition * parent.width
                            height: parent.height
                            radius: 2
                            color: Theme.accent
                        }
                    }
                    handle: Rectangle {
                        x: brightnessSlider.leftPadding + brightnessSlider.visualPosition * (brightnessSlider.availableWidth - width)
                        y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                        width: 16
                        height: 16
                        radius: 8
                        color: Theme.text
                    }
                }
                Text {
                    text: qsTr("Brightness %1%").arg(Math.round(Theme.brightness * 100))
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontSmall - 1
                    Layout.alignment: Qt.AlignHCenter
                }

                NavButton {
                    text: Theme.nightMode ? qsTr("Day") : qsTr("Night")
                    symbol: Theme.nightMode ? "☀" : "☾"
                    active: Theme.nightMode
                    onClicked: Theme.nightMode = !Theme.nightMode
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top bar: profile, INDI and Ekos status, start and connect.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                color: Theme.background

                Rectangle {
                    width: parent.width
                    height: 1
                    anchors.bottom: parent.bottom
                    color: Theme.border
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.padding + 4
                    anchors.rightMargin: Theme.padding
                    spacing: Theme.spacing

                    Text {
                        text: window.pages[window.currentPage].name
                        color: Theme.text
                        font.pixelSize: Theme.fontLarge + 4
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    ProfileBox {
                        Layout.preferredWidth: 220
                    }

                    StatusPill {
                        label: qsTr("INDI")
                        status: ekos.indiStatus
                    }
                    StatusPill {
                        label: qsTr("Devices")
                        status: ekos.ekosStatus
                    }

                    ConfirmButton {
                        text: ekos.indiStatus === EkosBridge.Idle ? qsTr("Start Ekos") : qsTr("Stop Ekos")
                        kind: ekos.indiStatus === EkosBridge.Idle ? "primary" : "normal"
                        ask: ekos.indiStatus !== EkosBridge.Idle
                        question: qsTr("Stop Ekos? INDI and every device are disconnected: capture, guiding and the scheduler stop.")
                        onConfirmed: ekos.indiStatus === EkosBridge.Idle ? ekos.start() : ekos.stop()
                    }
                    ConfirmButton {
                        text: ekos.running ? qsTr("Disconnect devices") : qsTr("Connect devices")
                        enabled: ekos.indiStatus === EkosBridge.Success
                        ask: ekos.running
                        question: qsTr("Disconnect every device? Capture, guiding and the scheduler stop.")
                        confirmText: qsTr("Disconnect")
                        onConfirmed: ekos.running ? ekos.disconnectDevices() : ekos.connectDevices()
                    }
                    ActionButton {
                        text: qsTr("Classic Ekos")
                        onClicked: ekos.showClassicEkos()
                    }
                    ActionButton {
                        // Alone, this window hides the sky map: give a way back to it.
                        visible: ekos.standalone
                        text: qsTr("Sky map")
                        onClicked: ekos.showSkyMap()
                    }
                }
            }

            AlertBanner {
                Layout.fillWidth: true
                onOpenPage: function(page) { window.currentPage = page }
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                // A tall page must not make the window taller: it gets the room there is.
                Layout.minimumHeight: 0
                Layout.preferredHeight: 0
                Layout.margins: Theme.padding
                clip: true
                currentIndex: window.currentPage

                SessionPage {}
                MountPage {}
                CapturePage {}
                FocusPage {}
                AlignPage {}
                GuidePage {}
                SchedulerPage {}
                EquipmentPage {}
                LogPage {}
            }

            StatusBar {
                Layout.fillWidth: true
                onOpenPage: function(page) { window.currentPage = page }
            }
        }
    }
}
