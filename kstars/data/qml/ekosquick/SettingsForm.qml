/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// A form for module settings described as fields (key, label, group, kind, value, enabled, and items, min, max,
// decimals), as the bridges give them. Each group is a card; a change calls target.setSetting(key, value).
GridLayout {
    id: form

    property var fields: []
    // The bridge: setSetting(key, value) returns why it failed, or an empty string.
    property var target
    property bool editable: true
    property string message

    readonly property var groups: {
        const list = []
        for (const field of fields)
            if (list.indexOf(field.group) < 0)
                list.push(field.group)
        return list
    }

    function apply(key, value) {
        message = target.setSetting(key, value)
    }
    function format(field) {
        if (field.kind === "number")
            return Number(field.value).toFixed(Math.min(field.decimals === undefined ? 2 : field.decimals, 3))
        return String(field.value)
    }

    columns: width > 900 ? 2 : 1
    columnSpacing: Theme.padding
    rowSpacing: Theme.padding

    Repeater {
        model: form.groups
        delegate: Card {
            id: groupCard
            required property string modelData
            readonly property var groupFields: form.fields.filter(f => f.group === modelData)
            title: modelData
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop

            GridLayout {
                columns: 2
                columnSpacing: Theme.spacing
                rowSpacing: 6
                enabled: form.editable
                Layout.fillWidth: true

                Repeater {
                    model: groupCard.groupFields
                    delegate: ColumnLayout {
                        id: fieldItem
                        required property var modelData
                        spacing: 4
                        // A choice with nothing to choose (no filter wheel...) is left out.
                        visible: !(modelData.kind === "choice" && Array.from(modelData.items).length === 0)
                        Layout.columnSpan: modelData.kind === "bool" ? 2 : 1
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1

                        FieldLabel {
                            visible: fieldItem.modelData.kind !== "bool"
                            text: fieldItem.modelData.label
                        }
                        ChoiceBox {
                            visible: fieldItem.modelData.kind === "choice"
                            enabled: fieldItem.modelData.enabled
                            model: fieldItem.modelData.kind === "choice" ? fieldItem.modelData.items : []
                            currentIndex: fieldItem.modelData.kind === "choice"
                                          ? Array.from(fieldItem.modelData.items).indexOf(fieldItem.modelData.value) : -1
                            onActivated: function(index) { form.apply(fieldItem.modelData.key, model[index]) }
                            Layout.fillWidth: true
                        }
                        InputField {
                            id: numberField
                            visible: fieldItem.modelData.kind === "number" || fieldItem.modelData.kind === "integer"
                            enabled: fieldItem.modelData.enabled
                            text: visible ? form.format(fieldItem.modelData) : ""
                            validator: RegularExpressionValidator {
                                regularExpression: fieldItem.modelData.kind === "integer" ? /-?[0-9]*/ : /-?[0-9]*([.,][0-9]*)?/
                            }
                            onEditingFinished: {
                                const value = Number(text.replace(",", "."))
                                if (text !== "" && value !== Number(fieldItem.modelData.value))
                                    form.apply(fieldItem.modelData.key, value)
                                text = form.format(fieldItem.modelData)
                            }
                            Layout.fillWidth: true
                        }
                        CheckRow {
                            visible: fieldItem.modelData.kind === "bool"
                            enabled: fieldItem.modelData.enabled
                            text: fieldItem.modelData.label
                            checked: fieldItem.modelData.value === true
                            onToggled: form.apply(fieldItem.modelData.key, checked)
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
