/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import org.kde.kstars.ekosquick

// Equipment: the profiles (INDI drivers, local or remote server, guiding) and the optical trains.
RowLayout {
    id: page
    spacing: Theme.padding

    readonly property var editor: ekos.profileEditor

    // The profile being edited, as a map (see ProfileBridge::profile()), and whether it is new.
    property var draft: normalized(editor.profile(ekos.currentProfile))
    property bool isNew: false
    property bool modified: false
    property string message
    property bool messageIsError: false

    readonly property bool locked: !isNew && draft.name === ekos.currentProfile
                                   && ekos.indiStatus !== EkosBridge.Idle

    // A plain JavaScript copy of a profile map from C++, whose lists are sequence wrappers.
    function normalized(profile) {
        const copy = Object.assign({}, profile)
        copy.drivers = Array.from(profile.drivers || [])
        return copy
    }
    function edit(name) {
        draft = normalized(editor.profile(name))
        isNew = false
        modified = false
        message = ""
    }
    function startNew() {
        draft = normalized(editor.profile(""))
        isNew = true
        modified = false
        message = ""
    }
    function set(key, value) {
        const copy = Object.assign({}, draft)
        copy[key] = value
        draft = copy
        modified = true
    }
    function addDriver(label) {
        if (draft.drivers.indexOf(label) >= 0)
            return
        set("drivers", draft.drivers.concat([label]).sort((a, b) => a.localeCompare(b)))
    }
    function removeDriver(label) {
        set("drivers", draft.drivers.filter(d => d !== label))
    }
    function save() {
        const error = editor.saveProfile(draft, isNew)
        messageIsError = error !== ""
        if (error === "") {
            // Reload what Ekos stored.
            const name = draft.name.trim()
            edit(name)
            message = qsTr("Profile %1 saved.").arg(name)
        } else {
            message = error
        }
    }
    function remove() {
        const name = draft.name
        const error = editor.deleteProfile(name)
        messageIsError = error !== ""
        if (error === "") {
            edit(ekos.currentProfile)
            message = qsTr("Profile %1 deleted.").arg(name)
        } else {
            message = error
        }
    }

    // Profiles
    Card {
        title: qsTr("Profiles")
        Layout.preferredWidth: 240
        Layout.fillHeight: true

        ListView {
            id: profileList
            model: ekos.profiles
            clip: true
            spacing: 4
            Layout.fillWidth: true
            Layout.fillHeight: true

            delegate: AbstractButton {
                id: profileEntry
                required property string modelData
                width: profileList.width
                height: 44
                hoverEnabled: true
                onClicked: page.edit(modelData)

                readonly property bool selected: !page.isNew && page.draft.name === modelData

                background: Rectangle {
                    radius: Theme.radius - 4
                    color: profileEntry.selected ? Theme.surfaceRaised
                                                 : profileEntry.hovered ? Theme.background : "transparent"
                    border.color: profileEntry.selected ? Theme.accent : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 8
                    Text {
                        text: profileEntry.modelData
                        color: Theme.text
                        font.pixelSize: Theme.fontNormal
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                    }
                    Text {
                        visible: profileEntry.modelData === ekos.currentProfile
                        text: qsTr("current")
                        color: Theme.accent
                        font.pixelSize: Theme.fontSmall
                        Layout.rightMargin: 8
                    }
                }
            }
        }

        ActionButton {
            text: qsTr("New profile")
            kind: "primary"
            onClicked: page.startNew()
            Layout.fillWidth: true
        }
    }

    // Profile editor
    Card {
        title: page.isNew ? qsTr("New profile") : page.draft.name
        status: page.locked ? qsTr("In use: stop INDI to edit") : page.modified ? qsTr("Not saved") : ""
        statusColor: page.locked ? Theme.warning : Theme.textMuted
        Layout.fillWidth: true
        Layout.fillHeight: true

        ScrollView {
            id: form
            clip: true
            contentWidth: availableWidth
            enabled: !page.locked
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                width: form.availableWidth
                spacing: Theme.spacing

                FieldLabel { text: qsTr("Name") }
                InputField {
                    text: page.draft.name
                    readOnly: !page.isNew
                    placeholderText: qsTr("For example: OAT with A7 III")
                    onTextEdited: page.set("name", text)
                    Layout.fillWidth: true
                }

                FieldLabel { text: qsTr("INDI server"); Layout.topMargin: 6 }
                RowLayout {
                    spacing: Theme.spacing
                    Layout.fillWidth: true

                    ChoiceBox {
                        model: [qsTr("On this computer"), qsTr("Remote")]
                        currentIndex: page.draft.mode === "remote" ? 1 : 0
                        onActivated: function(index) { page.set("mode", index === 1 ? "remote" : "local") }
                        Layout.preferredWidth: 200
                    }
                    InputField {
                        visible: page.draft.mode === "remote"
                        text: page.draft.remote_host
                        placeholderText: qsTr("Host")
                        onTextEdited: page.set("remote_host", text)
                        Layout.fillWidth: true
                    }
                    InputField {
                        visible: page.draft.mode === "remote"
                        text: page.draft.remote_port
                        placeholderText: qsTr("Port")
                        validator: IntValidator { bottom: 1; top: 65535 }
                        onTextEdited: page.set("remote_port", text)
                        Layout.preferredWidth: 90
                    }
                    Item { visible: page.draft.mode !== "remote"; Layout.fillWidth: true }
                }
                CheckRow {
                    visible: page.draft.mode === "remote"
                    text: qsTr("Use INDI Web Manager")
                    hint: qsTr("Starts and stops the drivers on the remote computer.")
                    checked: page.draft.use_web_manager
                    onToggled: page.set("use_web_manager", checked)
                    Layout.fillWidth: true
                }
                CheckRow {
                    text: qsTr("Connect devices when Ekos starts")
                    checked: page.draft.auto_connect
                    onToggled: page.set("auto_connect", checked)
                    Layout.fillWidth: true
                }
                CheckRow {
                    text: qsTr("Ask for serial ports")
                    hint: qsTr("Shows the port selector the first time the devices connect.")
                    checked: page.draft.port_selector
                    onToggled: page.set("port_selector", checked)
                    Layout.fillWidth: true
                }

                FieldLabel { text: qsTr("Guiding"); Layout.topMargin: 6 }
                RowLayout {
                    spacing: Theme.spacing
                    Layout.fillWidth: true

                    ChoiceBox {
                        model: [qsTr("Internal guider"), qsTr("PHD2"), qsTr("LinGuider")]
                        currentIndex: page.draft.guiding
                        onActivated: function(index) { page.set("guiding", index) }
                        Layout.preferredWidth: 200
                    }
                    InputField {
                        visible: page.draft.guiding !== ProfileBridge.InternalGuider
                        text: page.draft.remote_guiding_host
                        placeholderText: qsTr("Host")
                        onTextEdited: page.set("remote_guiding_host", text)
                        Layout.fillWidth: true
                    }
                    InputField {
                        visible: page.draft.guiding !== ProfileBridge.InternalGuider
                        text: page.draft.remote_guiding_port
                        placeholderText: qsTr("Port")
                        validator: IntValidator { bottom: 1; top: 65535 }
                        onTextEdited: page.set("remote_guiding_port", text)
                        Layout.preferredWidth: 90
                    }
                    Item { visible: page.draft.guiding === ProfileBridge.InternalGuider; Layout.fillWidth: true }
                }

                FieldLabel {
                    text: qsTr("Drivers (%1)").arg(page.draft.drivers.length)
                    Layout.topMargin: 6
                }
                Flow {
                    spacing: 8
                    Layout.fillWidth: true

                    Repeater {
                        model: page.draft.drivers
                        delegate: Rectangle {
                            id: chip
                            required property string modelData
                            height: 32
                            width: chipRow.implicitWidth + 20
                            radius: 16
                            color: Theme.surfaceRaised
                            border.color: Theme.border

                            Row {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    text: chip.modelData
                                    color: Theme.text
                                    font.pixelSize: Theme.fontNormal
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "✕"
                                    color: removeArea.containsMouse ? Theme.danger : Theme.textMuted
                                    font.pixelSize: Theme.fontSmall
                                    anchors.verticalCenter: parent.verticalCenter
                                    MouseArea {
                                        id: removeArea
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        hoverEnabled: true
                                        onClicked: page.removeDriver(chip.modelData)
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        visible: page.draft.drivers.length === 0
                        text: qsTr("No drivers yet: add them below.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontNormal
                    }
                }

                // Driver catalog: a family, a filter, and the matching drivers.
                RowLayout {
                    spacing: Theme.spacing
                    Layout.fillWidth: true

                    ChoiceBox {
                        id: familyBox
                        model: Array.from(editor.driverCatalog).map(f => f.family)
                        Layout.preferredWidth: 200
                    }
                    InputField {
                        id: driverFilter
                        placeholderText: qsTr("Search drivers, e.g. OpenAstroTech, GPhoto, Sony")
                        Layout.fillWidth: true
                    }
                }
                Rectangle {
                    color: Theme.background
                    radius: Theme.radius - 4
                    border.color: Theme.border
                    Layout.fillWidth: true
                    Layout.preferredHeight: 200

                    ListView {
                        id: catalogList
                        anchors.fill: parent
                        anchors.margins: 4
                        clip: true
                        ScrollBar.vertical: ScrollBar {}

                        // With a filter, search every family; otherwise list the chosen family.
                        model: {
                            const filter = driverFilter.text.trim().toLowerCase()
                            const catalog = editor.driverCatalog
                            if (filter === "") {
                                const family = catalog[familyBox.currentIndex]
                                return family ? Array.from(family.drivers) : []
                            }
                            let found = []
                            for (const family of catalog)
                                found = found.concat(Array.from(family.drivers).filter(d => d.toLowerCase().indexOf(filter) >= 0))
                            return found
                        }

                        delegate: AbstractButton {
                            id: driverEntry
                            required property string modelData
                            readonly property bool added: page.draft.drivers.indexOf(modelData) >= 0
                            width: catalogList.width
                            height: 34
                            hoverEnabled: true
                            enabled: !added
                            onClicked: page.addDriver(modelData)

                            background: Rectangle {
                                radius: 4
                                color: driverEntry.hovered ? Theme.surfaceRaised : "transparent"
                            }
                            contentItem: RowLayout {
                                Text {
                                    text: driverEntry.modelData
                                    color: driverEntry.added ? Theme.textMuted : Theme.text
                                    font.pixelSize: Theme.fontNormal
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 8
                                }
                                Text {
                                    text: driverEntry.added ? qsTr("added") : "+"
                                    color: driverEntry.added ? Theme.textMuted : Theme.accent
                                    font.pixelSize: driverEntry.added ? Theme.fontSmall : Theme.fontLarge
                                    Layout.rightMargin: 8
                                }
                            }
                        }
                    }
                }

                FieldLabel { text: qsTr("Remote drivers"); Layout.topMargin: 6 }
                InputField {
                    text: page.draft.remote
                    placeholderText: qsTr("driver@host:port, separated by commas (optional)")
                    onTextEdited: page.set("remote", text)
                    Layout.fillWidth: true
                }
            }
        }

        Text {
            visible: page.message !== ""
            text: page.message
            color: page.messageIsError ? Theme.danger : Theme.success
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: Theme.spacing
            Layout.fillWidth: true

            ActionButton {
                text: qsTr("Delete")
                kind: "danger"
                visible: !page.isNew
                enabled: !page.locked && page.draft.name !== "Simulators"
                onClicked: deleteConfirm.visible = true
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: qsTr("Revert")
                enabled: page.modified
                onClicked: page.isNew ? page.startNew() : page.edit(page.draft.name)
            }
            ActionButton {
                text: qsTr("Save")
                kind: "primary"
                enabled: page.modified && !page.locked
                onClicked: page.save()
            }
        }

        // Asks once before deleting, in place of the button row.
        RowLayout {
            id: deleteConfirm
            visible: false
            spacing: Theme.spacing
            Layout.fillWidth: true

            Text {
                text: qsTr("Delete %1? This cannot be undone.").arg(page.draft.name)
                color: Theme.danger
                font.pixelSize: Theme.fontNormal
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Cancel")
                onClicked: deleteConfirm.visible = false
            }
            ActionButton {
                text: qsTr("Delete")
                kind: "danger"
                onClicked: {
                    deleteConfirm.visible = false
                    page.remove()
                }
            }
        }
    }

    // Optical trains of the running profile
    Card {
        title: qsTr("Optical trains")
        available: ekos.indiStatus !== EkosBridge.Idle
        unavailableText: qsTr("Optical trains belong to the profile: start Ekos to see them")
        Layout.preferredWidth: 330
        Layout.fillHeight: true

        ListView {
            id: trainList
            model: editor.opticalTrains
            clip: true
            spacing: Theme.spacing
            Layout.fillWidth: true
            Layout.fillHeight: true
            ScrollBar.vertical: ScrollBar {}

            delegate: Rectangle {
                id: train
                required property var modelData
                width: trainList.width
                height: trainColumn.implicitHeight + 24
                radius: Theme.radius - 4
                color: Theme.surfaceRaised
                border.color: Theme.border

                readonly property var rows: [
                    [qsTr("Mount"), modelData.mount],
                    [qsTr("Scope"), modelData.scope],
                    [qsTr("Reducer"), modelData.reducer !== undefined && Number(modelData.reducer) !== 1
                                      ? "×" + Number(modelData.reducer).toFixed(2) : ""],
                    [qsTr("Camera"), modelData.camera],
                    [qsTr("Filter wheel"), modelData.filterwheel],
                    [qsTr("Focuser"), modelData.focuser],
                    [qsTr("Rotator"), modelData.rotator],
                    [qsTr("Guide via"), modelData.guider]
                ].filter(r => r[1] !== undefined && r[1] !== "" && r[1] !== "--")

                ColumnLayout {
                    id: trainColumn
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: train.modelData.name
                            color: Theme.text
                            font.pixelSize: Theme.fontNormal
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        ActionButton {
                            text: qsTr("Edit")
                            implicitHeight: 30
                            leftPadding: 12
                            rightPadding: 12
                            onClicked: editor.editOpticalTrain(train.modelData.name)
                        }
                    }
                    Repeater {
                        model: train.rows
                        delegate: RowLayout {
                            required property var modelData
                            spacing: 8
                            Layout.fillWidth: true
                            Text {
                                text: modelData[0]
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontSmall
                                Layout.preferredWidth: 80
                            }
                            Text {
                                text: modelData[1]
                                color: Theme.text
                                font.pixelSize: Theme.fontSmall
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: trainList.count === 0
            text: qsTr("No optical trains yet.")
            color: Theme.textMuted
            font.pixelSize: Theme.fontNormal
            Layout.fillWidth: true
        }
    }

    // Follow the current profile when nothing is being edited.
    Connections {
        target: ekos
        function onProfilesChanged() {
            if (!page.modified && !page.isNew)
                page.edit(ekos.currentProfile)
        }
    }
}
