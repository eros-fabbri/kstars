/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// A button for an action that is hard to undo: it asks first, in the colors of the theme, and emits
// confirmed() only when the answer is yes. Cancel has the focus, so a stray Enter does nothing.
ActionButton {
    id: button

    // The question, e.g. "Abort the sequence? The frame being exposed is lost."
    property string question
    // The text of the button that confirms; the button's own text by default.
    property string confirmText: text
    // False to act at once, e.g. while nothing would be lost.
    property bool ask: true

    signal confirmed()

    onClicked: ask ? dialog.open() : button.confirmed()

    Popup {
        id: dialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(440, parent ? parent.width - 40 : 440)
        modal: true
        focus: true
        padding: Theme.padding + 4
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: cancelButton.forceActiveFocus()

        background: Rectangle {
            radius: Theme.radius
            color: Theme.surfaceRaised
            border.color: Theme.border
        }
        Overlay.modal: Rectangle {
            color: Qt.rgba(0, 0, 0, 0.6)
        }

        contentItem: ColumnLayout {
            spacing: Theme.padding

            Text {
                text: button.question
                color: Theme.text
                font.pixelSize: Theme.fontNormal + 1
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            RowLayout {
                spacing: Theme.spacing
                Layout.fillWidth: true

                Item { Layout.fillWidth: true }
                ActionButton {
                    id: cancelButton
                    text: qsTr("Cancel")
                    onClicked: dialog.close()
                    Keys.onReturnPressed: dialog.close()
                }
                ActionButton {
                    text: button.confirmText
                    kind: button.kind === "normal" ? "primary" : button.kind
                    onClicked: {
                        dialog.close()
                        button.confirmed()
                    }
                }
            }
        }
    }
}
