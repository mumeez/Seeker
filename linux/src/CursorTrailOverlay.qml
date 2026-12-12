import QtQuick

Item {
    id: root

    property var targetEditor: null
    property color cursorColor: "#FFB000"
    property color glowColor: cursorColor
    property color invertedTextColor: "#0D0A06"
    property bool enabledTrail: true
    property real decay: 0.18
    property bool activeFocusFlag: true
    property real contentOffsetX: 0
    property real contentOffsetY: 0
    property real editorOffsetX: 0
    property real editorOffsetY: 0

    enabled: false
    clip: true

    property bool hasCursor: false
    property real curX: 0
    property real curY: 0
    property real curW: 10
    property real curH: 20

    property bool animating: false
    property bool moving: false
    property real flareIntensity: 0.0
    property real flareX: 0
    property real flareY: 0
    property real lastContentX: 0
    property real lastContentY: 0

    // 4 corners: 0=TL, 1=TR, 2=BR, 3=BL
    property var targetX: [0, 10, 10, 0]
    property var targetY: [0, 0, 20, 20]
    property var trailX: [0, 10, 10, 0]
    property var trailY: [0, 0, 20, 20]
    property var cornerDecay: [0.18, 0.18, 0.18, 0.18]
    property var sparks: []

    FontMetrics {
        id: cursorMetrics
        font: root.targetEditor ? root.targetEditor.font : Qt.font({ family: "monospace", pixelSize: 16 })
    }

    function resolvedBlockWidth(rawWidth) {
        const metricW = cursorMetrics.advanceWidth("M")
        if (metricW > 4 && metricW < 64) {
            return Math.max(rawWidth, Math.round(metricW))
        }
        const px = (root.targetEditor && root.targetEditor.font && root.targetEditor.font.pixelSize > 0)
                   ? root.targetEditor.font.pixelSize
                   : 16
        return Math.max(rawWidth, Math.max(8, Math.round(px * 0.6)))
    }

    function setRectCorners(arrX, arrY, x, y, w, h) {
        arrX[0] = x
        arrY[0] = y
        arrX[1] = x + w
        arrY[1] = y
        arrX[2] = x + w
        arrY[2] = y + h
        arrX[3] = x
        arrY[3] = y + h
    }

    function snapTrailToTarget() {
        for (let i = 0; i < 4; ++i) {
            root.trailX[i] = root.targetX[i]
            root.trailY[i] = root.targetY[i]
        }
        root.flareIntensity = 0.0
        root.sparks = []
        root.animating = false
        root.moving = false
        trailCanvas.requestPaint()
    }

    function syncCursor(immediate) {
        if (!root.targetEditor) {
            root.hasCursor = false
            root.animating = false
            root.moving = false
            trailCanvas.requestPaint()
            return
        }

        const rect = root.targetEditor.cursorRectangle
        if (!rect || rect.height <= 0) {
            root.hasCursor = false
            return
        }

        const nx = root.editorOffsetX + rect.x - root.contentOffsetX
        const ny = root.editorOffsetY + rect.y - root.contentOffsetY
        const nw = root.resolvedBlockWidth(rect.width)
        const nh = Math.max(12, rect.height)

        const oldCx = root.curX + root.curW * 0.5
        const oldCy = root.curY + root.curH * 0.5
        const newCx = nx + nw * 0.5
        const newCy = ny + nh * 0.5
        const dx = newCx - oldCx
        const dy = newCy - oldCy
        const dist = Math.hypot(dx, dy)

        const wasValid = root.hasCursor
        root.hasCursor = true
        root.curX = nx
        root.curY = ny
        root.curW = nw
        root.curH = nh

        root.setRectCorners(root.targetX, root.targetY, nx, ny, nw, nh)

        if (immediate || !wasValid || !root.enabledTrail || dist < 0.75) {
            if (immediate || !wasValid || !root.enabledTrail) {
                root.snapTrailToTarget()
            }
            return
        }

        // Kitty cursor_trail corner decay weighting:
        // leading corners along the travel direction snap quickly while
        // trailing corners catch up with exponential decay.
        const baseDecay = Math.max(0.04, Math.min(0.65, root.decay))
        const fastDecay = Math.max(0.024, baseDecay * 0.34)
        const slowDecay = Math.max(0.06, baseDecay * 1.15)
        const dirX = dx / dist
        const dirY = dy / dist

        const dots = []
        let minDot = 1e9
        let maxDot = -1e9
        for (let i = 0; i < 4; ++i) {
            const relX = root.targetX[i] - newCx
            const relY = root.targetY[i] - newCy
            const d = relX * dirX + relY * dirY
            dots.push(d)
            if (d < minDot) minDot = d
            if (d > maxDot) maxDot = d
        }

        const span = Math.max(0.001, maxDot - minDot)
        for (let j = 0; j < 4; ++j) {
            const leadFactor = (dots[j] - minDot) / span // 0 = trailing corner, 1 = leading corner
            root.cornerDecay[j] = slowDecay - (slowDecay - fastDecay) * leadFactor
        }

        // Subtle phosphor bloom flare & micro sparks on long jumps (across lines / Home-End / mouse click)
        if (dist > 44) {
            root.flareIntensity = Math.min(1.0, Math.max(root.flareIntensity, (dist - 30.0) / 210.0))
            root.flareX = newCx
            root.flareY = newCy

            const sparkCount = dist > 140 ? 5 : 3
            let nextSparks = root.sparks.slice()
            for (let s = 0; s < sparkCount; ++s) {
                const spread = ((s - (sparkCount - 1) * 0.5) * 0.55)
                const baseAngle = Math.atan2(-dy, -dx) + spread
                const speed = 28.0 + (s % 3) * 22.0
                nextSparks.push({
                    x: newCx - dirX * (nw * 0.35),
                    y: newCy - dirY * (nh * 0.2),
                    vx: Math.cos(baseAngle) * speed,
                    vy: Math.sin(baseAngle) * speed,
                    life: 1.0,
                    size: 1.6 + (s % 2) * 0.9
                })
            }
            if (nextSparks.length > 14) {
                nextSparks = nextSparks.slice(nextSparks.length - 14)
            }
            root.sparks = nextSparks
        }

        root.moving = true
        root.animating = true
        settleIdleTimer.restart()
        trailCanvas.requestPaint()
    }

    function applyScrollShift(dx, dy) {
        if (!root.hasCursor) {
            return
        }
        root.curX -= dx
        root.curY -= dy
        root.flareX -= dx
        root.flareY -= dy
        for (let i = 0; i < 4; ++i) {
            root.targetX[i] -= dx
            root.targetY[i] -= dy
            root.trailX[i] -= dx
            root.trailY[i] -= dy
        }
        for (let s = 0; s < root.sparks.length; ++s) {
            root.sparks[s].x -= dx
            root.sparks[s].y -= dy
        }
        if (root.animating) {
            trailCanvas.requestPaint()
        }
    }

    function colorRgba(col, alpha) {
        const r = Math.round(col.r * 255)
        const g = Math.round(col.g * 255)
        const b = Math.round(col.b * 255)
        return "rgba(" + r + "," + g + "," + b + "," + alpha.toFixed(3) + ")"
    }

    function hotCoreRgba(col, alpha) {
        const r = Math.round((col.r * 0.45 + 0.55) * 255)
        const g = Math.round((col.g * 0.45 + 0.55) * 255)
        const b = Math.round((col.b * 0.45 + 0.55) * 255)
        return "rgba(" + r + "," + g + "," + b + "," + alpha.toFixed(3) + ")"
    }

    function convexHull(points) {
        if (points.length <= 3) {
            return points
        }
        const pts = points.slice().sort(function(a, b) {
            if (a.x !== b.x) return a.x - b.x
            return a.y - b.y
        })
        function cross(o, a, b) {
            return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        const lower = []
        for (let i = 0; i < pts.length; ++i) {
            while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], pts[i]) <= 0) {
                lower.pop()
            }
            lower.push(pts[i])
        }
        const upper = []
        for (let j = pts.length - 1; j >= 0; --j) {
            while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], pts[j]) <= 0) {
                upper.pop()
            }
            upper.push(pts[j])
        }
        upper.pop()
        lower.pop()
        return lower.concat(upper)
    }

    onTargetEditorChanged: {
        lastContentX = contentOffsetX
        lastContentY = contentOffsetY
        syncCursor(true)
    }

    onEnabledTrailChanged: {
        if (!enabledTrail) {
            snapTrailToTarget()
        } else {
            syncCursor(true)
        }
    }

    onContentOffsetXChanged: {
        const dx = contentOffsetX - lastContentX
        lastContentX = contentOffsetX
        if (Math.abs(dx) > 0.001) {
            applyScrollShift(dx, 0)
        }
    }

    onContentOffsetYChanged: {
        const dy = contentOffsetY - lastContentY
        lastContentY = contentOffsetY
        if (Math.abs(dy) > 0.001) {
            applyScrollShift(0, dy)
        }
    }

    onEditorOffsetXChanged: syncCursor(true)
    onEditorOffsetYChanged: syncCursor(true)

    Component.onCompleted: {
        lastContentX = contentOffsetX
        lastContentY = contentOffsetY
        syncCursor(true)
    }

    Connections {
        target: root.targetEditor
        ignoreUnknownSignals: true

        function onCursorRectangleChanged() {
            root.syncCursor(false)
        }

        function onCursorPositionChanged() {
            root.syncCursor(false)
        }
    }

    Timer {
        id: settleIdleTimer
        interval: 260
        repeat: false
        onTriggered: {
            if (!root.animating) {
                root.moving = false
            }
        }
    }

    // 60/120fps exponential decay physics — automatically stops when settled (0% idle CPU)
    FrameAnimation {
        id: trailAnimation
        running: root.animating && root.enabledTrail && root.visible && root.hasCursor

        onTriggered: {
            const dt = Math.min(Math.max(frameTime, 0.001), 0.05)
            let maxErr = 0.0

            for (let i = 0; i < 4; ++i) {
                const rate = 1.0 - Math.exp(-dt / Math.max(0.02, root.cornerDecay[i]))
                const dx = root.targetX[i] - root.trailX[i]
                const dy = root.targetY[i] - root.trailY[i]
                root.trailX[i] += dx * rate
                root.trailY[i] += dy * rate

                const rem = Math.hypot(root.targetX[i] - root.trailX[i], root.targetY[i] - root.trailY[i])
                if (rem > maxErr) {
                    maxErr = rem
                }
            }

            if (root.flareIntensity > 0.005) {
                root.flareIntensity *= Math.exp(-dt / 0.13)
            } else {
                root.flareIntensity = 0.0
            }

            if (root.sparks.length > 0) {
                const alive = []
                for (let s = 0; s < root.sparks.length; ++s) {
                    const sp = root.sparks[s]
                    sp.x += sp.vx * dt
                    sp.y += sp.vy * dt
                    sp.vx *= Math.exp(-dt * 7.5)
                    sp.vy *= Math.exp(-dt * 7.5)
                    sp.life -= dt / 0.18
                    if (sp.life > 0.04) {
                        alive.push(sp)
                    }
                }
                root.sparks = alive
            }

            if (maxErr < 0.4 && root.flareIntensity < 0.015 && root.sparks.length === 0) {
                root.snapTrailToTarget()
                return
            }

            trailCanvas.requestPaint()
        }
    }

    Canvas {
        id: trailCanvas
        anchors.fill: parent
        enabled: false
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            if (!root.hasCursor || !root.enabledTrail) {
                return
            }

            const trailCx = (root.trailX[0] + root.trailX[1] + root.trailX[2] + root.trailX[3]) * 0.25
            const trailCy = (root.trailY[0] + root.trailY[1] + root.trailY[2] + root.trailY[3]) * 0.25
            const curCx = root.curX + root.curW * 0.5
            const curCy = root.curY + root.curH * 0.5

            let maxCornerDist = 0.0
            for (let i = 0; i < 4; ++i) {
                const cd = Math.hypot(root.targetX[i] - root.trailX[i], root.targetY[i] - root.trailY[i])
                if (cd > maxCornerDist) {
                    maxCornerDist = cd
                }
            }

            if (maxCornerDist > 1.2) {
                const pts = [
                    { x: root.trailX[0], y: root.trailY[0] },
                    { x: root.trailX[1], y: root.trailY[1] },
                    { x: root.trailX[2], y: root.trailY[2] },
                    { x: root.trailX[3], y: root.trailY[3] },
                    { x: root.targetX[0], y: root.targetY[0] },
                    { x: root.targetX[1], y: root.targetY[1] },
                    { x: root.targetX[2], y: root.targetY[2] },
                    { x: root.targetX[3], y: root.targetY[3] }
                ]
                const hull = root.convexHull(pts)

                if (hull.length >= 3) {
                    const grad = ctx.createLinearGradient(trailCx, trailCy, curCx, curCy)
                    grad.addColorStop(0.0, root.colorRgba(root.cursorColor, 0.04))
                    grad.addColorStop(0.45, root.colorRgba(root.cursorColor, 0.42))
                    grad.addColorStop(1.0, root.colorRgba(root.cursorColor, 0.84))

                    // Pass 1: wide outer phosphor bloom halo. Drawn as a fill plus
                    // a soft thick stroke; a canvas shadowBlur here blurred the
                    // whole editor rectangle on every keystroke and caused typing lag.
                    ctx.save()
                    ctx.beginPath()
                    ctx.moveTo(hull[0].x, hull[0].y)
                    for (let h1 = 1; h1 < hull.length; ++h1) {
                        ctx.lineTo(hull[h1].x, hull[h1].y)
                    }
                    ctx.closePath()
                    ctx.fillStyle = root.colorRgba(root.glowColor, 0.14)
                    ctx.fill()
                    ctx.lineWidth = 6.0
                    ctx.strokeStyle = root.colorRgba(root.glowColor, 0.10)
                    ctx.stroke()
                    ctx.restore()

                    // Pass 2: Main laser beam gradient polygon
                    ctx.save()
                    ctx.beginPath()
                    ctx.moveTo(hull[0].x, hull[0].y)
                    for (let h2 = 1; h2 < hull.length; ++h2) {
                        ctx.lineTo(hull[h2].x, hull[h2].y)
                    }
                    ctx.closePath()
                    ctx.fillStyle = grad
                    ctx.fill()
                    ctx.lineWidth = 1.0
                    ctx.strokeStyle = root.colorRgba(root.glowColor, 0.45)
                    ctx.stroke()
                    ctx.restore()

                    // Pass 3: Hot phosphor core filament along travel spine
                    const beamLen = Math.hypot(curCx - trailCx, curCy - trailCy)
                    if (beamLen > 3.0) {
                        const coreGrad = ctx.createLinearGradient(trailCx, trailCy, curCx, curCy)
                        coreGrad.addColorStop(0.0, root.hotCoreRgba(root.cursorColor, 0.0))
                        coreGrad.addColorStop(0.55, root.hotCoreRgba(root.cursorColor, 0.42))
                        coreGrad.addColorStop(1.0, root.hotCoreRgba(root.cursorColor, 0.92))

                        ctx.save()
                        ctx.beginPath()
                        ctx.moveTo(trailCx, trailCy)
                        ctx.lineTo(curCx, curCy)
                        ctx.lineCap = "round"
                        ctx.lineWidth = Math.max(2.0, Math.min(root.curW * 0.42, 5.5))
                        ctx.strokeStyle = coreGrad
                        ctx.stroke()
                        ctx.restore()
                    }
                }
            }

            // Subtle landing phosphor flare on long jumps
            if (root.flareIntensity > 0.02) {
                const radius = Math.max(root.curW, root.curH) * (1.15 + root.flareIntensity * 0.85)
                const flareGrad = ctx.createRadialGradient(
                    root.flareX, root.flareY, 1.0,
                    root.flareX, root.flareY, radius
                )
                flareGrad.addColorStop(0.0, root.hotCoreRgba(root.cursorColor, 0.55 * root.flareIntensity))
                flareGrad.addColorStop(0.45, root.colorRgba(root.glowColor, 0.24 * root.flareIntensity))
                flareGrad.addColorStop(1.0, root.colorRgba(root.glowColor, 0.0))

                ctx.save()
                ctx.fillStyle = flareGrad
                ctx.beginPath()
                ctx.arc(root.flareX, root.flareY, radius, 0, Math.PI * 2)
                ctx.fill()
                ctx.restore()
            }

            // Micro phosphor sparks
            for (let s = 0; s < root.sparks.length; ++s) {
                const sp = root.sparks[s]
                ctx.save()
                ctx.fillStyle = root.hotCoreRgba(root.cursorColor, Math.min(1.0, sp.life * 0.85))
                ctx.beginPath()
                ctx.arc(sp.x, sp.y, sp.size * sp.life, 0, Math.PI * 2)
                ctx.fill()
                ctx.restore()
            }
        }
    }

    // Crisp GPU-composited glowing block cursor at the current cursorRectangle
    Item {
        id: blockCursor
        readonly property string charUnderCursor: {
            if (!root.targetEditor) {
                return ""
            }
            const txt = root.targetEditor.text
            const pos = root.targetEditor.cursorPosition
            if (!txt || pos < 0 || pos >= txt.length) {
                return ""
            }
            const ch = txt.charAt(pos)
            if (ch === "\n" || ch === "\r" || ch === "\t" || ch === " ") {
                return ""
            }
            return ch
        }
        visible: root.hasCursor
                 && root.curY + root.curH >= -4
                 && root.curY <= root.height + 4
                 && root.curX + root.curW >= -4
                 && root.curX <= root.width + 4
        x: Math.round(root.curX)
        y: Math.round(root.curY)
        width: Math.max(8, Math.round(root.curW))
        height: Math.max(12, Math.round(root.curH))

        // Outer phosphor glow bloom
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 3
            visible: root.activeFocusFlag
            color: root.glowColor
            opacity: root.moving ? 0.34 : (cursorCore.opacity * 0.24)
        }

        // Solid glowing block cursor (or hollow terminal outline when unfocused)
        Rectangle {
            id: cursorCore
            anchors.fill: parent
            radius: 1
            color: root.activeFocusFlag ? root.cursorColor : "transparent"
            border.width: root.activeFocusFlag ? 0 : 1.5
            border.color: root.cursorColor
            opacity: root.activeFocusFlag ? 0.92 : 0.42

            // Subtle white-hot phosphor top sheen when active
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 2
                visible: root.activeFocusFlag
                color: "#FFFFFF"
                opacity: root.moving ? 0.42 : 0.24
            }

            // Inverted glyph under the block cursor for crisp terminal readability
            Text {
                anchors.centerIn: parent
                visible: root.activeFocusFlag && blockCursor.charUnderCursor.length > 0
                text: blockCursor.charUnderCursor
                font: root.targetEditor ? root.targetEditor.font : cursorMetrics.font
                color: root.invertedTextColor
            }

            SequentialAnimation on opacity {
                running: root.activeFocusFlag && !root.moving && root.hasCursor && root.visible
                loops: Animation.Infinite

                PauseAnimation { duration: 420 }
                NumberAnimation {
                    to: 0.44
                    duration: 560
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 0.92
                    duration: 560
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
