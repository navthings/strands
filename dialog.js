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
.dlg-cell { grid-column: 1; grid-row: 1; transform-origin: 50% 60%; }
.dlg-ghost { opacity: 0; }
.dlg-arrow { position: absolute; right: calc(var(--u) * 50); bottom: calc(var(--u) * 29.6); width: calc(var(--u) * 23); height: calc(var(--u) * 32.45); display: none; align-items: center; justify-content: center; }
.dlg-arrow path { fill: var(--dlg-accent, #fff); }
.dlg-arrow svg { flex: none; overflow: visible; width: calc(var(--u) * 31.93); height: calc(var(--u) * 22.25); transform: rotate(-88.64deg); animation: dlg-nudge 0.8s ease-in-out 0.3s infinite; }
@keyframes dlg-nudge { 0%, 100% { transform: translateX(0) rotate(-88.64deg); } 50% { transform: translateX(3px) rotate(-88.64deg); } }
.dlg-choices { position: absolute; right: calc(var(--u) * 63.6); bottom: calc(var(--u) * 173.3); display: none; align-items: center; justify-content: center; z-index: 2; }
.dlg-card { display: flex; flex-direction: column; align-items: flex-start; overflow: hidden; width: max-content; min-width: calc(var(--u) * 285); max-width: calc(var(--u) * 600); border-radius: calc(var(--u) * 16); transform-origin: 0% 100%; }
.dlg-choice { appearance: none; border: 0; margin: 0; background: none; font: inherit; cursor: pointer; position: relative; display: flex; width: 100%; align-items: center; text-align: left; padding: calc(var(--u) * 15) calc(var(--u) * 33); font-size: calc(var(--u) * 28); line-height: 1.2; color: var(--dlg-text, #fff); outline: none; word-break: break-word; border-bottom: max(1px, calc(var(--u) * 1)) dashed color-mix(in srgb, var(--dlg-text, #fff) 50%, transparent); }
.dlg-choice:last-child { border-bottom: none; }
.dlg-hl { position: absolute; inset: 0; pointer-events: none; opacity: 0; background: linear-gradient(to right, color-mix(in srgb, var(--dlg-hl, #fff) 30%, transparent), transparent); transition: opacity 0.18s ease-out; }
.dlg-label { position: relative; transform: translateX(calc(var(--u) * var(--nudge, 0))); }
.dlg-hint { position: absolute; right: calc(var(--u) * 60); bottom: calc(100% + var(--u) * 18); font-size: 15px; color: var(--dlg-hint, rgba(0, 0, 0, 0.4)); white-space: nowrap; pointer-events: none; opacity: 0; transition: opacity 0.4s; }
.dlg-hint.on { opacity: 1; }
.dlg.is-compact .dlg-hint { right: 8px; bottom: calc(100% + 10px); font-size: 13px; }
.dlg-replay { position: absolute; inset: 0; display: none; align-items: center; justify-content: center; color: #afafaf; font-size: 18px; }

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
.dlg-fx-underline { text-decoration: underline; text-decoration-color: var(--dlg-hl, currentColor); text-decoration-thickness: 0.08em; text-underline-offset: 0.15em; }
.dlg-fx-count { font-variant-numeric: tabular-nums; }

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
<div class="dlg-replay"></div>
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
function toNodes(lines) {
  const items = lines.map((line, i) => {
    const l = typeof line === 'string' ? { text: line } : line
    return { ...l, id: l.id ?? `line-${i}` }
  })
  const target = (go) => (go === 'end' ? END : go)
  return items.map((l, i) => ({
    id: l.id,
    text: l.text ?? '',
    next: l.end ? END : l.next !== undefined ? target(l.next) : items[i + 1]?.id ?? END,
    choices: l.choices && Object.entries(l.choices).map(([label, go]) => ({ label, next: target(go) })),
  }))
}

// effects
const FX = { wobble: 'dlg-fx-wobble', shake: 'dlg-fx-shake', count: 'dlg-fx-count', arrow: 'dlg-fx-arrow', underline: 'dlg-fx-underline' }
const TAG = /\[(\/?)([a-z]+)\]/gi

function parseEffects(line) {
  const runs = []
  const active = []
  let last = 0
  for (const match of line.matchAll(TAG)) {
    const [raw, closing, name] = match
    if (!(name in FX)) continue
    if (match.index > last) runs.push({ text: line.slice(last, match.index), effects: [...active] })
    last = match.index + raw.length
    if (closing) {
      const i = active.lastIndexOf(name)
      if (i >= 0) active.splice(i, 1)
    } else active.push(name)
  }
  if (last < line.length) runs.push({ text: line.slice(last), effects: [...active] })
  return runs
}

function splitWords(runs) {
  const words = []
  let current = null
  for (const run of runs) {
    for (const char of run.text) {
      if (/\s/.test(char)) { current = null; continue }
      if (!current) { current = { chars: [] }; words.push(current) }
      current.chars.push({ char, effects: run.effects })
    }
  }
  return words
}

function parseCount(text) {
  const m = /^(\D*?)(\d+(?:\.(\d+))?)(.*)$/.exec(text)
  if (!m) return null
  const [, prefix, number, fraction = '', suffix] = m
  return { prefix, value: Number(number), decimals: fraction.length, suffix }
}

function segment(word) {
  const out = []
  word.chars.forEach((c, index) => {
    const last = out[out.length - 1]
    if (!c.effects.includes('count')) out.push({ kind: 'char', char: c.char, effects: c.effects, index })
    else if (last?.kind === 'count' && last.effects.join() === c.effects.join()) last.text += c.char
    else out.push({ kind: 'count', text: c.char, effects: c.effects, index })
  })
  return out
}

const DURATION = 0.4
const STAGGER = 0.12
const COUNT_DURATION = 0.9
const GLOW_ON = '0 0 0.18em rgba(255, 255, 255, 0.55)'
const GLOW_OFF = '0 0 0em rgba(255, 255, 255, 0)'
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

const wordText = (w) => w.chars.map((c) => c.char).join('')
const isBurst = (w) => !/[\p{L}\p{N}]/u.test(wordText(w))
const hasCount = (w) => w.chars.some((c) => c.effects.includes('count'))
const plain = (w) => w.chars.every((c) => c.effects.length === 0)

function pauseAfter(w) {
  const t = wordText(w).replace(/["')\]»]+$/, '')
  if (/(\.{3}|…|[.!?])$/.test(t)) return 0.38
  if (/[,;:]$/.test(t)) return 0.18
  return 0
}
const stepAfter = (w) => (isBurst(w) ? 0.04 : STAGGER + pauseAfter(w))

// wobble
const W = 1200, H = 295, PAD = 30, SEED = 7, WOBBLE = 19, SMOOTH = 6, CORNER = 45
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

function buildWobblePath(time, w = W - 2 * PAD, h = H - 2 * PAD) {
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
  if (!Ctx) return null
  audio ??= new Ctx()
  if (audio.state === 'suspended') audio.resume()
  return audio
}

async function loadSound(url) {
  if (!url || buffers.has(url) || !audio) return
  buffers.set(url, null)
  try {
    const res = await fetch(url)
    if (!res.ok) throw new Error(`http ${res.status}`)
    buffers.set(url, await audio.decodeAudioData(await res.arrayBuffer()))
  } catch (err) {
    console.warn(`dialog: couldn't load ${url}, using the built-in blip`, err)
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

function blip(freq, len, vol) {
  const t = audio.currentTime
  const osc = audio.createOscillator()
  const gain = audio.createGain()
  osc.type = 'triangle'
  osc.frequency.setValueAtTime(freq, t)
  osc.frequency.exponentialRampToValueAtTime(freq * 0.85, t + len)
  gain.gain.setValueAtTime(0, t)
  gain.gain.linearRampToValueAtTime(vol, t + 0.006)
  gain.gain.exponentialRampToValueAtTime(0.0001, t + len)
  osc.connect(gain).connect(audio.destination)
  osc.start(t)
  osc.stop(t + len + 0.02)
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
    speed = 1,
    loop = true,
    replayText = 'click to play again',
    sound = true,
    askAudio = true,
    sounds = {},
    pitch = 520,
    volume = 1,
    hint = true,
    onAudio,
    onEnd,
  } = settings

  injectStyles()
  if (getComputedStyle(container).position === 'static') container.style.position = 'relative'
  const root = make('div', 'dlg', container)
  root.innerHTML = TEMPLATE
  const q = (s) => root.querySelector(s)
  const scene = q('.dlg-scene'), bubbleEl = q('.dlg-bubble'), bounceEl = q('.dlg-bounce')
  const svg = q('.dlg-shape'), shapeEl = q('.dlg-shape path'), textEl = q('.dlg-text')
  const arrowEl = q('.dlg-arrow'), choicesEl = q('.dlg-choices'), replayEl = q('.dlg-replay'), hintEl = q('.dlg-hint')
  shapeEl.setAttribute('fill', bubbleColor)
  root.style.setProperty('--dlg-text', textColor)
  root.style.setProperty('--dlg-accent', accent)
  root.style.setProperty('--dlg-hl', highlight)
  if (settings.hintColor) root.style.setProperty('--dlg-hint', settings.hintColor)
  replayEl.textContent = loop ? replayText : ''
  hintEl.textContent = matchMedia('(pointer: coarse)').matches ? 'tap to continue' : 'click or press space'
  let soundOn = sound && !askAudio
  let hintShown = !hint

  function enableSound(on) {
    soundOn = on
    onAudio?.(on)
    if (!on) return
    unlockAudio()
    Object.values(sounds).forEach(loadSound)
  }

  // sfx
  function sfx(kind) {
    if (!soundOn || !audio || audio.state !== 'running') return
    const buffer = buffers.get(sounds[kind])
    if (buffer) return playBuffer(buffer, 1, volume)
    blip({ next: pitch * 0.75, choose: pitch * 1.5 }[kind], 0.045, 0.04 * volume)
  }

  const AUDIO_NODE = {
    id: '__audio',
    text: 'audio?',
    choices: [
      { label: 'on', next: undefined, action: () => enableSound(true) },
      { label: 'off', next: undefined, action: () => enableSound(false) },
    ],
  }

  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches
  let nodes = new Map(toNodes(lines).map((n) => [n.id, n]))
  let first = toNodes(lines)[0]?.id
  AUDIO_NODE.next = first
  nodes.set('__audio', AUDIO_NODE)
  let state = { nodeId: null, phase: 'done' }
  let reveal = null, sceneShown = false, firstLine = true
  let selected = 0, active = false, pressed = null
  let compact = false, inner = null, wobbleTime = 0, destroyed = false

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
    if (!compact) {
      inner = null
      svg.setAttribute('viewBox', `0 0 ${W} ${H}`)
    } else {
      inner = { w: bounceEl.offsetWidth / 0.4, h: bounceEl.offsetHeight / 0.4 }
      svg.setAttribute('viewBox', `0 0 ${inner.w + 2 * PAD} ${inner.h + 2 * PAD}`)
    }
    drawShape()
  }

  const drawShape = () => shapeEl.setAttribute('d', inner ? buildWobblePath(wobbleTime * 0.15, inner.w, inner.h) : buildWobblePath(wobbleTime * 0.15))

  let raf = 0
  if (!reduced) {
    let start = null, last = 0
    const tick = (now) => {
      if (destroyed) return
      start ??= now
      const t = now - start
      if (t - last >= 1000 / 30) { last = t; wobbleTime = t / 1000; drawShape() }
      raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
  }

  let pendingResize = 0
  const ro = new ResizeObserver(() => {
    cancelAnimationFrame(pendingResize)
    pendingResize = requestAnimationFrame(() => { fitUnit(); measureBubble() })
  })
  ro.observe(root)
  ro.observe(bounceEl)

  const node = () => nodes.get(state.nodeId)

  function goTo(id) {
    if (id === END || id === undefined) return finish()
    const next = nodes.get(id)
    if (!next) throw new Error(`dialog: no line with id "${id}"`)
    state = { nodeId: id, phase: next.text ? 'revealing' : 'idle' }
    showScene()
    if (!firstLine) bounceEl.animate([{ transform: 'scale(0.992)' }, { transform: 'scale(1)' }], spring(600, 30))
    firstLine = false
    hideChoices()
    arrowEl.style.display = 'none'
    hintEl.classList.remove('on')
    startReveal(next.text)
  }

  function finishReveal() {
    if (state.phase !== 'revealing') return
    state.phase = 'idle'
    const n = node()
    if (n.choices?.length) renderChoices(n.choices)
    else {
      if (!hintShown) { hintShown = true; hintEl.classList.add('on') }
      arrowEl.style.display = 'flex'
      arrowEl.animate([{ transform: 'scale(0)', opacity: 0 }, { transform: 'scale(1)', opacity: 1 }], spring(520, 18))
    }
  }

  // advance
  function advance() {
    if (state.phase === 'revealing') { reveal?.skip(); return }
    if (state.phase !== 'idle' || node().choices?.length) return
    sfx('next')
    goTo(node().next)
  }

  function choose(i) {
    if (state.phase !== 'idle') return
    const choice = node().choices?.[i]
    if (!choice) return
    choice.action?.()
    sfx('choose')
    goTo(choice.next === undefined ? node().next : choice.next)
  }

  function restart() {
    goTo(first)
  }

  function finish() {
    reveal?.cancel()
    state.phase = 'done'
    arrowEl.style.display = 'none'
    hideChoices()
    if (sceneShown) {
      sceneShown = false
      const out = scene.animate(
        [{ transform: 'none', opacity: 1 }, { transform: 'translateY(80px)', opacity: 0 }],
        { duration: 250, easing: 'ease-in', fill: 'forwards' },
      )
      out.onfinish = () => { if (!sceneShown) scene.style.visibility = 'hidden' }
    }
    if (loop) {
      replayEl.style.display = 'flex'
      replayEl.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 400, delay: 300, fill: 'both' })
    }
    onEnd?.()
  }

  function showScene() {
    replayEl.style.display = 'none'
    if (sceneShown) return
    sceneShown = true
    firstLine = true
    scene.getAnimations().forEach((a) => a.cancel())
    scene.style.visibility = 'visible'
    bubbleEl.animate(
      [{ transform: 'translateY(60px) scale(0.6)', opacity: 0 }, { transform: 'none', opacity: 1 }],
      { ...spring(380, 24), delay: 100, fill: 'both' },
    )
  }

  function startReveal(text) {
    reveal?.cancel()
    textEl.innerHTML = ''
    const anims = [], counters = []
    let delay = 0, letters = 0, last = 0, countEnd = 0, any = false

    for (const line of text.split('\n')) {
      const p = make('p', '', textEl)
      splitWords(parseEffects(line)).forEach((word, wi) => {
        any = true
        if (wi > 0) p.append(' ')
        const span = make('span', 'dlg-word', p)
        buildWord(span, word, letters, delay, counters)
        span.dataset.delay = delay
        last = delay
        if (hasCount(word)) countEnd = Math.max(countEnd, delay + COUNT_DURATION)
        delay += stepAfter(word) / speed
        letters += word.chars.length
      })
    }
    fitText()

    for (const w of textEl.querySelectorAll('.dlg-word')) {
      const d = Number(w.dataset.delay) * 1000
      anims.push(
        w.animate([{ transform: 'scale(1.35)' }, { transform: 'scale(1)' }], { duration: DURATION * 1000, delay: d, easing: 'cubic-bezier(.19, 1, .22, 1)', fill: 'both' }),
        w.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 50, delay: d, fill: 'both' }),
        w.animate([{ textShadow: GLOW_OFF }, { textShadow: GLOW_ON, offset: 1 / 6 }, { textShadow: GLOW_OFF }], { duration: 300, delay: d, easing: 'ease-out', fill: 'both' }),
      )
    }
    counters.forEach((c) => c.start())

    const total = any ? Math.max(last + DURATION, countEnd) * 1000 : 0
    const timer = setTimeout(complete, total)
    function complete() { clearTimeout(timer); finishReveal() }
    reveal = {
      skip() { anims.forEach((a) => a.finish()); counters.forEach((c) => c.skip()); complete() },
      cancel() { clearTimeout(timer); counters.forEach((c) => c.skip()) },
    }
    if (reduced) reveal.skip()
  }

  function buildWord(span, word, offset, delay, counters) {
    if (plain(word)) { span.textContent = wordText(word); return }
    for (const seg of segment(word)) {
      const cls = seg.effects.map((e) => FX[e]).join(' ')
      if (seg.kind === 'count') {
        const c = makeCounter(seg.text, cls, offset + seg.index, delay)
        span.appendChild(c.el)
        counters.push(c)
      } else if (seg.effects.length) {
        const letter = make('span', cls, span)
        letter.style.setProperty('--i', offset + seg.index)
        letter.textContent = seg.char
      } else span.append(seg.char)
    }
  }

  function makeCounter(text, cls, i, delay) {
    const spec = parseCount(text)
    const wrap = make('span', cls)
    wrap.style.cssText = `--i: ${i}; display: inline-grid`
    if (!spec) { wrap.textContent = text; return { el: wrap, start() {}, skip() {} } }
    make('span', 'dlg-cell dlg-ghost', wrap).textContent = text
    const live = make('span', 'dlg-cell', wrap)
    live.setAttribute('aria-hidden', 'true')
    live.style.textAlign = spec.prefix ? 'left' : 'right'
    const show = (v) => (live.textContent = spec.prefix + v.toFixed(spec.decimals) + spec.suffix)
    show(0)
    let id = 0, stopped = false
    return {
      el: wrap,
      start() {
        const begin = performance.now() + delay * 1000
        const tick = (now) => {
          if (stopped) return
          const t = Math.min(1, Math.max(0, (now - begin) / (COUNT_DURATION * 1000)))
          show(spec.value * (1 - Math.pow(1 - t, 4)))
          if (t < 1) id = requestAnimationFrame(tick)
          else {
            stopped = true
            live.animate([{ transform: 'scale(1.2)' }, { transform: 'scale(1)' }], spring(600, 16))
          }
        }
        id = requestAnimationFrame(tick)
      },
      skip() {
        if (stopped) return
        stopped = true
        cancelAnimationFrame(id)
        show(spec.value)
      },
    }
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
    while (!compact) {
      textEl.style.fontSize = `calc(var(--u) * ${size})`
      if (countLines() <= 2) break
      if (size <= 32) { size = 40; break }
      size = Math.max(size - 1, 32)
    }
    textEl.style.fontSize = `calc(var(--u) * ${size})`
  }

  function renderChoices(list) {
    choicesEl.getAnimations().forEach((a) => a.cancel())
    choicesEl.innerHTML = ''
    selected = 0
    pressed = null
    const card = make('div', 'dlg-card', choicesEl)
    const nudge = spring(700, 24, 0.6)
    card.style.background = choiceColor
    card.setAttribute('role', 'listbox')
    list.forEach((c, i) => {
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
      b.onpointerenter = () => { active = true; selected = i; paint() }
      b.onfocus = () => { active = true; selected = i; paint() }
      b.onpointerdown = () => { pressed = i; paint() }
      b.onpointerup = () => { pressed = null; paint() }
      b.onclick = (e) => { e.stopPropagation(); choose(i) }
    })
    card.onpointerleave = () => { active = false; pressed = null; paint() }
    choicesEl.style.display = 'flex'
    choicesEl.animate(
      [
        { transform: 'translateY(calc(var(--u) * 40)) scale(0.4) rotate(11.41deg)', opacity: 0 },
        { transform: 'translateY(0) scale(1) rotate(1.41deg)', opacity: 1 },
      ],
      { ...spring(420, 22, 0.9), fill: 'both' },
    )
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
      choicesEl.innerHTML = ''
    }
  }

  function onClick(e) {
    if (e.target.closest('.dlg-choices')) return
    if (state.phase === 'done') { if (loop) restart() } else advance()
  }

  function onKey(e) {
    if (e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey) return
    if (e.target.closest?.('input, textarea, select, [contenteditable]')) return
    if (e.target.closest?.('button') && !root.contains(e.target)) return
    if (state.phase === 'done') return
    const choices = state.phase === 'idle' ? node().choices ?? [] : []
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      if (!choices.length) return
      e.preventDefault()
      active = true
      selected = (selected + (e.key === 'ArrowDown' ? 1 : -1) + choices.length) % choices.length
      paint()
      return
    }
    if (/^[1-9]$/.test(e.key) && choices.length) {
      const i = Number(e.key) - 1
      if (i < choices.length) choose(i)
      return
    }
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault()
      if (choices.length) choose(selected)
      else advance()
    }
  }

  root.addEventListener('click', onClick)
  addEventListener('keydown', onKey)
  fitUnit()
  measureBubble()
  // unlock
  const unlock = () => { if (soundOn) unlockAudio() }
  addEventListener('pointerdown', unlock)
  addEventListener('keydown', unlock)

  fontReady().then(() => {
    if (destroyed) return
    fitUnit()
    goTo(askAudio && sound ? '__audio' : first)
  })

  return {
    next: advance,
    restart,
    setSound: enableSound,
    jump: (id) => goTo(id),
    say(text) {
      const back = state.phase === 'done' ? END : state.nodeId
      nodes.set('__say', { id: '__say', text, next: back })
      goTo('__say')
    },
    setLines(newLines) {
      const list = toNodes(newLines)
      nodes = new Map(list.map((n) => [n.id, n]))
      first = list[0]?.id
      AUDIO_NODE.next = first
      nodes.set('__audio', AUDIO_NODE)
      restart()
    },
    destroy() {
      destroyed = true
      reveal?.cancel()
      cancelAnimationFrame(raf)
      ro.disconnect()
      removeEventListener('keydown', onKey)
      removeEventListener('pointerdown', unlock)
      removeEventListener('keydown', unlock)
      root.remove()
    },
  }
}
