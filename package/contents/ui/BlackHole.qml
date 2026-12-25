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
    property bool oledSoft: false
    property bool lowMemory: false          // small tables instead of full-screen textures, see LowMemory.qml
    property bool starVisit: false
    readonly property real starPeriod: 900     // M between visits; the first one starts soon after the wallpaper does
    property real starClock: (time - 400 + starPeriod - 40) % starPeriod
    property real starFrom: ((Math.floor((time - 400 + starPeriod - 40) / starPeriod) * 2.399963) + 2.2) % (2 * Math.PI)
    property real shiftX: 0
    property real shiftY: 0
    // quality: 0 = not chosen, 1 = high, 2 = medium, 3 = light
    property int quality: 0
    property bool hold: false          // draw nothing heavy until a quality is chosen
    property int suggested: 0          // from the speed test; 0 = not done yet
    readonly property int level: quality > 0 ? quality : hold ? 0 : suggested
    readonly property var preset: [ { scale: 1, aa: 1, edge: 1, sky: 64, fps: 30 },
                                    { scale: 1, aa: 3, edge: 8, sky: 4096, fps: 1000 },
                                    { scale: 0.67, aa: 2, edge: 5, sky: 2048, fps: 30 },
                                    { scale: 0.5, aa: 2, edge: 4, sky: 1024, fps: 20 } ][level]
    readonly property real renderScale: preset.scale
    property bool running: true
    property real time: 400            // units of M
    property int dbg: 0

    readonly property real camR: 60
    readonly property real fov: 52
    readonly property real a: Math.min(Math.max(spin, 0.01), 0.998)
    readonly property real rIn: isco(a)
    readonly property real rOut: 24
    readonly property real tanHalf: Math.tan(fov * Math.PI / 360) * Math.max(1, (width / Math.max(height, 1)) / 1.9)
    readonly property size px: level === 0 || lowMemory ? Qt.size(16, 9) : Qt.size(Math.max(2, Math.round(width * pixelRatio * renderScale)),
                                       Math.max(2, Math.round(height * pixelRatio * renderScale)))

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
        interval: Math.max(1, Math.round(1000 / Math.min(bh.fps, bh.preset.fps))); repeat: true
        running: bh.running && bh.visible && bh.ready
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
    readonly property var staticKey: [px.width, px.height, a, inclination, roll, tanHalf, shiftX, shiftY, preset.aa, starVisit]
    onStaticKeyChanged: redrawAll()
    onTimeChanged: redrawFrame()
    onTemperatureChanged: redrawFrame()
    onExposureChanged: redrawFrame()
    onOledModeChanged: redrawFrame()
    onOledSoftChanged: redrawFrame()
    onDbgChanged: redrawFrame()
    Component.onCompleted: remeasure()

    // Screen.devicePixelRatio is rounded up (150% reads as 2), which would draw far more pixels than the screen has.
    // An off-screen grab uses the exact scale, so read it from the size of one.
    property real pixelRatio: 1
    property bool measured: false
    readonly property var screenKey: [width, height, Screen.devicePixelRatio]
    onScreenKeyChanged: remeasure()
    function remeasure() { measured = false; busy = false; measure.restart() }
    function setRatio(r) {
        pixelRatio = r; measured = true
        ruler.source = ""; ruler.grab = null
        if (msPerMray > 0) redrawAll(); else startProbe()
    }
    Timer {
        id: measure
        interval: 50
        onTriggered: {
            if (bh.width <= 0 || bh.height <= 0) return
            if (!mark.grabToImage(r => { ruler.source = ""; ruler.grab = r; ruler.source = r.url }, Qt.size(1200, 2))) restart()     // no window yet
        }
    }
    Item { id: mark; width: 1200; height: 2; visible: false }
    Image {
        id: ruler
        property var grab
        visible: false; cache: false
        onStatusChanged: {
            if (status === Image.Ready) bh.setRatio(sourceSize.width / 1200)
            else if (status === Image.Error) bh.setRatio(bh.Screen.devicePixelRatio)
        }
    }

    // The heavy one-time work is cut into strips, one per frame, each sized to take about 0.1 s here.
    // Handing a slow chip all of it at once can run into the driver's time limit (about 2 s), which resets the graphics.
    property bool busy: false
    property int slot: -1              // -1 = sky map, 0..3 = which light-path texture
    property int strip: 0
    property int strips: 1
    readonly property int stripRows: Math.ceil(px.height / strips)
    property bool drawn: false
    property bool shown: false         // a finished picture exists
    readonly property bool ready: level > 0 && measured && msPerMray > 0 && !busy
    onLevelChanged: redrawAll()
    // A texture keeps its old size until it is drawn again, so switching to low-memory mode draws each one once at its
    // tiny size. That takes two frames with the wallpaper really on screen: hidden or without a size, nothing is drawn.
    property bool large: false         // full-size textures exist
    property int freeing: 0            // frames left
    onLowMemoryChanged: {
        shown = false; freeing = lowMemory && large ? 2 : 0
        redrawAll()
        if (freeing > 0) for (const t of [tx0, tx1, tx2, tx3, skyTex, hdrTex, t1, t2, t3, t4]) t.scheduleUpdate()
    }
    function frameDone() {
        drawn = true
        if (freeing > 0) freeing = visible && width > 0 && height > 0 ? freeing - 1 : 2
        if (lowMemory && freeing === 0) large = false
    }
    function redrawAll() {
        if (level === 0 || !measured || msPerMray <= 0) return
        busy = false
        if (lowMemory) return
        large = true
        const ms = px.width * px.height / 1e6 * preset.aa * preset.aa * msPerMray * 2.5      // 2.5: edges need extra rays
        strips = Math.max(1, Math.min(Math.ceil(ms / 100), Math.floor(px.height / 4)))
        slot = -1; strip = 0; drawn = false
        busy = true
        skyTex.scheduleUpdate()
    }
    function nextPiece() {
        drawn = false
        if (slot >= 0 && strip < strips) strip++
        else if (++slot > 3) { busy = false; shown = true; redrawFrame(); return }
        else strip = 0
        if (strip < strips) pieces.itemAt(strip).scheduleUpdate()
        else [tx0, tx1, tx2, tx3][slot].scheduleUpdate()
    }
    function redrawFrame() { if (ready && !lowMemory) for (const t of [hdrTex, t1, t2, t3, t4]) t.scheduleUpdate() }
    Connections { target: bh.Window.window; function onFrameSwapped() { bh.frameDone() } }
    Timer { interval: 8; repeat: true; running: bh.busy; onTriggered: if (bh.drawn) bh.nextPiece() }

    // Speed test: time a small piece of the real work, less the time an almost empty one takes
    property real msPerMray: 0         // ms per million light rays; 0 = not known yet
    property var probeMs: []
    property bool probing: false
    function startProbe() { if (!probing && msPerMray <= 0) { probing = true; probeMs = []; probeNext() } }
    function probeNext() {
        const n = probeMs.length, t = Date.now()
        const k = (n < 4 ? 16 : n < 6 ? 160 : 640) / pixelRatio       // the grab multiplies by the ratio
        const s = Qt.size(Math.round(k), Math.round(k * 9 / 16))
        if (probe.grabToImage(() => {
            probeMs.push(Date.now() - t)
            const base = Math.min(...probeMs.slice(1, 4)), small = Math.min(...probeMs.slice(4, 6)) - base
            if (n < 5 || (n === 5 && small < 20) || n === 6) probeNext()
            else if (n === 5) probeDone(small / 0.1296)
            else probeDone(Math.max(1, Math.min(...probeMs.slice(6)) - base) / 2.0736)
        }, s)) return
        probing = false; probeRetry.restart()       // no window yet
    }
    Timer { id: probeRetry; interval: 100; onTriggered: bh.startProbe() }
    function probeDone(rate) {
        probing = false; rate = Math.max(rate, 5); msPerMray = rate      // very small readings are mostly timing noise
        // this monitor exactly; the others from the rounded-up ratio, where 2 is most often 1.5 or so
        let mpx = width * height * pixelRatio * pixelRatio / 1e6
        for (const s of Qt.application.screens) if (s.name !== Screen.name) {
            const r = s.devicePixelRatio === 2 ? 1.6 : s.devicePixelRatio
            mpx += s.width * s.height * r * r / 1e6
        }
        const load = rate * mpx
        suggested = load < 200 ? 1 : load < 500 ? 2 : 3
        console.warn("Black Hole: speed test", rate.toFixed(1), "ms per million rays,", mpx.toFixed(1), "Mpixel, suggested quality",
                     ["", "high", "medium", "light"][suggested])
        redrawAll()
    }

    component Pass: ShaderEffect { visible: false; vertexShader: "../shaders/pass.vert.qsb"; blending: false; width: bh.width; height: bh.height }
    component Tex: ShaderEffectSource { visible: false; width: 1; height: 1; smooth: false; live: false }
    component TraceTex: Tex { visible: bh.busy || bh.freeing > 0; textureSize: bh.px; sourceItem: sheet }   // 1 pixel, under the cover: being on screen is what gets it drawn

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
        property int aa: bh.preset.aa
        property int aaEdge: bh.preset.edge
        property real row0: 0
        property real rows: res.y
        property real inner: bh.starVisit && slot < 2 ? 1 : 0     // the third image is thinner than a pixel: leave it alone
        fragmentShader: "../shaders/trace.frag.qsb"
    }
    // the strips, side by side; each is drawn when it first becomes visible or is asked to update
    Item {
        id: sheet
        width: 64; height: bh.px.height; visible: bh.busy
        Repeater {
            id: pieces
            model: bh.busy ? bh.strips : 0
            delegate: ShaderEffect {
                id: piece
                required property int index
                readonly property int n: Math.max(1, Math.min(bh.stripRows, bh.px.height - y))
                function scheduleUpdate() { tex.scheduleUpdate() }
                y: index * bh.stripRows
                width: sheet.width; height: n
                visible: bh.slot >= 0 && (bh.slot > 0 || index <= bh.strip)
                blending: false
                vertexShader: "../shaders/pass.vert.qsb"
                fragmentShader: "../shaders/copy.frag.qsb"
                property var src: Tex {
                    id: tex
                    parent: piece
                    textureSize: Qt.size(bh.px.width, piece.n)
                    format: ShaderEffectSource.RGBA32F
                    sourceItem: Trace { parent: piece; slot: Math.max(bh.slot, 0); row0: piece.y; rows: piece.n }
                }
            }
        }
    }
    Trace { id: probe; slot: 3; res: Qt.vector2d(640, 360); aa: 3; aaEdge: 3 }
    TraceTex { id: tx0; format: ShaderEffectSource.RGBA32F }
    TraceTex { id: tx1; format: ShaderEffectSource.RGBA16F }
    TraceTex { id: tx2; format: ShaderEffectSource.RGBA16F }
    TraceTex { id: tx3; format: ShaderEffectSource.RGBA32F }

    Pass { id: skyPass; fragmentShader: "../shaders/sky.frag.qsb" }
    Tex { id: skyTex; sourceItem: skyPass; visible: bh.busy || bh.freeing > 0; textureSize: bh.lowMemory ? Qt.size(4, 2) : Qt.size(bh.preset.sky, bh.preset.sky / 2); format: ShaderEffectSource.RGBA16F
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
        property real oled: bh.oledMode ? (bh.oledSoft ? 2.0 : 1.0) : 0.0
        property real dbg: bh.dbg
        property vector4d star: Qt.vector4d(bh.starClock, bh.starFrom, bh.starVisit ? 1 : 0, bh.fMax)
        property var hit0: tx0
        property var hit1: tx1
        property var hit2: tx2
        property var rays: tx3
        property var skyMap: skyTex
        fragmentShader: "../shaders/scene.frag.qsb"
    }
    Tex { id: hdrTex; visible: bh.freeing > 0; sourceItem: scene; textureSize: bh.px; format: ShaderEffectSource.RGBA16F; smooth: true }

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
    Tex { id: t1; visible: bh.freeing > 0; sourceItem: b1; textureSize: bh.q4; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b2; src: t1; dir: Qt.vector2d(0, 1 / bh.q4.height) }
    Tex { id: t2; visible: bh.freeing > 0; sourceItem: b2; textureSize: bh.q4; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b3; src: t2; dir: Qt.vector2d(1 / bh.q16.width, 0) }
    Tex { id: t3; visible: bh.freeing > 0; sourceItem: b3; textureSize: bh.q16; format: ShaderEffectSource.RGBA16F; smooth: true }
    Blur { id: b4; src: t3; dir: Qt.vector2d(0, 1 / bh.q16.height) }
    Tex { id: t4; visible: bh.freeing > 0; sourceItem: b4; textureSize: bh.q16; format: ShaderEffectSource.RGBA16F; smooth: true }

    Rectangle { anchors.fill: parent; color: "black" }        // covers the pixels above until the picture is ready
    ShaderEffect {
        anchors.fill: parent
        visible: bh.shown
        blending: false
        vertexShader: "../shaders/pass.vert.qsb"
        property vector2d res: Qt.vector2d(bh.px.width, bh.px.height)
        property real bloom: 1.0
        property real oled: bh.oledMode ? (bh.oledSoft ? 2.0 : 1.0) : 0.0
        property real dbg: bh.dbg
        property var hdr: hdrTex
        property var glowS: t2
        property var glowL: t4
        fragmentShader: "../shaders/final.frag.qsb"
    }
    Loader {
        anchors.fill: parent
        active: bh.lowMemory && bh.ready
        Component.onCompleted: setSource("LowMemory.qml", { bh: bh })
    }
}
