import QtQuick

// A small line icon drawn on a 20 × 20 grid, so it takes the theme color and stays sharp at any size.
// Names: session, mount, capture, focus, align, guide, scheduler, equipment, log, day, night.
Canvas {
    id: icon

    property string name
    property color color: Theme.textMuted
    property real lineWidth: 1.5

    implicitWidth: 20
    implicitHeight: 20
    antialiasing: true

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const k = Math.min(width, height) / 20
        ctx.save()
        ctx.translate((width - 20 * k) / 2, (height - 20 * k) / 2)
        ctx.scale(k, k)
        ctx.strokeStyle = icon.color
        ctx.fillStyle = icon.color
        ctx.lineWidth = icon.lineWidth / k
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        function line(x1, y1, x2, y2) { ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); ctx.stroke() }
        function circle(x, y, r) { ctx.beginPath(); ctx.arc(x, y, r, 0, 2 * Math.PI); ctx.stroke() }
        function dot(x, y, r) { ctx.beginPath(); ctx.arc(x, y, r, 0, 2 * Math.PI); ctx.fill() }
        function rect(x, y, w, h) { ctx.beginPath(); ctx.rect(x, y, w, h); ctx.stroke() }

        switch (icon.name) {
        case "session":     // the night ahead: horizon, a star and the arc of the sky
            line(3, 15, 17, 15)
            ctx.beginPath(); ctx.arc(10, 15, 6, Math.PI, 2 * Math.PI); ctx.stroke()
            dot(14.5, 5, 1.2)
            break
        case "mount":       // a tripod and its head
            circle(10, 6, 2.5)
            line(10, 8.5, 10, 11)
            line(10, 11, 5, 17); line(10, 11, 15, 17); line(10, 11, 10, 17)
            break
        case "capture":     // a frame with its exposure
            rect(3, 5, 14, 10)
            circle(10, 10, 3)
            line(13.5, 3, 16, 3)
            break
        case "focus":       // a star between the brackets of a focus box
            line(3, 7, 3, 3); line(3, 3, 7, 3)
            line(13, 3, 17, 3); line(17, 3, 17, 7)
            line(17, 13, 17, 17); line(17, 17, 13, 17)
            line(7, 17, 3, 17); line(3, 17, 3, 13)
            dot(10, 10, 2)
            break
        case "align":       // three stars matched by a triangle
            ctx.beginPath(); ctx.moveTo(4, 15); ctx.lineTo(10, 4); ctx.lineTo(16, 13); ctx.closePath(); ctx.stroke()
            dot(4, 15, 1.6); dot(10, 4, 1.6); dot(16, 13, 1.6)
            break
        case "guide":       // a reticle
            circle(10, 10, 5)
            line(10, 2, 10, 6); line(10, 14, 10, 18); line(2, 10, 6, 10); line(14, 10, 18, 10)
            break
        case "scheduler":   // a list of jobs with their times
            line(7, 5, 17, 5); line(7, 10, 17, 10); line(7, 15, 14, 15)
            dot(3.5, 5, 1.1); dot(3.5, 10, 1.1); dot(3.5, 15, 1.1)
            break
        case "equipment":   // three sliders
            line(5, 3, 5, 17); line(10, 3, 10, 17); line(15, 3, 15, 17)
            ctx.fillStyle = Theme.surface
            for (const [x, y] of [[5, 7], [10, 13], [15, 9]]) {
                ctx.beginPath(); ctx.rect(x - 2, y - 1.5, 4, 3); ctx.fill(); ctx.stroke()
            }
            break
        case "log":         // lines of text
            line(4, 5, 16, 5); line(4, 9, 16, 9); line(4, 13, 16, 13); line(4, 17, 11, 17)
            break
        case "day":
            circle(10, 10, 3.5)
            for (let i = 0; i < 8; ++i) {
                const a = i * Math.PI / 4
                line(10 + 6 * Math.cos(a), 10 + 6 * Math.sin(a), 10 + 8 * Math.cos(a), 10 + 8 * Math.sin(a))
            }
            break
        case "night":
            {
                // A crescent: the part of one disc that a second, shifted disc does not cover.
                const x1 = 10, y1 = 10, r1 = 7, x2 = 14, y2 = 6.5, r2 = 6
                const d = Math.hypot(x2 - x1, y2 - y1)
                const a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
                const h = Math.sqrt(r1 * r1 - a * a)
                const mx = x1 + a * (x2 - x1) / d, my = y1 + a * (y2 - y1) / d
                const p = [[mx + h * (y2 - y1) / d, my - h * (x2 - x1) / d],
                           [mx - h * (y2 - y1) / d, my + h * (x2 - x1) / d]]
                const ang = (cx, cy, q) => Math.atan2(q[1] - cy, q[0] - cx)
                ctx.beginPath()
                ctx.arc(x1, y1, r1, ang(x1, y1, p[1]), ang(x1, y1, p[0]))
                ctx.arc(x2, y2, r2, ang(x2, y2, p[0]), ang(x2, y2, p[1]), true)
                ctx.closePath()
                ctx.stroke()
            }
            break
        }
        ctx.restore()
    }
}
