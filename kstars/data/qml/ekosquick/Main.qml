/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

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

    readonly property var pages: [
        { name: qsTr("Session"), symbol: "◎" },
        { name: qsTr("Mount"), symbol: "⌖" },
        { name: qsTr("Capture"), symbol: "◉" },
        { name: qsTr("Focus"), symbol: "◐" },
        { name: qsTr("Align"), symbol: "✦" },
        { name: qsTr("Guide"), symbol: "⊕" },
        { name: qsTr("Scheduler"), symbol: "☷" },
        { name: qsTr("Equipment"), symbol: "⚙" },
        { name: qsTr("Log"), symbol: "≡" }
    ]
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
                            onClicked: window.currentPage = parent.index
                        }
                    }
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

                    ActionButton {
                        text: ekos.indiStatus === EkosBridge.Idle ? qsTr("Start") : qsTr("Stop")
                        kind: ekos.indiStatus === EkosBridge.Idle ? "primary" : "normal"
                        onClicked: ekos.indiStatus === EkosBridge.Idle ? ekos.start() : ekos.stop()
                    }
                    ActionButton {
                        text: ekos.running ? qsTr("Disconnect") : qsTr("Connect")
                        enabled: ekos.indiStatus === EkosBridge.Success
                        onClicked: ekos.running ? ekos.disconnectDevices() : ekos.connectDevices()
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
        }
    }
}
