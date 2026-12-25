import QtQuick

// Low-memory mode: practically the same picture with far less video memory.
// The normal renderer keeps the light paths of every pixel in full-screen textures. Here they are kept in small
// tables around the shadow (see src/lowmem_tables.glsl) that depend only on spin and view angle, not on screen size.
// Each frame looks them up. On High the picture is drawn straight to the screen, with no full-size texture at all.
Item {
    id: low
    required property var bh           // the BlackHole that owns the settings and the clock
    readonly property bool direct: bh.renderScale === 1
    readonly property size px: Qt.size(Math.max(2, Math.round(width * bh.pixelRatio * bh.renderScale)),
                                       Math.max(2, Math.round(height * bh.pixelRatio * bh.renderScale)))

    readonly property real a: bh.a
    readonly property real incl: bh.inclination * Math.PI / 180
    readonly property real centre: 2 * a * Math.sin(incl) / bh.camR  // a point well inside the shadow
    readonly property real flat_: Math.min(1, Math.max(0.2, Math.sqrt(Math.cos(incl)))) // column spacing, see src/lowmem_tables.glsl
    readonly property real energy: {                                 // photon energy at infinity / at the camera
        const z = bh.camR * Math.cos(incl), b = bh.camR*bh.camR - a*a, r2 = 0.5 * (b + Math.sqrt(b*b + 4*a*a*z*z))
        return Math.sqrt(1 - 2 * r2 * Math.sqrt(r2) / (r2*r2 + a*a*z*z))
    }
    // Page-Thorne constants, as in BlackHole.flux()
    readonly property vector4d ptX: { const k = Math.acos(a); return Qt.vector4d(2*Math.cos((k - Math.PI)/3), 2*Math.cos((k + Math.PI)/3), -2*Math.cos(k/3), Math.sqrt(bh.rIn)) }
    readonly property vector4d ptC: {
        const k = Math.acos(a), x1 = 2*Math.cos((k - Math.PI)/3), x2 = 2*Math.cos((k + Math.PI)/3), x3 = -2*Math.cos(k/3)
        return Qt.vector4d(3*(x1-a)*(x1-a)/(x1*(x1-x2)*(x1-x3)), 3*(x2-a)*(x2-a)/(x2*(x2-x1)*(x2-x3)), 3*(x3-a)*(x3-a)/(x3*(x3-x1)*(x3-x2)), 1/bh.fMax)
    }

    // The tables take about 2 million light rays, against hundreds of millions for full-screen textures. A fast card
    // does that within one frame; a slow one gets one table per frame, behind a black cover.
    readonly property size table: Qt.size(512, 896)
    readonly property bool fast: bh.msPerMray * 4 * table.width * table.height / 1e6 < 60
    property int step: 5               // 0 = clouds, 1-4 = table being filled, 5 = done
    property bool drawn: false
    readonly property var tableKey: [a, bh.inclination]
    onTableKeyChanged: redrawTables()
    function redrawTables() {
        edgeTex.scheduleUpdate()
        if (fast) { step = 5; for (const t of [tx0, tx1, tx2, tx3]) t.scheduleUpdate() }
        else { drawn = false; step = 0 }
        redrawFrame()
    }
    Connections { target: low.Window.window; function onFrameSwapped() { low.drawn = true } }
    Timer {
        interval: 8; repeat: true; running: low.step < 5
        onTriggered: if (low.drawn) {
            low.drawn = false
            if (++low.step < 5) [tx0, tx1, tx2, tx3][low.step - 1].scheduleUpdate(); else low.redrawFrame()
        }
    }

    // Nothing is 'live', as in BlackHole.qml. When drawing straight to the screen, a new glow makes Qt draw the
    // screen a second time, so while animating the glow (a wide, slow blur) is only refreshed 6 times a second,
    // and once more when the picture stops.
    readonly property var frameKey: [px.width, px.height, bh.tanHalf, bh.roll, bh.shiftX, bh.shiftY, bh.temperature, bh.exposure, oled]
    onFrameKeyChanged: redrawFrame()
    property double glowAt: 0
    Connections {
        target: low.bh
        function onTimeChanged() { if (!low.direct || Math.abs(Date.now() - low.glowAt) > 150) low.redrawFrame() }
        function onRunningChanged() { low.redrawFrame() }
        function onSpeedChanged() { low.redrawFrame() }
    }
    function redrawFrame() { glowAt = Date.now(); for (const t of [hdrTex, t1, t2, t3, t4]) t.scheduleUpdate() }
    readonly property real oled: bh.oledMode ? (bh.oledSoft ? 2.0 : 1.0) : 0.0
    readonly property int skySize: oled === 1.0 ? 4 : bh.preset.sky      // true black shows no clouds
    onSkySizeChanged: skyTex.scheduleUpdate()
    Component.onCompleted: { skyTex.scheduleUpdate(); redrawTables() }

    component Pass: ShaderEffect { visible: false; vertexShader: "../shaders/pass.vert.qsb"; blending: false; width: low.width; height: low.height }
    component Tex: ShaderEffectSource { visible: false; width: 1; height: 1; smooth: false; live: false; format: ShaderEffectSource.RGBA16F }

    component Rays: Pass {
        property real spin: low.a
        property real camR: low.bh.camR
        property real incl: low.incl
        property real centre: low.centre
        property real flat_: low.flat_
    }
    component Table: Rays {
        property int slot: 0           // 0,1,2 = nth crossing of the disk plane; 3 = sky
        property vector2d size: Qt.vector2d(low.table.width, low.table.height)
        property var edgeMap: edgeTex
        fragmentShader: "../shaders/lowmem_table.frag.qsb"
    }
    Rays { id: edgePass; fragmentShader: "../shaders/lowmem_edge.frag.qsb" }
    Tex { id: edgeTex; sourceItem: edgePass; textureSize: Qt.size(low.table.width, 1); format: ShaderEffectSource.RGBA32F }
    Table { id: tr0; slot: 0 }
    Table { id: tr1; slot: 1 }
    Table { id: tr2; slot: 2 }
    Table { id: tr3; slot: 3 }
    // while filling one by one: 1 pixel each, under the cover, because being on screen is what gets them drawn
    Tex { id: tx0; sourceItem: tr0; textureSize: low.table; format: ShaderEffectSource.RGBA32F; visible: low.step > 0 && low.step < 5 }
    Tex { id: tx1; sourceItem: tr1; textureSize: low.table; visible: low.step > 1 && low.step < 5 }
    Tex { id: tx2; sourceItem: tr2; textureSize: low.table; visible: low.step > 2 && low.step < 5 }
    Tex { id: tx3; sourceItem: tr3; textureSize: low.table; format: ShaderEffectSource.RGBA32F; visible: low.step > 3 && low.step < 5 }

    // background clouds: only take memory when they are shown
    Pass { id: skyPass; fragmentShader: "../shaders/sky.frag.qsb" }
    Tex { id: skyTex; sourceItem: skyPass; visible: low.step < 5; textureSize: Qt.size(low.skySize, low.skySize / 2)
          mipmap: true; smooth: true; wrapMode: ShaderEffectSource.RepeatHorizontally }

    component Scene: ShaderEffect {
        width: low.width; height: low.height
        blending: false
        vertexShader: "../shaders/pass.vert.qsb"
        property vector2d res: Qt.vector2d(low.px.width, low.px.height)
        property vector2d shift: Qt.vector2d(low.bh.shiftX, low.bh.shiftY)
        property real roll: low.bh.roll * Math.PI / 180
        property real tanHalf: low.bh.tanHalf
        property real centre: low.centre
        property real flat_: low.flat_
        property real energy: low.energy
        property vector4d ptX: low.ptX
        property vector4d ptC: low.ptC
        property real rIn: low.bh.rIn
        property real rOut: low.bh.rOut
        property real spin: low.a
        property real tempK: low.bh.temperature
        property real exposure: 3.0 * low.bh.exposure
        property real orbit: low.bh.orbit
        property vector4d layA: low.bh.gen(0)
        property vector4d layB: low.bh.gen(1)
        property real oled: low.oled
        property var edgeMap: edgeTex
        property var hit0: tx0
        property var hit1: tx1
        property var hit2: tx2
        property var rays: tx3
        property var skyMap: skyTex
    }

    // glow from the camera's own optics
    component Blur: Pass {
        property var src
        property vector2d dir
        property real spread: 1
        fragmentShader: "../shaders/blur.frag.qsb"
    }
    readonly property size q4: Qt.size(Math.ceil(px.width / 4), Math.ceil(px.height / 4))
    readonly property size q16: Qt.size(Math.ceil(px.width / 16), Math.ceil(px.height / 16))
    Scene { id: scene; visible: false; fragmentShader: "../shaders/lowmem_scene.frag.qsb" }
    Tex { id: hdrTex; sourceItem: scene; textureSize: low.direct ? low.q4 : low.px; smooth: true }
    Blur { id: b1; src: hdrTex; dir: Qt.vector2d(1 / low.q4.width, 0) }
    Tex { id: t1; sourceItem: b1; textureSize: low.q4; smooth: true }
    Blur { id: b2; src: t1; dir: Qt.vector2d(0, 1 / low.q4.height) }
    Tex { id: t2; sourceItem: b2; textureSize: low.q4; smooth: true }
    Blur { id: b3; src: t2; dir: Qt.vector2d(1 / low.q16.width, 0) }
    Tex { id: t3; sourceItem: b3; textureSize: low.q16; smooth: true }
    Blur { id: b4; src: t3; dir: Qt.vector2d(0, 1 / low.q16.height) }
    Tex { id: t4; sourceItem: b4; textureSize: low.q16; smooth: true }

    Rectangle { anchors.fill: parent; color: "black" }
    // High: everything in one go. Medium and Light: the scene is drawn small, then finished as in the normal renderer.
    Loader { anchors.fill: parent; visible: low.step === 5; sourceComponent: low.direct ? directPass : scaledPass }
    Component {
        id: directPass
        Scene {
            property var glowS: t2
            property var glowL: t4
            fragmentShader: "../shaders/lowmem_final.frag.qsb"
        }
    }
    Component {
        id: scaledPass
        ShaderEffect {
            blending: false
            vertexShader: "../shaders/pass.vert.qsb"
            property vector2d res: Qt.vector2d(low.px.width, low.px.height)
            property real bloom: 1.0
            property real oled: low.oled
            property real dbg: 0
            property var hdr: hdrTex
            property var glowS: t2
            property var glowL: t4
            fragmentShader: "../shaders/final.frag.qsb"
        }
    }
}
