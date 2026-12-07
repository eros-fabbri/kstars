/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// A line through a list of values, oldest on the left, with the axis starting at zero.
Canvas {
    id: chart

    property var values: []
    property string unit
    property int decimals: 1
    property color lineColor: Theme.accent

    readonly property real scaleMax: {
        const top = Math.max(...values, 0)
        return top > 0 ? top * 1.15 : 1
    }

    onValuesChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    Connections {
        target: Theme
        function onNightModeChanged() { chart.requestPaint() }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = Theme.surface
        ctx.fillRect(0, 0, width, height)

        const left = 44
        ctx.strokeStyle = Theme.border
        ctx.fillStyle = Theme.textMuted
        ctx.font = Theme.fontSmall + "px sans-serif"
        ctx.lineWidth = 1
        for (let i = 0; i <= 4; ++i) {
            const value = scaleMax * i / 4
            const y = height - value / scaleMax * (height - 10) - 1
            ctx.beginPath()
            ctx.moveTo(left, y)
            ctx.lineTo(width, y)
            ctx.stroke()
            ctx.fillText(value.toFixed(decimals) + unit, 2, y + 4)
        }

        if (values.length < 2)
            return
        const step = (width - left) / (values.length - 1)
        ctx.strokeStyle = lineColor
        ctx.lineWidth = 2
        ctx.beginPath()
        for (let i = 0; i < values.length; ++i) {
            const x = left + i * step
            const y = height - values[i] / scaleMax * (height - 10) - 1
            if (i === 0)
                ctx.moveTo(x, y)
            else
                ctx.lineTo(x, y)
        }
        ctx.stroke()
    }
}
