/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// The optical trains of the running profile: which mount, scope, camera, filter wheel, focuser and guider
// make up each one.
RowLayout {
    id: panel
    spacing: Theme.padding

    readonly property var editor: ekos.profileEditor
    readonly property var trains: Array.from(editor.opticalTrains)
    readonly property var options: editor.trainOptions
    property string selected: trains.length > 0 ? trains[0].name : ""
    readonly property var train: trains.find(t => t.name === selected) || null
    property string message
    property bool messageIsError: false

    readonly property var fields: [
        { key: "mount", label: qsTr("Mount") },
        { key: "scope", label: qsTr("Scope or lens") },
        { key: "camera", label: qsTr("Camera") },
        { key: "filterwheel", label: qsTr("Filter wheel") },
        { key: "focuser", label: qsTr("Focuser") },
        { key: "rotator", label: qsTr("Rotator") },
        { key: "guider", label: qsTr("Guide via") },
        { key: "dustcap", label: qsTr("Dust cap") },
        { key: "lightbox", label: qsTr("Light box") }
    ]

    function report(error, success) {
        messageIsError = error !== ""
        message = error !== "" ? error : success
    }

    // Keep a selection when trains are added, renamed or removed.
    onTrainsChanged: {
        if (!trains.find(t => t.name === selected))
            selected = trains.length > 0 ? trains[0].name : ""
    }

    Card {
        title: qsTr("Optical trains")
        available: ekos.indiStatus !== EkosBridge.Idle
        unavailableText: qsTr("Optical trains belong to the profile: start Ekos to edit them")
        Layout.preferredWidth: 260
        Layout.fillHeight: true

        ListView {
            id: trainList
            model: panel.trains
            clip: true
            spacing: 4
            Layout.fillWidth: true
            Layout.fillHeight: true

            delegate: AbstractButton {
                id: trainEntry
                required property var modelData
                width: trainList.width
                height: 54
                hoverEnabled: true
                onClicked: {
                    panel.selected = modelData.name
                    panel.message = ""
                }

                readonly property bool current: panel.selected === modelData.name

                background: Rectangle {
                    radius: Theme.radius - 4
                    color: trainEntry.current ? Theme.surfaceRaised
                                              : trainEntry.hovered ? Theme.background : "transparent"
                    border.color: trainEntry.current ? Theme.accent : "transparent"
                }
                contentItem: ColumnLayout {
                    spacing: 2
                    Text {
                        text: trainEntry.modelData.name
                        color: Theme.text
                        font.pixelSize: Theme.fontNormal
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                    }
                    Text {
                        text: [trainEntry.modelData.scope, trainEntry.modelData.camera]
                              .filter(v => v && v !== "--").join(" · ") || qsTr("Nothing assigned")
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontSmall
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                    }
                }
            }
        }

        FieldLabel { text: qsTr("New optical train") }
        RowLayout {
            spacing: 8
            Layout.fillWidth: true

            InputField {
                id: newTrainField
                placeholderText: qsTr("Name, e.g. Guide")
                Layout.fillWidth: true
                onAccepted: addButton.clicked()
            }
            ActionButton {
                id: addButton
                text: qsTr("Add")
                kind: "primary"
                enabled: newTrainField.text.trim() !== ""
                onClicked: {
                    const name = newTrainField.text.trim()
                    const error = panel.editor.addTrain(name)
                    panel.report(error, qsTr("Optical train %1 added.").arg(name))
                    if (error === "") {
                        panel.selected = name
                        newTrainField.text = ""
                    }
                }
            }
        }
    }

    Card {
        title: panel.train ? panel.train.name : qsTr("Optical train")
        available: ekos.indiStatus !== EkosBridge.Idle && panel.train !== null
        unavailableText: ekos.indiStatus === EkosBridge.Idle
                         ? qsTr("Start Ekos to edit the optical trains of the profile")
                         : qsTr("Add an optical train")
        Layout.fillWidth: true
        Layout.fillHeight: true

        ScrollView {
            id: trainForm
            clip: true
            contentWidth: availableWidth
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridLayout {
                width: trainForm.availableWidth
                columns: 2
                columnSpacing: Theme.padding
                rowSpacing: 6

                FieldLabel { text: qsTr("Name"); Layout.columnSpan: 2 }
                InputField {
                    id: nameField
                    text: panel.train ? panel.train.name : ""
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    onEditingFinished: {
                        if (!panel.train || text.trim() === panel.train.name)
                            return
                        const name = text.trim()
                        const error = panel.editor.renameTrain(panel.train.name, name)
                        panel.report(error, qsTr("Renamed to %1.").arg(name))
                        if (error === "")
                            panel.selected = name
                        else
                            text = panel.train.name
                    }
                }

                Repeater {
                    model: panel.fields
                    delegate: ColumnLayout {
                        id: field
                        required property var modelData
                        readonly property var choices: panel.options[modelData.key]
                                                       ? Array.from(panel.options[modelData.key]) : ["--"]
                        readonly property string value: panel.train && panel.train[modelData.key] !== undefined
                                                        ? String(panel.train[modelData.key]) : "--"
                        spacing: 2
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.topMargin: 4

                        FieldLabel { text: field.modelData.label }
                        ChoiceBox {
                            // A device that is not connected now is still shown, as the train stores it.
                            model: field.choices.indexOf(field.value) >= 0 ? field.choices
                                                                          : field.choices.concat([field.value])
                            currentIndex: Math.max(0, model.indexOf(field.value))
                            onActivated: function(index) {
                                const error = panel.editor.setTrainValue(panel.train.name, field.modelData.key,
                                                                         model[index])
                                panel.report(error, "")
                            }
                            Layout.fillWidth: true
                        }
                    }
                }

                ColumnLayout {
                    spacing: 2
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.topMargin: 4

                    FieldLabel { text: qsTr("Reducer or barlow") }
                    InputField {
                        text: panel.train ? Number(panel.train.reducer || 1).toFixed(2) : ""
                        validator: RegularExpressionValidator { regularExpression: /[0-9]*[.,]?[0-9]*/ }
                        Layout.fillWidth: true
                        onEditingFinished: {
                            if (!panel.train)
                                return
                            const value = Number(text.replace(",", "."))
                            if (value === Number(panel.train.reducer))
                                return
                            panel.report(panel.editor.setTrainValue(panel.train.name, "reducer", value), "")
                        }
                    }
                }
            }
        }

        Text {
            visible: panel.message !== ""
            text: panel.message
            color: panel.messageIsError ? Theme.danger : Theme.success
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            id: trainButtons
            spacing: Theme.spacing
            Layout.fillWidth: true

            ActionButton {
                text: qsTr("Remove")
                kind: "danger"
                enabled: panel.trains.length > 1
                onClicked: removeConfirm.visible = true
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: qsTr("More settings…")
                onClicked: panel.editor.editOpticalTrain(panel.train.name)
            }
        }

        RowLayout {
            id: removeConfirm
            visible: false
            spacing: Theme.spacing
            Layout.fillWidth: true

            Text {
                text: qsTr("Remove %1 and its settings?").arg(panel.train ? panel.train.name : "")
                color: Theme.danger
                font.pixelSize: Theme.fontNormal
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Cancel")
                onClicked: removeConfirm.visible = false
            }
            ActionButton {
                text: qsTr("Remove")
                kind: "danger"
                onClicked: {
                    removeConfirm.visible = false
                    const name = panel.train.name
                    panel.report(panel.editor.removeTrain(name), qsTr("Optical train %1 removed.").arg(name))
                }
            }
        }
    }
}
