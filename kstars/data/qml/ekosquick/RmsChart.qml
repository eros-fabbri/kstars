/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// The RA and Dec RMS error of the last few minutes of guiding, in arcseconds.
Canvas {
    id: chart

    property var guide
    property int maxSamples: 300
    property var samplesRA: []
    property var samplesDE: []
    // The scale grows with the error, but never shows less than 2".
    readonly property real scaleMax: Math.max(2, Math.ceil(Math.max(...samplesRA, ...samplesDE, 0)))

    Connections {
        target: chart.guide
        function onRmsChanged() {
            if (!chart.guide.guiding)
                return
            chart.samplesRA = chart.samplesRA.concat([chart.guide.rmsRA]).slice(-chart.maxSamples)
            chart.samplesDE = chart.samplesDE.concat([chart.guide.rmsDE]).slice(-chart.maxSamples)
            chart.requestPaint()
        }
    }

    Connections {
        target: Theme
        function onNightModeChanged() { chart.requestPaint() }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = Theme.surface
        ctx.fillRect(0, 0, width, height)

        // Grid lines every arcsecond, labeled on the left.
        ctx.strokeStyle = Theme.border
        ctx.fillStyle = Theme.textMuted
        ctx.font = Theme.fontSmall + "px sans-serif"
        ctx.lineWidth = 1
        for (let value = 0; value <= scaleMax; ++value) {
            const y = height - value / scaleMax * (height - 10) - 1
            ctx.beginPath()
            ctx.moveTo(32, y)
            ctx.lineTo(width, y)
            ctx.stroke()
            ctx.fillText(value + "\"", 4, y + 4)
        }

        drawSeries(ctx, samplesRA, Theme.accent)
        drawSeries(ctx, samplesDE, Theme.nightMode ? Theme.textMuted : Theme.success)
    }

    function drawSeries(ctx, samples, color) {
        if (samples.length < 2)
            return
        const step = (width - 32) / (maxSamples - 1)
        const offset = width - (samples.length - 1) * step
        ctx.strokeStyle = color
        ctx.lineWidth = 2
        ctx.beginPath()
        for (let i = 0; i < samples.length; ++i) {
            const x = offset + i * step
            const y = height - samples[i] / scaleMax * (height - 10) - 1
            if (i === 0)
                ctx.moveTo(x, y)
            else
                ctx.lineTo(x, y)
        }
        ctx.stroke()
    }

    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 6
        spacing: 14

        Text { text: "— " + qsTr("RA"); color: Theme.accent; font.pixelSize: Theme.fontSmall }
        Text { text: "— " + qsTr("Dec"); color: Theme.nightMode ? Theme.textMuted : Theme.success; font.pixelSize: Theme.fontSmall }
    }
}
