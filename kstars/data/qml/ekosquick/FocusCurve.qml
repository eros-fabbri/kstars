/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// The points of an autofocus run: HFR against focuser position, with the best point marked.
Canvas {
    id: chart

    // Maps with position and hfr, in the order they were measured.
    property var points: []

    onPointsChanged: requestPaint()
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

        if (points.length === 0)
            return

        const sorted = points.slice().sort((a, b) => a.position - b.position)
        let minPos = sorted[0].position, maxPos = sorted[sorted.length - 1].position
        if (minPos === maxPos) {
            minPos -= 1
            maxPos += 1
        }
        const maxHfr = Math.max(...sorted.map(p => p.hfr)) * 1.15

        const left = 44, bottom = 22, top = 10
        const plotW = width - left - 12, plotH = height - bottom - top
        const xOf = pos => left + (pos - minPos) / (maxPos - minPos) * plotW
        const yOf = hfr => top + plotH - hfr / maxHfr * plotH

        // HFR grid on the left, positions at the bottom.
        ctx.strokeStyle = Theme.border
        ctx.fillStyle = Theme.textMuted
        ctx.font = Theme.fontSmall + "px sans-serif"
        ctx.lineWidth = 1
        for (let i = 0; i <= 4; ++i) {
            const hfr = maxHfr * i / 4
            const y = yOf(hfr)
            ctx.beginPath()
            ctx.moveTo(left, y)
            ctx.lineTo(width, y)
            ctx.stroke()
            ctx.fillText(hfr.toFixed(1), 4, y + 4)
        }
        ctx.fillText(minPos, left, height - 4)
        const maxLabel = String(maxPos)
        ctx.fillText(maxLabel, width - 12 - ctx.measureText(maxLabel).width, height - 4)

        // The curve through the points, then the points, the best one larger.
        ctx.strokeStyle = Theme.textMuted
        ctx.lineWidth = 1.5
        ctx.beginPath()
        sorted.forEach((p, i) => i === 0 ? ctx.moveTo(xOf(p.position), yOf(p.hfr))
                                         : ctx.lineTo(xOf(p.position), yOf(p.hfr)))
        ctx.stroke()

        let best = sorted[0]
        for (const p of sorted)
            if (p.hfr < best.hfr)
                best = p

        ctx.fillStyle = Theme.accent
        for (const p of sorted) {
            ctx.beginPath()
            ctx.arc(xOf(p.position), yOf(p.hfr), p === best ? 6 : 4, 0, 2 * Math.PI)
            ctx.fill()
        }
    }

    Text {
        anchors.centerIn: parent
        visible: chart.points.length === 0
        text: qsTr("Run an autofocus to see its curve")
        color: Theme.textMuted
        font.pixelSize: Theme.fontNormal
    }
}
