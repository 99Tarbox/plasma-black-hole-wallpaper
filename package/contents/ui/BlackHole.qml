import QtQuick

// Rotating (Kerr) black hole with a thin accretion disk.
// Light paths are traced once per size/setting change; each frame only animates gas and stars.
Item {
    id: bh
    property real spin: 0.9            // a/M
    property real inclination: 82      // degrees from the spin axis
    property real roll: -11            // degrees
    property real temperature: 4800    // K, hottest ring of the disk
    property real speed: 1.5           // units of M per second
    property real fps: 30
    property real exposure: 1.0
    property bool oledMode: false
    property real shiftX: 0
    property real shiftY: 0
    property real renderScale: 1.0
    property bool running: true
    property real time: 400            // units of M
    property int dbg: 0

    readonly property real camR: 60
    readonly property real fov: 52
    readonly property real a: Math.min(Math.max(spin, 0.01), 0.998)
    readonly property real rIn: isco(a)
    readonly property real rOut: 24
    readonly property real tanHalf: Math.tan(fov * Math.PI / 360) * Math.max(1, (width / Math.max(height, 1)) / 1.9)
    readonly property size px: Qt.size(Math.max(2, Math.round(width * Screen.devicePixelRatio * renderScale)),
                                       Math.max(2, Math.round(height * Screen.devicePixelRatio * renderScale)))

    function isco(a) {
        const z1 = 1 + Math.cbrt(1 - a*a) * (Math.cbrt(1 + a) + Math.cbrt(1 - a))
        const z2 = Math.sqrt(3*a*a + z1*z1)
        return 3 + z2 - Math.sqrt((3 - z1) * (3 + z1 + 2*z2))
    }
    // Page-Thorne (1974) flux, same formula as the shader; used to find the peak
    function flux(r, a) {
        const x = Math.sqrt(r), x0 = Math.sqrt(isco(a)), k = Math.acos(a), L = Math.log
        const x1 = 2*Math.cos((k - Math.PI)/3), x2 = 2*Math.cos((k + Math.PI)/3), x3 = -2*Math.cos(k/3)
        const b = x - x0 - 1.5*a*L(x/x0)
            - 3*(x1-a)*(x1-a)/(x1*(x1-x2)*(x1-x3))*L((x-x1)/(x0-x1))
            - 3*(x2-a)*(x2-a)/(x2*(x2-x1)*(x2-x3))*L((x-x2)/(x0-x2))
            - 3*(x3-a)*(x3-a)/(x3*(x3-x1)*(x3-x2))*L((x-x3)/(x0-x3))
        return Math.max(1.5*b/(x*x*(x*x*x - 3*x + 2*a)), 0)/r
    }
    readonly property real fMax: { let m = 0; for (let r = rIn; r < 20; r *= 1.004) m = Math.max(m, flux(r, a)); return m }

    // turbulence: two overlapping generations, each living Tc, cross-faded
    readonly property real tc: 110
    function gen(k) {
        const u = time / tc + 0.5*k, f = u - Math.floor(u), s = Math.sin(Math.PI * f)
        return Qt.vector4d(f*tc + 45, (Math.floor(u) % 500) * 2 + k, s*s, 0)
    }
    // the camera circles the hole at the orbital rate for its distance
    readonly property real orbit: (time / (camR * Math.sqrt(camR) + a)) % (2 * Math.PI)

    Timer {
        interval: Math.max(1, Math.round(1000 / bh.fps)); repeat: true
        running: bh.running && bh.visible
        property double last: 0
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now()
            if (last > 0) bh.time += Math.min(Math.max(now - last, 0), 200) / 1000 * bh.speed
            last = now
        }
    }

    // Nothing is 'live': static textures refresh when a setting or the size changes, the rest once per tick.
    // (Live chained textures would ask for extra frames and run at the full refresh rate.)
    readonly property var staticKey: [px.width, px.height, a, inclination, roll, tanHalf, shiftX, shiftY]
    onStaticKeyChanged: redrawAll()
    onTimeChanged: redrawFrame()
    onTemperatureChanged: redrawFrame()
    onExposureChanged: redrawFrame()
    onOledModeChanged: redrawFrame()
    onDbgChanged: redrawFrame()
    Component.onCompleted: { skyTex.scheduleUpdate(); redrawAll() }
    function redrawAll() { for (const t of [tx0, tx1, tx2, tx3]) t.scheduleUpdate(); redrawFrame() }
    function redrawFrame() { for (const t of [hdrTex, t1, t2, t3, t4]) t.scheduleUpdate() }

    component Pass: ShaderEffect { visible: false; vertexShader: "../shaders/pass.vert.qsb"; blending: false; width: bh.width; height: bh.height }
    component Tex: ShaderEffectSource { visible: false; width: 1; height: 1; smooth: false; live: false }

    component Trace: Pass {
        property int slot: 0
        property real spin: bh.a
        property real camR: bh.camR
        property real incl: bh.inclination * Math.PI / 180
        property real roll: bh.roll * Math.PI / 180
        property real tanHalf: bh.tanHalf
        property real rIn: bh.rIn
        property real rOut: bh.rOut
        property real fMax: bh.fMax
        property vector2d res: Qt.vector2d(bh.px.width, bh.px.height)
        property vector2d shift: Qt.vector2d(bh.shiftX, bh.shiftY)
        fragmentShader: "../shaders/trace.frag.qsb"
    }
    Trace { id: tr0; slot: 0 }
    Trace { id: tr1; slot: 1 }
    Trace { id: tr2; slot: 2 }
    Trace { id: tr3; slot: 3 }
    Tex { id: tx0; sourceItem: tr0; textureSize: bh.px; format: ShaderEffectSource.RGBA32F }
    Tex { id: tx1; sourceItem: tr1; textureSize: bh.px; format: ShaderEffectSource.RGBA16F }
    Tex { id: tx2; sourceItem: tr2; textureSize: bh.px; format: ShaderEffectSource.RGBA16F }
    Tex { id: tx3; sourceItem: tr3; textureSize: bh.px; format: ShaderEffectSource.RGBA32F }

    Pass { id: skyPass; fragmentShader: "../shaders/sky.frag.qsb" }
    Tex { id: skyTex; sourceItem: skyPass; textureSize: Qt.size(4096, 2048); format: ShaderEffectSource.RGBA16F
          mipmap: true; smooth: true; wrapMode: ShaderEffectSource.RepeatHorizontally }

    Pass {
        id: scene
        property vector2d res: Qt.vector2d(bh.px.width, bh.px.height)
        property real tanHalf: bh.tanHalf
        property real rIn: bh.rIn
        property real rOut: bh.rOut
        property real spin: bh.a
        property real tempK: bh.temperature
        property real exposure: 3.0 * bh.exposure
        property real orbit: bh.orbit
        property vector4d layA: bh.gen(0)
        property vector4d layB: bh.gen(1)
        property real skyGain: 1.0
        property real oled: bh.oledMode ? 1.0 : 0.0
        property real dbg: bh.dbg
        property var hit0: tx0
        property var hit1: tx1
        property var hit2: tx2
        property var rays: tx3
        property var skyMap: skyTex
        fragmentShader: "../shaders/scene.frag.qsb"
    }
    Tex { id: hdrTex; sourceItem: scene; textureSize: bh.px; format: ShaderEffectSource.RGBA16F; smooth: true }

    // glow from the camera's own optics
    component Blur: Pass {
        property var src
        property vector2d dir
        property real spread: 1
        fragmentShader: "../shaders/blur.frag.qsb"
    }
    readonly property size q4: Qt.size(Math.ceil(px.width / 4), Math.ceil(px.height / 4))
    readonly property size q16: Qt.size(Math.ceil(px.width / 16), Math.ceil(px.height / 16))
    Blur { id: b1; src: hdrTex; dir: Qt.vector2d(1 / bh.q4.width, 0) }
    Tex { id: t1; sourceItem: b1; textureSize: bh.q4; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b2; src: t1; dir: Qt.vector2d(0, 1 / bh.q4.height) }
    Tex { id: t2; sourceItem: b2; textureSize: bh.q4; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b3; src: t2; dir: Qt.vector2d(1 / bh.q16.width, 0) }
    Tex { id: t3; sourceItem: b3; textureSize: bh.q16; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b4; src: t3; dir: Qt.vector2d(0, 1 / bh.q16.height) }
    Tex { id: t4; sourceItem: b4; textureSize: bh.q16; format: ShaderEffectSource.RGBA16F; smooth: true }

    ShaderEffect {
        anchors.fill: parent
        blending: false
        vertexShader: "../shaders/pass.vert.qsb"
        property vector2d res: Qt.vector2d(bh.px.width, bh.px.height)
        property real bloom: 1.0
        property real oled: bh.oledMode ? 1.0 : 0.0
        property real dbg: bh.dbg
        property var hdr: hdrTex
        property var glowS: t2
        property var glowL: t4
        fragmentShader: "../shaders/final.frag.qsb"
    }
}
