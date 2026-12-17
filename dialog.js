// credit FALLLEENN for this code so aura
// basically like a game dialogue system so i can SAY stuff to you and it actually looks really nice and feels clean
// again thanks alot fallen.hackclub.com for this AMZINGBALLS script tttytyttyty


// dialog

const FONT_URL = 'https://cdn.jsdelivr.net/npm/@fontsource/jua@5/index.css'

const CSS = `
.dlg, .dlg * { box-sizing: border-box; }
.dlg { position: absolute; inset: 0; overflow: hidden; --u: 1px; font-family: 'Jua', ui-sans-serif, system-ui, sans-serif; font-synthesis: none; user-select: none; -webkit-user-select: none; cursor: pointer; -webkit-tap-highlight-color: transparent; }
.dlg-scene { position: absolute; left: 50%; bottom: calc(var(--u) * 40); width: calc(var(--u) * 974); height: calc(var(--u) * 201); margin-left: calc(var(--u) * -487); visibility: hidden; }
.dlg-bubble { position: absolute; inset: 0; transform-origin: 50% 100%; }
.dlg-bounce { position: relative; width: 100%; height: 100%; }
.dlg-shape { position: absolute; overflow: visible; will-change: transform; left: calc(var(--u) * -25.63); top: calc(var(--u) * -25.66); width: calc(var(--u) * 1025.26); height: calc(var(--u) * 252.32); }
.dlg-text-wrap { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; }
.dlg-text { width: calc(var(--u) * 688); font-size: calc(var(--u) * 40); line-height: 1.3; color: var(--dlg-text, #fff); text-align: center; text-wrap: balance; word-break: break-word; }
.dlg-text p { margin: 0; }
.dlg-word { display: inline-block; transform-origin: 50% 60%; }
.dlg-arrow { position: absolute; right: calc(var(--u) * 50); bottom: calc(var(--u) * 29.6); width: calc(var(--u) * 23); height: calc(var(--u) * 32.45); display: none; align-items: center; justify-content: center; }
.dlg-arrow path { fill: var(--dlg-accent, #fff); }
.dlg-arrow svg { flex: none; overflow: visible; width: calc(var(--u) * 31.93); height: calc(var(--u) * 22.25); transform: rotate(-88.64deg); animation: dlg-nudge 0.8s ease-in-out 0.3s infinite; }
@keyframes dlg-nudge { 0%, 100% { transform: translateX(0) rotate(-88.64deg); } 50% { transform: translateX(3px) rotate(-88.64deg); } }
.dlg-choices { position: absolute; right: calc(var(--u) * 63.6); bottom: calc(var(--u) * 173.3); display: none; align-items: center; justify-content: center; z-index: 2; }
.dlg-card { display: flex; flex-direction: column; align-items: flex-start; overflow: hidden; width: max-content; min-width: calc(var(--u) * 285); max-width: calc(var(--u) * 600); border-radius: calc(var(--u) * 16); transform-origin: 0% 100%; }
.dlg-choice { appearance: none; border: 0; margin: 0; background: none; font: inherit; cursor: pointer; position: relative; display: flex; width: 100%; align-items: center; text-align: left; padding: calc(var(--u) * 15) calc(var(--u) * 33); font-size: calc(var(--u) * 28); line-height: 1.2; color: var(--dlg-text, #fff); outline: none; word-break: break-word; border-bottom: max(1px, calc(var(--u) * 1)) dashed color-mix(in srgb, var(--dlg-text, #fff) 50%, transparent); }
.dlg-choice:last-child { border-bottom: none; }
.dlg-hl { position: absolute; inset: 0; pointer-events: none; opacity: 0; background: var(--dlg-hl, #000); transition: opacity 0.18s ease-out; }
.dlg-label { position: relative; transform: translateX(calc(var(--u) * var(--nudge, 0))); }
.dlg-hint { position: absolute; right: calc(var(--u) * 60); bottom: calc(100% + var(--u) * 18); font-size: 15px; color: var(--dlg-hint, rgba(0, 0, 0, 0.4)); white-space: nowrap; pointer-events: none; opacity: 0; transition: opacity 0.4s; }
.dlg-hint.on { opacity: 1; }
.dlg.is-compact .dlg-hint { right: 8px; bottom: calc(100% + 10px); font-size: 13px; }
.dlg-ask { flex-direction: row; align-items: center; gap: calc(var(--u) * 12); padding: calc(var(--u) * 12) calc(var(--u) * 12) calc(var(--u) * 12) calc(var(--u) * 28); }
.dlg-field { appearance: none; border: 0; outline: 0; background: none; margin: 0; padding: 0; width: calc(var(--u) * 300); font: inherit; font-size: max(16px, calc(var(--u) * 28)); color: var(--dlg-text, #fff); caret-color: var(--dlg-accent, #fff); user-select: text; -webkit-user-select: text; }
.dlg-field::placeholder { color: color-mix(in srgb, var(--dlg-text, #fff) 45%, transparent); }
.dlg-go { appearance: none; border: 0; margin: 0; cursor: pointer; font: inherit; font-size: max(15px, calc(var(--u) * 24)); padding: calc(var(--u) * 8) calc(var(--u) * 20); border-radius: calc(var(--u) * 10); background: var(--dlg-accent, #f9af3f); color: var(--dlg-text, #fff); }

.dlg-fx-wobble, .dlg-fx-shake { display: inline-block; will-change: transform; }
@keyframes dlg-wobble { 0%, 100% { transform: translateY(0.07em) rotate(-4deg); } 50% { transform: translateY(-0.07em) rotate(4deg); } }
.dlg-fx-wobble { animation: dlg-wobble 0.75s ease-in-out infinite; animation-delay: calc(var(--i, 0) * -0.11s); }
@keyframes dlg-shake {
  0% { transform: translate(0.03em, -0.02em) rotate(1.5deg); }
  25% { transform: translate(-0.03em, 0.02em) rotate(-1deg); }
  50% { transform: translate(0.02em, 0.03em) rotate(-1.5deg); }
  75% { transform: translate(-0.02em, -0.03em) rotate(1deg); }
  100% { transform: translate(0.03em, -0.02em) rotate(1.5deg); }
}
.dlg-fx-shake { animation: dlg-shake 0.16s steps(1, end) infinite; animation-delay: calc(var(--i, 0) * -0.04s); }
.dlg-fx-arrow { display: inline-block; margin: 0 0.12em; color: transparent; background: var(--dlg-accent, #f9af3f); -webkit-mask: var(--dlg-arrow) center / 1em no-repeat; mask: var(--dlg-arrow) center / 1em no-repeat; animation: dlg-arrow 1s ease-in-out infinite; }
.dlg { --dlg-arrow: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='3.6' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M3.5 12h15M12.5 5.5 19 12l-6.5 6.5'/%3E%3C/svg%3E"); }
@keyframes dlg-arrow { 50% { transform: translateX(0.14em); } }
.dlg-img { display: inline-block; height: 1em; width: auto; vertical-align: -0.14em; margin: 0 0.06em; }
.dlg-icon { display: inline-block; vertical-align: -0.08em; margin: 0 0.1em 0 0; }
.dlg-icon > i { display: block; width: 0.85em; height: 0.85em; background: var(--dlg-icon, currentColor); -webkit-mask: var(--src) center / contain no-repeat; mask: var(--src) center / contain no-repeat; }
.dlg-fx-good { color: var(--dlg-good, #9CB9B7); }
.dlg-fx-bad { color: var(--dlg-bad, #C06225); }
.dlg-fx-underline { text-decoration: underline; text-decoration-color: currentColor; text-decoration-thickness: 0.08em; text-underline-offset: 0.15em; }

.dlg.is-compact .dlg-scene { left: 12px; right: 12px; bottom: calc(12px + env(safe-area-inset-bottom)); width: auto; height: auto; max-width: 560px; margin: 0 auto; display: flex; flex-direction: column; gap: 12px; }
.dlg.is-compact .dlg-choices { position: relative; right: auto; bottom: auto; order: -1; align-self: flex-end; max-width: 100%; --u: 0.64px; }
.dlg.is-compact .dlg-card { max-width: min(calc(var(--u) * 600), 100%); }
.dlg.is-compact .dlg-bubble { position: relative; inset: auto; }
.dlg.is-compact .dlg-bounce { height: auto; min-height: 116px; padding: 22px 36px; display: flex; align-items: center; justify-content: center; }
.dlg.is-compact .dlg-text-wrap { position: relative; inset: auto; width: 100%; }
.dlg.is-compact .dlg-text { width: 100%; --u: 0.5px; }
.dlg.is-compact .dlg-arrow { --u: 0.6px; }
.dlg.is-compact .dlg-shape { left: -12px; top: -12px; width: calc(100% + 24px); height: calc(100% + 24px); }

@media (prefers-reduced-motion: reduce) {
  .dlg-fx-wobble, .dlg-fx-shake, .dlg-fx-arrow, .dlg-arrow svg { animation: none; }
}
`

const TEMPLATE = `
<div class="dlg-scene">
  <div class="dlg-bubble"><div class="dlg-bounce">
    <svg class="dlg-shape" aria-hidden="true" viewBox="0 0 1200 295" preserveAspectRatio="none"><path></path></svg>
    <div class="dlg-text-wrap"><div class="dlg-text"></div></div>
    <div class="dlg-arrow"><svg viewBox="0 0 31.9327 22.2504" aria-hidden="true"><path fill="#fff" d="M4.66215 0C-1.44709 0.403369 -0.266408 5.88222 1.08759 8.57122C3.74143 11.5964 9.79652 18.2853 12.7861 20.8399C15.7758 23.3945 18.7979 21.9043 19.9353 20.8399C22.4266 17.9828 28.0593 11.5292 30.6589 8.57122C34.0385 1.84864 29.9007 0.0560002 27.4093 0C19.2853 1.84868 11.1614 1.84868 4.66215 0Z"/></svg></div>
  </div></div>
  <div class="dlg-choices"></div>
  <div class="dlg-hint"></div>
</div>
`

function injectStyles() {
  if (document.getElementById('dlg-styles')) return
  const link = document.createElement('link')
  link.id = 'dlg-font'
  link.rel = 'stylesheet'
  link.href = FONT_URL
  document.head.appendChild(link)
  const style = document.createElement('style')
  style.id = 'dlg-styles'
  style.textContent = CSS
  document.head.appendChild(style)
}

function fontReady() {
  const link = document.getElementById('dlg-font')
  const sheet = link?.sheet ? Promise.resolve() : new Promise((r) => {
    link?.addEventListener('load', r, { once: true })
    link?.addEventListener('error', r, { once: true })
  })
  const load = sheet.then(() => document.fonts.load('40px Jua')).catch(() => {})
  return Promise.race([load, new Promise((r) => setTimeout(r, 2500))])
}

// lines
const END = null
const target = (go) => (go === 'end' ? END : go)

function toNodes(lines) {
  const list = lines.map((l, i) => ({ id: `line-${i}`, ...(typeof l === 'string' ? { text: l } : l) }))
  return list.map((l, i) => ({
    ...l,
    text: l.text ?? '',
    next: l.end ? END : l.next !== undefined ? target(l.next) : list[i + 1]?.id ?? END,
    choices: l.choices && Object.entries(l.choices).map(([label, go]) => ({ label, next: target(go) })),
  }))
}

// effects
const FX = ['wobble', 'shake', 'arrow', 'underline', 'good', 'bad']
// [img]path[/img] = image as-is, [icon]path[/icon] = image tinted to the text colour
const TAG = /\[(img|icon)\](.*?)\[\/(?:img|icon)\]|\[(\/?)([a-z]+)\]/gi

function parseEffects(line) {
  const runs = []
  const active = []
  let last = 0
  for (const match of line.matchAll(TAG)) {
    const [raw, kind, src, closing, name] = match
    if (!kind && !FX.includes(name)) continue
    if (match.index > last) runs.push({ text: line.slice(last, match.index), effects: [...active] })
    last = match.index + raw.length
    if (kind) { runs.push({ [kind.toLowerCase()]: src.trim(), effects: [...active] }); continue }
    if (closing) active.splice(active.lastIndexOf(name), 1)
    else active.push(name)
  }
  if (last < line.length) runs.push({ text: line.slice(last), effects: [...active] })
  return runs
}

function splitWords(runs) {
  const words = []
  let current = null
  for (const run of runs) {
    if (run.img || run.icon) {
      if (!current) { current = []; words.push(current) }
      current.push({ img: run.img, icon: run.icon, effects: run.effects })
      continue
    }
    for (const char of run.text) {
      if (/\s/.test(char)) { current = null; continue }
      if (!current) { current = []; words.push(current) }
      current.push({ char, effects: run.effects })
    }
  }
  return words
}

const wordText = (w) => w.map((c) => c.char ?? '').join('')

function pauseAfter(w) {
  const t = wordText(w).replace(/["')\]»]+$/, '')
  if (!/[\p{L}\p{N}]/u.test(t)) return w.some((c) => c.img || c.icon) ? 0 : -0.08
  if (/(\.{3}|…|[.!?])$/.test(t)) return 0.38
  if (/[,;:]$/.test(t)) return 0.18
  return 0
}

const STAGGER = 0.12
const DURATION = 0.4
const GLOW_ON = '0 0 0.18em rgba(255, 255, 255, 0.55)'
const GLOW_OFF = '0 0 0em rgba(255, 255, 255, 0)'
const PIC_GLOW_ON = 'drop-shadow(0 0 0.18em rgba(255, 255, 255, 0.55))'
const PIC_GLOW_OFF = 'drop-shadow(0 0 0em rgba(255, 255, 255, 0))'

// springs
const LINEAR_OK = globalThis.CSS?.supports?.('animation-timing-function', 'linear(0, 1)')
const springs = new Map()
export function spring(stiffness, damping, mass = 1) {
  const key = `${stiffness}/${damping}/${mass}`
  if (springs.has(key)) return springs.get(key)
  const dt = 1 / 240
  let x = 0, v = 0, t = 0, step = 0
  const pts = [0]
  while (t < 3) {
    v += ((-stiffness * (x - 1) - damping * v) / mass) * dt
    x += v * dt
    t += dt
    if (++step % 4 === 0) pts.push(+x.toFixed(4))
    if (Math.abs(x - 1) < 0.001 && Math.abs(v) < 0.02) break
  }
  pts.push(1)
  const out = LINEAR_OK
    ? { duration: Math.round(t * 1000), easing: `linear(${pts.join(', ')})` }
    : { duration: 450, easing: 'cubic-bezier(.34, 1.56, .64, 1)' }
  springs.set(key, out)
  return out
}

// wobble
const W = 1200, H = 295, PAD = 30, SEED = 7, WOBBLE = 19, SMOOTH = 6, CORNER = 45
export const WOBBLE_PAD = PAD
const rand = (i) => { const x = Math.sin(SEED * 12.9898 + i * 78.233) * 43758.5453; return x - Math.floor(x) }

function basePoint(t, r, w, h) {
  const sw = w - 2 * r, sh = h - 2 * r, arc = (Math.PI * r) / 2
  let d = t * (2 * sw + 2 * sh + 4 * arc)
  if (d < sw) return [PAD + r + d, PAD]
  d -= sw
  if (d < arc) { const a = -Math.PI / 2 + d / r; return [PAD + w - r + r * Math.cos(a), PAD + r + r * Math.sin(a)] }
  d -= arc
  if (d < sh) return [PAD + w, PAD + r + d]
  d -= sh
  if (d < arc) { const a = d / r; return [PAD + w - r + r * Math.cos(a), PAD + h - r + r * Math.sin(a)] }
  d -= arc
  if (d < sw) return [PAD + w - r - d, PAD + h]
  d -= sw
  if (d < arc) { const a = Math.PI / 2 + d / r; return [PAD + r + r * Math.cos(a), PAD + h - r + r * Math.sin(a)] }
  d -= arc
  if (d < sh) return [PAD, PAD + h - r - d]
  d -= sh
  const a = Math.PI + d / r
  return [PAD + r + r * Math.cos(a), PAD + r + r * Math.sin(a)]
}

const waves = Array.from({ length: 4 }, (_, k) => ({
  lobes: 1 + Math.floor(rand(k) * 5),
  speed: (0.1 + rand(k + 10) * 0.25) * (rand(k + 20) < 0.5 ? -1 : 1),
  phase: rand(k + 30) * Math.PI * 2,
  amp: 1 / (k + 1),
}))

function noise(t, time) {
  let v = 0, total = 0
  for (const w of waves) {
    v += w.amp * Math.sin(t * Math.PI * 2 * w.lobes + w.phase + time * w.speed * Math.PI * 2)
    total += w.amp
  }
  return v / total
}

export function buildWobblePath(time, w = W - 2 * PAD, h = H - 2 * PAD) {
  const n = 12 + SMOOTH * 4
  const cx = PAD + w / 2, cy = PAD + h / 2
  const pts = []
  for (let i = 0; i < n; i++) {
    const t = i / n
    const [x, y] = basePoint(t, CORNER, w, h)
    const dx = x - cx, dy = y - cy
    const len = Math.hypot(dx, dy) || 1
    const off = noise(t, time) * WOBBLE
    pts.push([x + (dx / len) * off, y + (dy / len) * off])
  }
  let d = `M ${pts[0][0].toFixed(1)} ${pts[0][1].toFixed(1)}`
  for (let i = 0; i < n; i++) {
    const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]
    const c1 = [p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6]
    const c2 = [p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6]
    d += ` C ${c1[0].toFixed(1)} ${c1[1].toFixed(1)}, ${c2[0].toFixed(1)} ${c2[1].toFixed(1)}, ${p2[0].toFixed(1)} ${p2[1].toFixed(1)}`
  }
  return d + ' Z'
}

// sound
let audio = null
const buffers = new Map()

function unlockAudio() {
  const Ctx = window.AudioContext || window.webkitAudioContext
  if (!Ctx) return
  audio ??= new Ctx()
  if (audio.state === 'suspended') audio.resume()
}

async function loadSound(url) {
  if (!url || buffers.has(url)) return
  buffers.set(url, null)
  try {
    const res = await fetch(url)
    if (!res.ok) throw new Error(`http ${res.status}`)
    buffers.set(url, await audio.decodeAudioData(await res.arrayBuffer()))
  } catch (err) {
    console.warn(`dialog: couldn't load ${url}`, err)
  }
}

function playBuffer(buffer, rate, vol) {
  const src = audio.createBufferSource()
  const gain = audio.createGain()
  src.buffer = buffer
  src.playbackRate.value = rate
  gain.gain.value = vol
  src.connect(gain).connect(audio.destination)
  src.start()
}

const make = (tag, cls, parent) => {
  const el = document.createElement(tag)
  if (cls) el.className = cls
  if (parent) parent.appendChild(el)
  return el
}

export function mountDialog(container, lines, settings = {}) {
  const {
    bubbleColor = '#2B271F',
    choiceColor = '#38342C',
    textColor = '#fff',
    accent = '#f9af3f',
    highlight = '#fff',
    good = '#9CB9B7',
    bad = '#C06225',
    hintColor,
    iconColor,
    sounds = {},
    volume = 1,
    vars = {},
    askAudio = true,
    soundOn: startSound = false,
    onAudio,
    onLine,
    onEnd,
  } = settings

  injectStyles()
  if (getComputedStyle(container).position === 'static') container.style.position = 'relative'
  const root = make('div', 'dlg', container)
  root.innerHTML = TEMPLATE
  const q = (s) => root.querySelector(s)
  const scene = q('.dlg-scene'), bubbleEl = q('.dlg-bubble'), bounceEl = q('.dlg-bounce')
  const svg = q('.dlg-shape'), shapeEl = q('.dlg-shape path'), textEl = q('.dlg-text')
  const arrowEl = q('.dlg-arrow'), choicesEl = q('.dlg-choices'), hintEl = q('.dlg-hint')
  shapeEl.setAttribute('fill', bubbleColor)
  root.style.setProperty('--dlg-text', textColor)
  root.style.setProperty('--dlg-accent', accent)
  root.style.setProperty('--dlg-hl', highlight)
  root.style.setProperty('--dlg-good', good)
  root.style.setProperty('--dlg-bad', bad)
  if (iconColor) root.style.setProperty('--dlg-icon', iconColor)
  if (hintColor) root.style.setProperty('--dlg-hint', hintColor)
  hintEl.textContent = matchMedia('(pointer: coarse)').matches ? 'tap to continue' : 'click or press space'

  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches
  const fill = (text) => text.replace(/\{\{\s*(\w+)\s*\}\}/g, (_, k) => vars[k] ?? '')
  let soundOn = false

  // sfx
  function enableSound(on) {
    soundOn = on
    onAudio?.(on)
    if (!on) return
    unlockAudio()
    Object.values(sounds).forEach(loadSound)
  }

  function sfx(kind, rate = 1, gain = 1) {
    const buffer = soundOn && audio?.state === 'running' && buffers.get(sounds[kind])
    if (buffer) playBuffer(buffer, rate, volume * gain)
  }

  const list = toNodes(lines)

  // preload every [img]/[icon] so they're cached before their line shows
  for (const n of list) {
    for (const [, , src] of String(n.text ?? '').matchAll(TAG)) if (src) new Image().src = src.trim()
  }
  const nodes = new Map(list.map((n) => [n.id, n]))
  nodes.set('__audio', { id: '__audio', text: 'audio?\n(audio recommended)', next: list[0]?.id, choices: [{ label: 'on', sound: true }, { label: 'off', sound: false }] })

  let state = { nodeId: null, phase: 'done' }
  let reveal = null, sceneShown = false, firstLine = true, hintShown = false
  let selected = 0, active = false, pressed = null
  let compact = false, inner = null, wobbleTime = 0
  const node = () => nodes.get(state.nodeId)

  // sizing
  function fitUnit() {
    const u = Math.min((root.clientWidth * 0.94) / 974, (root.clientHeight * 0.6) / 420)
    const wasCompact = compact
    compact = u < 0.5
    root.classList.toggle('is-compact', compact)
    root.style.setProperty('--u', `${Math.min(u, 1.2)}px`)
    if (wasCompact !== compact && state.phase !== 'done') fitText()
  }

  function measureBubble() {
    inner = compact ? { w: bounceEl.offsetWidth / 0.4, h: bounceEl.offsetHeight / 0.4 } : null
    svg.setAttribute('viewBox', inner ? `0 0 ${inner.w + 2 * PAD} ${inner.h + 2 * PAD}` : `0 0 ${W} ${H}`)
    drawShape()
  }

  const drawShape = () => shapeEl.setAttribute('d', inner ? buildWobblePath(wobbleTime * 0.15, inner.w, inner.h) : buildWobblePath(wobbleTime * 0.15))

  if (!reduced) {
    let last = 0
    const tick = (now) => {
      if (now - last >= 1000 / 30) { last = now; wobbleTime = now / 1000; drawShape() }
      requestAnimationFrame(tick)
    }
    requestAnimationFrame(tick)
  }

  let pendingResize = 0
  const ro = new ResizeObserver(() => {
    cancelAnimationFrame(pendingResize)
    pendingResize = requestAnimationFrame(() => { fitUnit(); measureBubble() })
  })
  ro.observe(root)
  ro.observe(bounceEl)

  // flow
  function goTo(id) {
    if (id === END || id === undefined) return finish()
    const next = nodes.get(id)
    if (!next) throw new Error(`dialog: no line with id "${id}"`)
    state = { nodeId: id, phase: 'revealing' }
    showScene()
    if (!firstLine) bounceEl.animate([{ transform: 'scale(0.992)' }, { transform: 'scale(1)' }], spring(600, 30))
    firstLine = false
    hideChoices()
    arrowEl.style.display = 'none'
    hintEl.classList.remove('on')
    onLine?.(next)
    startReveal(fill(next.text), next.slow)
  }

  function finishReveal() {
    if (state.phase !== 'revealing') return
    state.phase = 'idle'
    const n = node()
    if (n.choices?.length) renderChoices(n.choices)
    else if (n.input) renderInput(n)
    else {
      if (!hintShown) { hintShown = true; hintEl.classList.add('on') }
      arrowEl.style.display = 'flex'
      arrowEl.animate([{ transform: 'scale(0)', opacity: 0 }, { transform: 'scale(1)', opacity: 1 }], spring(520, 18))
    }
  }

  function advance() {
    if (state.phase === 'revealing') return reveal?.skip()
    if (state.phase !== 'idle' || node().choices?.length || node().input) return
    sfx('next')
    goTo(node().next)
  }

  function choose(i) {
    const choice = state.phase === 'idle' && node().choices?.[i]
    if (!choice) return
    if ('sound' in choice) enableSound(choice.sound)
    sfx('choose')
    goTo(choice.next === undefined ? node().next : choice.next)
  }

  function finish() {
    reveal?.cancel()
    state.phase = 'done'
    arrowEl.style.display = 'none'
    hideChoices()
    sceneShown = false
    scene.animate(
      [{ transform: 'none', opacity: 1 }, { transform: 'translateY(80px)', opacity: 0 }],
      { duration: 250, easing: 'ease-in', fill: 'forwards' },
    )
    onEnd?.()
  }

  function showScene() {
    if (sceneShown) return
    sceneShown = true
    firstLine = true
    scene.style.visibility = 'visible'
    setTimeout(() => sfx('appear', 0.9), 120)
    bubbleEl.animate(
      [{ transform: 'translateY(60px) scale(0.6)', opacity: 0 }, { transform: 'none', opacity: 1 }],
      { ...spring(380, 24), delay: 100, fill: 'both' },
    )
  }

  // reveal
  function startReveal(text, slow = false) {
    reveal?.cancel()
    textEl.innerHTML = ''
    const anims = []
    let delay = 0, letters = 0

    for (const line of text.split('\n')) {
      const p = make('p', '', textEl)
      splitWords(parseEffects(line)).forEach((word, wi) => {
        if (wi > 0) p.append(' ')
        const span = make('span', 'dlg-word', p)
        buildWord(span, word, letters)
        span.dataset.delay = delay
        delay += (STAGGER + pauseAfter(word)) * (slow ? 3 : 1)
        letters += word.length
      })
    }
    fitText()

    const words = [...textEl.querySelectorAll('.dlg-word')]
    for (const w of words) {
      const d = Number(w.dataset.delay) * 1000
      anims.push(
        w.animate([{ transform: 'scale(1.35)' }, { transform: 'scale(1)' }], { duration: DURATION * 1000, delay: d, easing: 'cubic-bezier(.19, 1, .22, 1)', fill: 'both' }),
        w.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 50, delay: d, fill: 'both' }),
        w.animate([{ textShadow: GLOW_OFF }, { textShadow: GLOW_ON, offset: 1 / 6 }, { textShadow: GLOW_OFF }], { duration: 300, delay: d, easing: 'ease-out', fill: 'both' }),
      )
      for (const pic of w.querySelectorAll('.dlg-img, .dlg-icon')) {
        anims.push(pic.animate([{ filter: PIC_GLOW_OFF }, { filter: PIC_GLOW_ON, offset: 1 / 6 }, { filter: PIC_GLOW_OFF }], { duration: 300, delay: d, easing: 'ease-out' }))
      }
    }

    const lastDelay = words.length ? Number(words[words.length - 1].dataset.delay) : -DURATION
    const timer = setTimeout(finishReveal, (lastDelay + DURATION) * 1000)
    reveal = {
      skip() { if (slow) return; clearTimeout(timer); anims.forEach((a) => a.finish()); finishReveal() },
      cancel() { clearTimeout(timer) },
    }
    if (reduced) reveal.skip()
  }

  function buildWord(span, word, offset) {
    word.forEach((c, i) => {
      if (c.img || c.icon) {
        const fx = c.effects.map((e) => `dlg-fx-${e}`).join(' ')
        let el
        if (c.img) {
          el = make('img', `dlg-img ${fx}`, span)
          el.src = c.img
          el.alt = ''
          el.decoding = 'sync'
          el.addEventListener('load', () => { if (state.phase !== 'done') fitText() }, { once: true })
        } else {
          el = make('span', `dlg-icon ${fx}`, span)
          make('i', '', el).style.setProperty('--src', `url("${encodeURI(c.icon)}")`)
          el.setAttribute('aria-hidden', 'true')
        }
        el.style.setProperty('--i', offset + i)
        return
      }
      if (!c.effects.length) return span.append(c.char)
      const letter = make('span', c.effects.map((e) => `dlg-fx-${e}`).join(' '), span)
      letter.style.setProperty('--i', offset + i)
      letter.textContent = c.char
    })
  }

  // fit
  function countLines() {
    let n = 0
    for (const p of textEl.querySelectorAll('p')) {
      n += new Set([...p.querySelectorAll('.dlg-word')].map((s) => Math.round(s.offsetTop))).size
    }
    return n
  }

  function fitText() {
    let size = 40
    while (!compact && size > 32) {
      textEl.style.fontSize = `calc(var(--u) * ${size})`
      if (countLines() <= 2) break
      size--
    }
    textEl.style.fontSize = `calc(var(--u) * ${size})`
  }

  // cards
  function showCard(card) {
    choicesEl.getAnimations().forEach((a) => a.cancel())
    choicesEl.replaceChildren(card)
    card.style.background = choiceColor
    card.addEventListener('click', (e) => e.stopPropagation())
    choicesEl.style.display = 'flex'
    sfx('appear', 1.15, 0.8)
    choicesEl.animate(
      [
        { transform: 'translateY(calc(var(--u) * 40)) scale(0.4) rotate(11.41deg)', opacity: 0 },
        { transform: 'translateY(0) scale(1) rotate(1.41deg)', opacity: 1 },
      ],
      { ...spring(420, 22, 0.9), fill: 'both' },
    )
  }

  function renderChoices(choices) {
    selected = 0
    pressed = null
    const card = make('div', 'dlg-card')
    const nudge = spring(700, 24, 0.6)
    card.setAttribute('role', 'listbox')
    choices.forEach((c, i) => {
      const b = make('button', 'dlg-choice', card)
      b.type = 'button'
      b.setAttribute('role', 'option')
      make('span', 'dlg-hl', b)
      const label = make('span', 'dlg-label', b)
      label.textContent = c.label
      label.style.transition = `transform ${nudge.duration}ms ${nudge.easing}`
      b.animate(
        [{ opacity: 0, transform: 'translateY(calc(var(--u) * 10))' }, { opacity: 1, transform: 'none' }],
        { ...spring(500, 26), delay: i * 40, fill: 'both' },
      )
      b.onpointerenter = () => select(i)
      b.onfocus = () => select(i, true)
      b.onpointerdown = () => { pressed = i; paint() }
      b.onpointerup = () => { pressed = null; paint() }
      b.onclick = () => choose(i)
    })
    card.onpointerleave = () => { active = false; pressed = null; paint() }
    showCard(card)
    paint()
  }

  function renderInput(n) {
    const card = make('form', 'dlg-card dlg-ask')
    const field = make('input', 'dlg-field', card)
    field.type = 'text'
    field.maxLength = 20
    field.autocomplete = 'off'
    field.enterKeyHint = 'done'
    field.placeholder = n.placeholder ?? 'type here'
    field.setAttribute('aria-label', fill(n.text))
    make('button', 'dlg-go', card).textContent = 'ok'
    card.addEventListener('submit', (e) => {
      e.preventDefault()
      if (state.phase !== 'idle' || node() !== n) return
      vars[n.input] = field.value.trim() || 'friend'
      field.blur()
      sfx('choose')
      goTo(n.next)
    })
    showCard(card)
    setTimeout(() => field.focus({ preventScroll: true }), 250)
  }

  function select(i, quiet) {
    if (!quiet && (selected !== i || !active)) sfx('hover', 1, 0.5)
    active = true
    selected = i
    paint()
  }

  function paint() {
    choicesEl.querySelectorAll('.dlg-choice').forEach((b, i) => {
      const on = active && selected === i
      b.setAttribute('aria-selected', String(selected === i))
      b.querySelector('.dlg-hl').style.opacity = on ? 1 : 0
      b.querySelector('.dlg-label').style.setProperty('--nudge', pressed === i ? -6 : on ? 10 : 0)
    })
  }

  function hideChoices() {
    if (choicesEl.style.display !== 'flex') return
    const card = choicesEl.firstChild
    const out = choicesEl.animate(
      [{ transform: 'rotate(1.41deg)', opacity: 1 }, { transform: 'translateY(12px) scale(0.8) rotate(1.41deg)', opacity: 0 }],
      { duration: 140, fill: 'forwards' },
    )
    out.onfinish = () => {
      if (choicesEl.firstChild !== card) return
      choicesEl.style.display = 'none'
      choicesEl.replaceChildren()
    }
  }

  // input
  root.addEventListener('click', (e) => { if (!e.target.closest('.dlg-choices')) advance() })

  addEventListener('keydown', (e) => {
    if (e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey || state.phase === 'done') return
    if (e.target.closest?.('input, textarea, select, [contenteditable]')) return
    if (e.target.closest?.('button') && !root.contains(e.target)) return
    const choices = state.phase === 'idle' ? node().choices ?? [] : []
    if ((e.key === 'ArrowDown' || e.key === 'ArrowUp') && choices.length) {
      e.preventDefault()
      select((selected + (e.key === 'ArrowDown' ? 1 : -1) + choices.length) % choices.length)
    } else if (/^[1-9]$/.test(e.key) && choices.length) {
      choose(Number(e.key) - 1)
    } else if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault()
      choices.length ? choose(selected) : advance()
    }
  })

  addEventListener('pointerdown', () => { if (soundOn) unlockAudio() })

  fitUnit()
  measureBubble()
  if (!askAudio) enableSound(startSound)
  fontReady().then(() => {
    fitUnit()
    goTo(askAudio ? '__audio' : list[0]?.id)
  })

  return { sfx }
}
