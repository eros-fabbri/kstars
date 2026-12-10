/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// The altitude of each target and of the Moon through the night, from 0° to 90°, with the current time.
Canvas {
    id: chart

    // The night shown, as in NightTimeline.
    property date nightStart
    property date nightEnd
    // Sampling of the curves: first sample time and minutes between samples.
    property date sampleStart
    property int sampleStep: 10
    // Maps with name and values (degrees).
    property var curves: []
    // values and illumination (0 to 1).
    property var moon: ({})
    property date now: new Date()

    readonly property bool valid: !isNaN(nightStart.getTime()) && !isNaN(nightEnd.getTime()) && nightEnd > nightStart
    readonly property real leftMargin: 30

    property color lineColor: Theme.accent
    property color moonColor: Theme.textMuted
    property color gridColor: Theme.border
    property color textColor: Theme.textMuted
    property color nowColor: Theme.warning

    onCurvesChanged: requestPaint()
    onMoonChanged: requestPaint()
    onNightStartChanged: requestPaint()
    onNightEndChanged: requestPaint()
    onNowChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function xAt(time) {
        return leftMargin + (width - leftMargin) * (time - nightStart) / (nightEnd - nightStart)
    }
    function yAt(altitude) {
        return height - 14 - (height - 22) * Math.max(0, Math.min(90, altitude)) / 90
    }
    // Labels already drawn in this paint, as rectangles, so the next ones do not overlap them.
    property var placed: []
    function freeY(x, y, w) {
        let ty = y
        for (let tries = 0; tries < 8; ++tries) {
            const hit = placed.some(r => x < r.x + r.w && x + w > r.x && ty - 12 < r.y && ty > r.y - 12)
            if (!hit)
                break
            ty += 13
        }
        placed.push({ x: x, y: ty, w: w })
        return ty
    }
    function drawCurve(ctx, values, color, dashed, label) {
        if (!values || values.length === 0)
            return
        ctx.save()
        ctx.beginPath()
        ctx.rect(leftMargin, 0, width - leftMargin, height)
        ctx.clip()
        ctx.strokeStyle = color
        ctx.lineWidth = 2
        if (dashed)
            ctx.setLineDash([5, 4])
        ctx.beginPath()
        let best = -1, bestAlt = -90
        for (let i = 0; i < values.length; ++i) {
            const t = new Date(sampleStart.getTime() + i * sampleStep * 60000)
            const x = xAt(t), y = yAt(values[i])
            if (i === 0)
                ctx.moveTo(x, y)
            else
                ctx.lineTo(x, y)
            if (values[i] > bestAlt && t >= nightStart && t <= nightEnd) {
                bestAlt = values[i]
                best = i
            }
        }
        ctx.stroke()
        ctx.restore()
        // The name at the highest point of the night.
        if (best >= 0 && bestAlt > 0) {
            const t = new Date(sampleStart.getTime() + best * sampleStep * 60000)
            ctx.fillStyle = color
            ctx.font = Theme.fontSmall + "px sans-serif"
            const w = ctx.measureText(label).width
            const x = Math.max(leftMargin + 2, Math.min(width - w - 2, xAt(t) - w / 2))
            ctx.fillText(label, x, freeY(x, Math.max(12, yAt(bestAlt) - 6), w))
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        placed = []
        if (!valid)
            return

        // Grid at 0°, 30°, 60° and 90°.
        ctx.font = (Theme.fontSmall - 1) + "px sans-serif"
        ctx.fillStyle = textColor
        ctx.strokeStyle = gridColor
        ctx.lineWidth = 1
        for (const a of [0, 30, 60, 90]) {
            const y = Math.round(yAt(a)) + 0.5
            ctx.beginPath()
            ctx.moveTo(leftMargin, y)
            ctx.lineTo(width, y)
            ctx.stroke()
            ctx.fillText(a + "°", 0, y + 4)
        }

        if (moon && moon.values)
            drawCurve(ctx, moon.values, moonColor, true,
                      qsTr("Moon %1%").arg(Math.round((moon.illumination || 0) * 100)))
        for (let i = 0; i < curves.length; ++i) {
            ctx.globalAlpha = i % 2 === 0 ? 1.0 : 0.7
            drawCurve(ctx, curves[i].values, lineColor, false, curves[i].name)
        }
        ctx.globalAlpha = 1.0

        if (now > nightStart && now < nightEnd) {
            ctx.strokeStyle = nowColor
            ctx.lineWidth = 2
            ctx.beginPath()
            ctx.moveTo(xAt(now), 0)
            ctx.lineTo(xAt(now), height - 14)
            ctx.stroke()
        }

        // Hours along the bottom.
        ctx.fillStyle = textColor
        const first = new Date(nightStart)
        first.setMinutes(0, 0, 0)
        for (let t = new Date(first.getTime() + 3600000); t < nightEnd; t = new Date(t.getTime() + 3600000)) {
            const x = xAt(t)
            if (x > leftMargin + 10 && x < width - 14)
                ctx.fillText(Qt.formatTime(t, "HH"), x - 7, height - 1)
        }
    }
}
