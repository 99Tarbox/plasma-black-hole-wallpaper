// Rotating (Kerr) black hole with a thin accretion disk: the web version of the KDE Plasma wallpaper.
// Light paths are traced once per size/setting change, in small pieces; each frame only animates gas and stars.
// Runs in Lively Wallpaper (Windows) or any browser with WebGL 2. License: GPL-2.0-or-later
'use strict'
const $ = id => document.getElementById(id)
const canvas = $('view'), note = $('note')

// ---- settings: [name, label, default, min, max, step, unit] / [name, label, default] / [name, label, default, [items]]
const CONTROLS = [
    ['quality', 'Quality', 0, ['Automatic', 'High (strong graphics card)', 'Medium', 'Light (built-in or older graphics)']],
    ['starVisit', 'Visiting star: now and then one spirals in and is torn apart', false],
    ['spin', 'Spin (1 = maximum)', 0.9, 0.01, 0.998, 0.001, ''],
    ['inclination', 'View angle (90 = edge-on)', 82, 5, 89, 1, '°'],
    ['roll', 'Tilt', -11, -90, 90, 1, '°'],
    ['temperature', 'Peak gas temperature', 4800, 3000, 20000, 100, ' K'],
    ['exposure', 'Brightness', 1, 0.1, 4, 0.1, ''],
    ['speed', 'Speed', 1.5, 0, 10, 0.1, ''],
    ['shiftX', 'Move left / right', 0, -0.8, 0.8, 0.01, ''],
    ['shiftY', 'Move down / up', 0, -0.5, 0.5, 0.01, ''],
    ['fps', 'Frames per second', 30, 5, 120, 1, ''],
    ['oledMode', 'OLED mode (true black background)', false],
    ['oledSoft', 'Softer: with OLED mode, keep the glow and brighter clouds', false]
]
const S = {}
for (const c of CONTROLS) S[c[0]] = c[2]
const query = new URLSearchParams(location.search)
function clean(name, v) {
    const c = CONTROLS.find(c => c[0] === name); if (!c) return undefined
    if (typeof c[2] === 'boolean') return v === true || v === 'true' || v === '1' || v === 1
    v = Number(v); if (!Number.isFinite(v)) return undefined
    return Array.isArray(c[3]) ? Math.min(Math.max(Math.round(v), 0), c[3].length - 1) : Math.min(Math.max(v, c[3]), c[4])
}
function set(name, v) {
    v = clean(name, v); if (v === undefined || S[name] === v) return
    S[name] = v; dirty = true
}
let dirty = true, paused = false, inLively = false

// ---- same constants and formulas as BlackHole.qml
const camR = 60, fov = 52, rOut = 24, tc = 110, starPeriod = 900
const PRESETS = [null, { scale: 1, aa: 3, edge: 8, sky: 4096, fps: 1000 }, { scale: 0.67, aa: 2, edge: 5, sky: 2048, fps: 30 }, { scale: 0.5, aa: 2, edge: 4, sky: 1024, fps: 20 }]
function isco(a) {
    const z1 = 1 + Math.cbrt(1 - a*a) * (Math.cbrt(1 + a) + Math.cbrt(1 - a)), z2 = Math.sqrt(3*a*a + z1*z1)
    return 3 + z2 - Math.sqrt((3 - z1) * (3 + z1 + 2*z2))
}
function flux(r, a) {           // Page-Thorne (1974), used to find the peak
    const x = Math.sqrt(r), x0 = Math.sqrt(isco(a)), k = Math.acos(a), L = Math.log
    const x1 = 2*Math.cos((k - Math.PI)/3), x2 = 2*Math.cos((k + Math.PI)/3), x3 = -2*Math.cos(k/3)
    const b = x - x0 - 1.5*a*L(x/x0)
        - 3*(x1-a)*(x1-a)/(x1*(x1-x2)*(x1-x3))*L((x-x1)/(x0-x1))
        - 3*(x2-a)*(x2-a)/(x2*(x2-x1)*(x2-x3))*L((x-x2)/(x0-x2))
        - 3*(x3-a)*(x3-a)/(x3*(x3-x1)*(x3-x2))*L((x-x3)/(x0-x3))
    return Math.max(1.5*b/(x*x*(x*x*x - 3*x + 2*a)), 0)/r
}
let time = 400                  // units of M
function gen(k) {               // turbulence: two overlapping generations, cross-faded
    const u = time / tc + 0.5*k, f = u - Math.floor(u), s = Math.sin(Math.PI * f)
    return [f*tc + 45, (Math.floor(u) % 500) * 2 + k, s*s, 0]
}

// ---- WebGL
let gl, prog = {}, tex = {}, fbo, vao, geo = {}, level = 0, suggested = 0, msPerMray = 0, lost = 0
let job = null                  // the start-up work in progress
let ready = false, shown = false
const sleep = ms => new Promise(r => setTimeout(r, ms))
const VERT = `#version 300 es
uniform float flip; out highp vec2 qt_TexCoord0;
void main(){ vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2); qt_TexCoord0=vec2(p.x,flip>0.5?1.0-p.y:p.y); gl_Position=vec4(p*2.0-1.0,0.0,1.0); }`

async function setup() {
    gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false, stencil: false, powerPreference: 'high-performance' })
    if (!gl) throw new Error('This needs WebGL 2, which this browser or graphics driver does not offer.')
    if (!gl.getExtension('EXT_color_buffer_float')) throw new Error('This graphics driver cannot draw to float textures, which the light paths need.')
    const parallel = gl.getExtension('KHR_parallel_shader_compile')
    prog = {}; tex = {}; fbo = gl.createFramebuffer(); vao = gl.createVertexArray(); gl.bindVertexArray(vao)
    const compile = (type, text) => { const s = gl.createShader(type); gl.shaderSource(s, text); gl.compileShader(s); return s }
    for (const name in window.BH_SHADERS) {         // start them all, then wait: the driver may work on them side by side
        const p = gl.createProgram(), v = compile(gl.VERTEX_SHADER, VERT), f = compile(gl.FRAGMENT_SHADER, window.BH_SHADERS[name])
        gl.attachShader(p, v); gl.attachShader(p, f); gl.linkProgram(p); prog[name] = { p, f }
    }
    for (const name in prog) {
        const q = prog[name]
        if (parallel) while (!gl.isContextLost() && !gl.getProgramParameter(q.p, parallel.COMPLETION_STATUS_KHR)) await sleep(20)
        if (gl.isContextLost()) return false
        if (!gl.getProgramParameter(q.p, gl.LINK_STATUS)) throw new Error('Shader "' + name + '" did not build: ' + (gl.getShaderInfoLog(q.f) || gl.getProgramInfoLog(q.p)))
        q.u = {}
        for (let i = 0, n = gl.getProgramParameter(q.p, gl.ACTIVE_UNIFORMS); i < n; i++) { const u = gl.getActiveUniform(q.p, i); q.u[u.name] = { at: gl.getUniformLocation(q.p, u.name), type: u.type } }
    }
    return true
}
function texture(name, w, h, format, filter) {
    const old = tex[name], key = [w, h, format].join()
    if (old && old.key === key) return old
    if (old) gl.deleteTexture(old.t)
    const t = gl.createTexture(), mip = filter === 'mip', F = mip || filter === 'linear' ? gl.LINEAR : gl.NEAREST
    gl.bindTexture(gl.TEXTURE_2D, t)
    gl.texStorage2D(gl.TEXTURE_2D, mip ? Math.floor(Math.log2(Math.max(w, h))) + 1 : 1, format, w, h)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : F)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, F)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, mip ? gl.REPEAT : gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
    return tex[name] = { t, w, h, key }
}
function draw(name, target, values, y0, rows) {     // target null = the screen
    const q = prog[name]; let unit = 0
    gl.useProgram(q.p)
    gl.bindFramebuffer(gl.FRAMEBUFFER, target ? fbo : null)
    if (target) gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, target.t, 0)
    gl.viewport(0, y0 || 0, target ? target.w : canvas.width, rows || (target ? target.h : canvas.height))
    values = Object.assign({ qt_Opacity: 1, flip: target ? 0 : 1 }, values)
    for (const n in q.u) {
        const { at, type } = q.u[n], v = values[n]
        if (type === gl.SAMPLER_2D) { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, v.t); gl.uniform1i(at, unit++) }
        else if (type === gl.INT) gl.uniform1i(at, v)
        else if (type === gl.FLOAT) gl.uniform1f(at, v || 0)
        else if (type === gl.FLOAT_VEC2) gl.uniform2fv(at, v)
        else gl.uniform4fv(at, v)
    }
    gl.drawArrays(gl.TRIANGLES, 0, 3)
}
function finish() { gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, new Float32Array(4)) }      // waits until the last draw is done

function traceValues(slot, w, h, aa, edge) {
    return { slot, spin: geo.a, camR, incl: S.inclination * Math.PI / 180, roll: S.roll * Math.PI / 180, tanHalf: geo.tanHalf, rIn: geo.rIn, rOut, fMax: geo.fMax,
             res: [w, h], shift: [S.shiftX, S.shiftY], aa, aaEdge: edge, row0: 0, rows: h, inner: S.starVisit && slot < 2 ? 1 : 0 }
}
function speedTest() {           // times a small piece of the real work, less the time an almost empty one takes
    const run = (w, h) => { const t = texture('probe', w, h, gl.RGBA32F), t0 = performance.now(); draw('trace', t, traceValues(3, w, h, 3, 3)); finish(); return performance.now() - t0 }
    run(16, 9)
    const base = Math.min(run(16, 9), run(16, 9)), small = Math.min(run(160, 90), run(160, 90)) - base
    msPerMray = Math.max(small < 20 ? (run(640, 360) - base) / 2.0736 : small / 0.1296, 5)
    gl.deleteTexture(tex.probe.t); delete tex.probe
}

let size = [0, 0]
function measure(entries) {
    const e = entries && entries[0], d = e && e.devicePixelContentBoxSize
    const s = d ? [d[0].inlineSize, d[0].blockSize] : [Math.round(canvas.clientWidth * devicePixelRatio), Math.round(canvas.clientHeight * devicePixelRatio)]
    if (s[0] > 1 && s[1] > 1 && (s[0] !== size[0] || s[1] !== size[1])) { size = s; dirty = true }
}
const watcher = new ResizeObserver(measure)
try { watcher.observe(canvas, { box: 'device-pixel-content-box' }) } catch (e) { watcher.observe(canvas) }

let staticKey = ''
function plan() {                // works out what a changed setting means
    dirty = false
    const a = Math.min(Math.max(S.spin, 0.01), 0.998), aspect = size[0] / size[1]
    geo = { a, rIn: isco(a), tanHalf: Math.tan(fov * Math.PI / 360) * Math.max(1, aspect / 1.9), fMax: 0 }
    for (let r = geo.rIn; r < 20; r *= 1.004) geo.fMax = Math.max(geo.fMax, flux(r, a))
    if (!msPerMray) speedTest()
    const load = msPerMray * size[0] * size[1] / 1e6
    suggested = load < 100 ? 1 : load < 250 ? 2 : 3
    level = lost ? 3 : S.quality || suggested
    const P = PRESETS[level]
    geo.w = Math.max(2, Math.round(size[0] * P.scale)); geo.h = Math.max(2, Math.round(size[1] * P.scale))
    const key = [geo.w, geo.h, size, level, a, S.inclination, S.roll, S.shiftX, S.shiftY, S.starVisit].join()
    if (key === staticKey && (ready || job)) return
    staticKey = key; ready = false
    const ms = geo.w * geo.h / 1e6 * P.aa * P.aa * msPerMray * 2.5          // 2.5: edges need extra rays
    const strips = Math.max(1, Math.min(Math.ceil(ms / 100), Math.floor(geo.h / 4)))
    job = { slot: -1, strip: 0, rows: Math.ceil(geo.h / strips), fence: null }
}
// One piece at a time, and the next only when the graphics card has finished the last. Handing a slow chip all of it
// at once can run into the driver's time limit (about 2 s), which resets the graphics.
function step() {
    if (job.fence) {
        const s = gl.clientWaitSync(job.fence, 0, 0)
        if (s === gl.TIMEOUT_EXPIRED) return
        gl.deleteSync(job.fence); job.fence = null
    }
    const P = PRESETS[level]
    if (job.slot < 0) {
        const t = texture('sky', P.sky, P.sky / 2, gl.RGBA16F, 'mip')
        if (!t.done) { draw('sky', t, {}); gl.bindTexture(gl.TEXTURE_2D, t.t); gl.generateMipmap(gl.TEXTURE_2D); t.done = true }
        job.slot = 0
    } else if (job.slot > 3) { job = null; ready = true; return }
    else {
        const t = texture('hit' + job.slot, geo.w, geo.h, job.slot === 0 || job.slot === 3 ? gl.RGBA32F : gl.RGBA16F)
        const y = job.strip * job.rows, n = Math.min(job.rows, geo.h - y), v = traceValues(job.slot, geo.w, geo.h, P.aa, P.edge)
        v.row0 = y; v.rows = n
        draw('trace', t, v, y, n)
        if (++job.strip * job.rows >= geo.h) { job.strip = 0; job.slot++ }
    }
    job.fence = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0); gl.flush()
}
function frame() {
    const { w, h } = geo, clock = (time - 400 + starPeriod - 40), oled = S.oledMode ? (S.oledSoft ? 2 : 1) : 0
    if (canvas.width !== size[0] || canvas.height !== size[1]) { canvas.width = size[0]; canvas.height = size[1] }
    const hdr = texture('hdr', w, h, gl.RGBA16F, 'linear'), q = n => [Math.ceil(w / n), Math.ceil(h / n)], [w4, h4] = q(4), [w16, h16] = q(16)
    draw('scene', hdr, { res: [w, h], tanHalf: geo.tanHalf, rIn: geo.rIn, rOut, spin: geo.a, tempK: S.temperature, exposure: 3 * S.exposure,
        orbit: (time / (camR * Math.sqrt(camR) + geo.a)) % (2 * Math.PI), layA: gen(0), layB: gen(1), skyGain: 1, oled, dbg: 0,
        star: [clock % starPeriod, (Math.floor(clock / starPeriod) * 2.399963 + 2.2) % (2 * Math.PI), S.starVisit ? 1 : 0, geo.fMax],
        hit0: tex.hit0, hit1: tex.hit1, hit2: tex.hit2, rays: tex.hit3, skyMap: tex.sky })
    let src = hdr           // glow from the camera's own optics
    for (const [name, tw, th, dir] of [['t1', w4, h4, [1 / w4, 0]], ['t2', w4, h4, [0, 1 / h4]], ['t3', w16, h16, [1 / w16, 0]], ['t4', w16, h16, [0, 1 / h16]]]) {
        const t = texture(name, tw, th, gl.RGBA16F, 'linear'); draw('blur', t, { src, dir, spread: 1 }); src = t
    }
    draw('final', null, { res: [w, h], bloom: 1, oled, dbg: 0, hdr, glowS: tex.t2, glowL: tex.t4 })
    if (!shown) { shown = true; note.textContent = '' }
}

let last = 0, lookKey = ''
function tick(now) {
    if (!gl || gl.isContextLost()) return
    requestAnimationFrame(tick)
    if (paused) { last = 0; return }
    if (dirty && size[0]) plan()
    if (job) { step(); if (job) return }
    if (!ready) return
    const look = [S.temperature, S.exposure, S.oledMode, S.oledSoft, staticKey, still].join(), changed = look !== lookKey
    const gap = 1000 / Math.min(S.fps, PRESETS[level].fps)
    if (!changed && (still !== null || (last && now - last < gap - 2))) return
    if (still !== null) time = still
    else if (last) time += Math.min(Math.max(now - last, 0), 200) / 1000 * S.speed
    // keep to an even beat instead of drifting with the screen's refresh
    last = last && now - last < 2 * gap ? last + Math.max(gap, 0) * (now - last >= gap - 2 ? 1 : 0) || now : now
    lookKey = look; frame()
}
let still = query.has('t') ? Number(query.get('t')) : null      // ?t=970 holds one moment, for comparing pictures
async function start() {
    try {
        note.textContent = 'Preparing the light paths...'
        staticKey = ''; lookKey = ''; ready = shown = false; job = null; dirty = true
        if (!await setup()) return
        measure(); requestAnimationFrame(tick)
    } catch (e) { note.textContent = e.message; console.error(e) }
}
canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); lost++; note.textContent = lost > 1 ? 'The graphics driver stopped twice, so the wallpaper is off.' : 'The graphics driver restarted. Trying again on Light...' })
canvas.addEventListener('webglcontextrestored', () => { if (lost < 2) { msPerMray = 0; start() } })

// ---- Lively Wallpaper calls these two
window.livelyPropertyListener = (name, value) => { if (!inLively) { inLively = true; $('open').hidden = $('panel').hidden = true } set(name, value) }
window.livelyWallpaperPlaybackChanged = data => { let d = data; while (typeof d === 'string') d = JSON.parse(d); paused = !!d.IsPaused }

// ---- settings window, for use in a plain browser
function save() { try { localStorage.setItem('black-hole', JSON.stringify(S)) } catch (e) { } }
function panel() {
    try { const o = JSON.parse(localStorage.getItem('black-hole') || '{}'); for (const n in o) set(n, o[n]) } catch (e) { }
    for (const [n, v] of query) set(n, v)
    const P = $('panel'), rows = {}
    const refresh = () => { for (const n in rows) rows[n]() }
    for (const [name, label, def, min, max, step, unit] of CONTROLS) {
        const L = document.createElement('label'), text = document.createElement('span'); text.textContent = label
        let input
        if (typeof def === 'boolean') {
            input = document.createElement('input'); input.type = 'checkbox'; L.className = 'check'; L.append(input, text)
            rows[name] = () => { input.checked = S[name]; if (name === 'oledSoft') { input.disabled = !S.oledMode; L.classList.toggle('off', !S.oledMode) } }
            input.onchange = () => { set(name, input.checked); save(); refresh() }
        } else if (Array.isArray(min)) {
            input = document.createElement('select'); min.forEach((t, i) => input.add(new Option(t, i))); L.append(text, input)
            rows[name] = () => { input.value = S[name] }
            input.onchange = () => { set(name, input.value); save() }
        } else {
            const out = document.createElement('output'); input = document.createElement('input'); input.type = 'range'; Object.assign(input, { min, max, step }); L.append(text, out, input)
            rows[name] = () => { input.value = S[name]; out.textContent = Number(S[name]) + unit }
            input.oninput = () => { set(name, input.value); rows[name]() ; save() }
        }
        P.append(L)
    }
    const row = document.createElement('div'); row.className = 'row'
    const button = (t, f) => { const b = document.createElement('button'); b.textContent = t; b.onclick = f; row.append(b) }
    button('Full screen', () => document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen())
    button('Defaults', () => { for (const c of CONTROLS) set(c[0], c[2]); save(); refresh() })
    button('Close', () => show(false))
    const p = document.createElement('p')
    p.innerHTML = 'Computed live, not a video. Also a Windows wallpaper (with Lively) and a KDE Plasma 6 wallpaper: <a href="https://github.com/99Tarbox/plasma-black-hole-wallpaper" target="_blank" rel="noopener">source and downloads</a>.'
    P.append(row, p); refresh()
    const open = $('open'), show = on => { P.hidden = !on; open.hidden = on; (on ? P.querySelector('select') : open).focus() }
    open.onclick = () => show(true)
    addEventListener('keydown', e => { if (e.key === 'Escape' && !P.hidden) show(false) })
    let idle; const wake = () => { open.style.opacity = 1; document.body.style.cursor = ''; clearTimeout(idle); idle = setTimeout(() => { if (P.hidden) { open.style.opacity = 0; document.body.style.cursor = 'none' } }, 3000) }
    for (const e of ['pointermove', 'pointerdown', 'keydown']) addEventListener(e, wake)
    open.hidden = inLively || query.has('bare'); wake()
}
window.blackHole = { settings: S, set, info: () => ({ level, suggested, msPerMray, ready, shown, time, size, lost, renderer: gl && (e => e ? gl.getParameter(e.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER))(gl.getExtension('WEBGL_debug_renderer_info')) }) }
panel()
start()
