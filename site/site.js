// The page's Kalends. It behaves like the app, with the visitor's own clock and made-up events, and keeps nothing.
import { day, gap, moment, parts, read, wall } from './quickadd.js'

const $ = id => document.getElementById(id)
const el = (tag, props = {}, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids.filter(k => k != null)); return e }
const use = name => { const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), u = document.createElementNS('http://www.w3.org/2000/svg', 'use'); u.setAttribute('href', '#' + name); s.append(u); s.setAttribute('aria-hidden', 'true'); return s }
const root = document.documentElement, kal = $('kal')

// Colors from Sources/Theme.swift. `page` is the flat color the page puts on to match, and `on` is its text.
const themes = {
  red: { page: '#dc2f26', on: '#fff', head: ['#a32626', '#8e2020'], num: ['#56706e', '#a9c4c0'], today: ['#c4161c', '#ff5a4d'], pick: ['#f3c65b', '#d9982c', '#e6af44'], edge: '#5e3d0a', pickNum: '#3a3226', pickToday: '#a3100d' },
  midnight: { page: '#2b48a6', on: '#fff', head: ['#24386b', '#172449'], num: ['#4a5878', '#afbedd'], today: ['#2451c7', '#86aaff'], pick: ['#e6ecf8', '#b4c3e0', '#b4c3e0'], edge: '#2b3a5e', pickNum: '#26304a', pickToday: '#1c3fa8', side: ['#1a2136', '#212a44', '#3a4668'] },
  forest: { page: '#23744a', on: '#fff', head: ['#2f6b45', '#214e32'], num: ['#4f6a55', '#aacbb1'], today: ['#b04a12', '#ff9a5c'], pick: ['#dcd48a', '#b3a64a', '#c8bd6a'], edge: '#4a4415', pickNum: '#33341c', pickToday: '#85340a', side: ['#1d2820', '#25332a', '#40523f'] },
  ocean: { page: '#0c7584', on: '#fff', head: ['#14707c', '#0e525c'], num: ['#42686e', '#9fcdd3'], today: ['#c43d2b', '#ff8674'], pick: ['#ffb59b', '#f08567', '#f89d81'], edge: '#7a2e1b', pickNum: '#40221a', pickToday: '#8a170a', side: ['#16272b', '#1d3338', '#365158'] },
  grape: { page: '#7a3db0', on: '#fff', head: ['#69398c', '#4c2769'], num: ['#6a5a78', '#c9b6db'], today: ['#b01c74', '#ff7cc4'], pick: ['#f9c6e4', '#e08fc0', '#ecaad2'], edge: '#6b2450', pickNum: '#40203a', pickToday: '#8c0f58', side: ['#261d2e', '#31263b', '#50405f'] },
  graphite: { page: '#4a4d50', on: '#fff', head: ['#555759', '#3b3d3f'], num: ['#5c5e60', '#c4c6c8'], today: ['#0a62d0', '#6cb0ff'], pick: ['#eff0f1', '#bfc2c5', '#bfc2c5'], edge: '#3f4244', pickNum: '#2b2d2f', pickToday: '#0a4da6' },
  paper: { page: '#f0e4c9', on: '#3d3122', head: ['#f3ead6', '#e4d7bb'], headDark: ['#54463a', '#3d3229'], headText: '#4b3b28', num: ['#5b4d3c', '#d8cbb2'], today: ['#be2b22', '#ff7a68'], pick: ['#f4b7a8', '#e08c79', '#eaa290'], edge: '#8c2e20', pickNum: '#43231c', pickToday: '#86120a', side: ['#fbf5e7', '#f0e6d0', '#cdbe9f'], sideDark: ['#29231d', '#352d25', '#54483b'], sideText: ['#3d3122', '#7a6a50'], cells: ['#fffcf4', '#8a7a5e', '#e9e1cf', '#bfb297', '#fffcf4', '#efe6d2', '#7a6b53'] },
}
const names = Object.keys(themes)

const home = (() => { const z = Intl.DateTimeFormat().resolvedOptions().timeZone; return z && z !== 'Etc/Unknown' ? z : 'UTC' })()
const american = /^America\/(?!Argentina)|^Pacific\/Honolulu/.test(home) && /-US\b/i.test(navigator.language)
const others = [{ name: 'UTC', zone: 'UTC' }, { name: 'London', zone: 'Europe/London' }, { name: 'Munich', zone: 'Europe/Berlin' }, { name: 'New York', zone: 'America/New_York' }]
const cities = (home.includes('/') && !home.startsWith('Etc/') && !others.some(c => c.zone === home) ? [{ name: home.split('/').pop().replaceAll('_', ' '), zone: home }] : []).concat(others)
const first = /-(US|CA|MX|BR|JP|IL|TH|IN)\b/i.test(navigator.language) ? 0 : 1

const utc = (n, options) => new Intl.DateTimeFormat('en-US', { timeZone: 'UTC', ...options }).format(n * 864e5)
const clock = (t, zone = home) => new Intl.DateTimeFormat('en-US', { timeZone: zone, hour: 'numeric', minute: '2-digit' }).format(t)
const weekdayIn = (t, zone) => new Intl.DateTimeFormat('en-US', { timeZone: zone, weekday: 'short' }).format(t)

let today = wall(Date.now(), home).day
const view = { selected: today, anchor: today, compact: false, theme: 'red', dark: true, pinned: false, adding: false, typed: '', closed: false, icon: 'modern' }
const narrow = matchMedia('(max-width: 779px)')

// MARK: Made-up events

const C = { home: '#d936f2', work: '#34b856', fun: '#ffd60a', me: '#2f8cff' }
const soon = () => { const t = Math.ceil((Date.now() + 6e5) / 18e5) * 18e5; return wall(t, home).day === today ? t : moment(today, 1410, home) }
const at = (n, minutes, title, color, more) => ({ day: n, start: moment(n, minutes, home), title, color, ...more })
const events = [
  { day: today, start: soon(), title: 'Call with Luca', color: C.work, join: true },
  at(today, 1200, 'Dinner with your favorite person', C.fun),
  at(today - 1, 420, 'Gym', C.me), at(today - 3, 420, 'Gym (really this time)', C.me), at(today - 6, 420, 'Gym', C.me),
  at(today + 1, 600, 'Laundry. It’s time', C.me), at(today + 2, 570, 'Design review', C.work, { join: true }), at(today + 2, 1170, 'Trivia night', C.fun),
  at(today + 4, 660, 'Dentist. Be brave', C.home), at(today + 5, 900, 'Coffee with Ana', C.fun),
  { day: today + 8, title: 'Mom’s birthday', color: C.home }, at(today + 9, 540, 'Apologize to Mom', C.home),
  at(today + 12, 495, 'Flight to Munich', C.fun), at(today + 12, 1140, 'Pretzel the size of my head', C.fun), at(today + 15, 600, 'Standup', C.work, { join: true }), at(today + 15, 840, 'Ship it', C.work), at(today + 15, 1080, 'Celebrate shipping it', C.fun),
  at(today + 20, 1200, 'Concert', C.fun), at(today - 10, 780, 'Lunch in London', C.fun),
]
/** Days that come every year or month. */
function yearly(n) {
  const { m, d } = parts(n), list = []
  if (d === 1) list.push(m === 1 ? 'New Year’s Day' : 'Rent’s due')
  const said = { '2-14': 'Flowers. Don’t forget', '3-15': 'Beware', '4-1': 'Trust nobody', '5-4': 'May the 4th', '10-31': 'Halloween', '12-31': 'Buy a new calendar? No need' }[`${m}-${d}`]
  if (said) list.push(said)
  return list.map(title => ({ day: n, title, color: C.home }))
}
const on = n => [...yearly(n), ...events.filter(e => e.day === n).sort((a, b) => (a.start ?? 0) - (b.start ?? 0))]
const ink = hex => { const [r, g, b] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255); return .299 * r + .587 * g + .114 * b > .6 ? '#000' : '#fff' }

// MARK: Weather, from the same place the app gets it. Without it the clocks still run.

const sky = {}
const kind = (code, light) => code < 2 ? (light ? 'sun' : 'moon') : code >= 95 ? 'storm' : (code >= 71 && code <= 77) || code === 85 || code === 86 ? 'snow' : code >= 51 && code <= 82 ? 'rain' : 'cloud'
async function weather() {
  try {
    const places = await (await fetch('zones.json')).json(), have = cities.filter(c => places[c.zone])
    const list = i => have.map(c => places[c.zone][i]).join(',')
    const reply = await fetch(`/weather?latitude=${list(0)}&longitude=${list(1)}&current=temperature_2m,weather_code,is_day`)
    if (!reply.ok) return
    ;[await reply.json()].flat().forEach((r, i) => { sky[have[i].zone] = { c: r.current.temperature_2m, kind: kind(r.current.weather_code, r.current.is_day === 1) } })
    tick()
  } catch {}
}
const degrees = c => { const v = Math.round(american ? c * 9 / 5 + 32 : c); return (v < 0 ? '−' : '') + Math.abs(v) + '°' }

// MARK: Clocks

function reading(city, now = Date.now()) {
  const there = wall(now, city.zone), here = wall(now, home), then = gap(moment(view.selected, 720, home), city.zone, home), g = gap(now, city.zone, home), w = parts(there.day).w
  return { time: clock(now, city.zone), day: there.day !== here.day ? weekdayIn(now, city.zone) : '', gap: g, then: view.selected !== today && then !== g ? then : '', awake: city.zone === 'UTC' || (there.minutes >= 480 && there.minutes < 1080 && w > 0 && w < 6), hour: there.minutes / 60, weekend: w === 0 || w === 6 }
}
const skyOf = city => { const s = sky[city.zone]; return s ? el('span', { className: 'sky' }, use(s.kind), degrees(s.c)) : el('span', { className: 'sky' }) }
function clocks() {
  return el('div', { className: 'clocks' }, ...cities.map(city => {
    const r = reading(city)
    return el('div', { className: 'city' + (r.awake ? '' : ' off') },
      el('span', { className: 'name' }, city.name), el('small', {}, r.day), el('span', { className: 'time' }, r.time), el('small', { className: 'apart' }, r.gap), skyOf(city),
      r.then ? el('small', { className: 'then' }, `${r.then} on ${utc(view.selected, { month: 'short', day: 'numeric' })}`) : null)
  }))
}
function mood(r, city) {
  if (city.zone === 'UTC') return 'Never sleeps'
  if (r.hour < 7 || r.hour >= 23) return 'Asleep. Don’t you dare'
  if (r.weekend) return 'It’s the weekend there'
  return r.awake ? 'At work. Call away' : r.hour < 8 ? 'Making coffee' : 'Off the clock'
}
function bigClocks() {
  $('cities').replaceChildren(...cities.map(city => {
    const r = reading(city)
    return el('li', { className: r.awake ? '' : 'off' }, el('b', {}, city.name), el('span', { className: 'when' }, r.time.replace(/\s?[AP]M/, ''), el('small', {}, r.time.slice(-2))), el('span', { className: 'apart' }, r.gap === 'same' ? 'Same time as you' : r.gap + (r.day ? `, ${r.day}` : ''), r.then ? el('em', {}, `${r.then} on ${utc(view.selected, { month: 'short', day: 'numeric' })}`) : null), el('span', { className: 'mood' }, skyOf(city), mood(r, city)))
  }))
}
/** The next day a clock in the list moves against this one. */
const change = (() => {
  for (let n = today + 1; n < today + 370; n++) for (const city of cities) {
    const then = gap(moment(n, 720, home), city.zone, home)
    if (then !== gap(Date.now(), city.zone, home)) return { n, city }
  }
})()

// MARK: The calendar

const weekStart = n => n - (parts(n).w - first + 7) % 7
const shownCompact = () => view.compact || (narrow.matches && root.classList.contains('float'))
function days() {
  const a = parts(view.anchor)
  return shownCompact() ? [...Array(14)].map((_, i) => weekStart(view.anchor) + i) : [...Array(42)].map((_, i) => weekStart(day(a.y, a.m, 1)) + i)
}
const isoWeek = week => { const t = week.find(n => parts(n).w === 4); return Math.floor((t - day(parts(t).y, 1, 1)) / 7) + 1 }

function move(months) {
  const p = parts(view.selected), last = parts(day(p.y, p.m + months + 1, 0)).d
  view.selected = view.anchor = day(p.y, p.m + months, Math.min(p.d, last)); draw()
}
function choose(n) {
  view.selected = n
  const a = parts(view.anchor), b = parts(n)
  if (shownCompact() ? !days().includes(n) : a.y !== b.y || a.m !== b.m) view.anchor = n
  draw()
}
const button = (name, symbol, label, act, props = {}) => el('button', { type: 'button', className: 'b ' + name, title: label, ariaLabel: label, onclick: act, ...props }, use(symbol))

function month() {
  const list = days(), small = shownCompact(), title = parts(small ? view.selected : view.anchor)
  const grid = el('div', { className: 'grid' })
  for (let w = 0; w < list.length; w += 7) {
    const week = list.slice(w, w + 7)
    grid.append(el('span', { className: 'wk' }, String(isoWeek(week))))
    for (const n of week) {
      const p = parts(n), has = on(n), colors = [...new Set(has.map(e => e.color))].slice(0, 4)
      const b = el('button', { type: 'button', className: ['day', p.m !== title.m && 'out', n === today && 'today', n === view.selected && 'on'].filter(Boolean).join(' '), tabIndex: n === view.selected ? 0 : -1, ariaLabel: utc(n, { dateStyle: 'full' }) + (has.length ? `, ${has.length} ${has.length === 1 ? 'event' : 'events'}` : ''), ariaPressed: String(n === view.selected) }, el('span', {}, String(p.d)))
      if (colors.length) b.append(el('i', {}, ...colors.map(c => { const u = el('u'); u.style.background = c; return u })))
      b.dataset.day = n
      grid.append(b)
    }
  }
  return el('div', { className: 'month-view' },
    el('div', { className: 'head' },
      el('div', { className: 'top' },
        button('year', 'left2', 'Previous year', () => move(-12)), button('', 'left', 'Previous month', () => move(-1)),
        el('strong', {}, utc(day(title.y, title.m, 1), { month: 'long', year: 'numeric' })),
        button('', 'right', 'Next month', () => move(1)), button('year', 'right2', 'Next year', () => move(12)),
        button('fold', 'fold', view.compact ? 'Full view' : 'Two weeks', () => { view.compact = !view.compact; view.anchor = view.selected; draw() })),
      el('div', { className: 'names' }, el('span'), ...[...Array(7)].map((_, i) => el('span', {}, utc(weekStart(today) + i, { weekday: 'short' }))))),
    grid)
}
const monthFirst = new Intl.DateTimeFormat(navigator.language, { month: 'numeric', day: 'numeric' }).formatToParts(0).find(p => p.type === 'month' || p.type === 'day').type === 'month'
const understand = (text, chosen = view.selected) => read(text, { chosen, now: Date.now(), cities, home, first, monthFirst })
function when(d) {
  const long = { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' }
  if (d.day != null) return [`${utc(d.day, long)}, all day`]
  return [`${utc(wall(d.start, home).day, long)}, ${clock(d.start)} to ${clock(d.end)}`, d.city ? `${clock(d.start, d.city.zone)} ${weekdayIn(d.start, d.city.zone)} in ${d.city.name}` : null].filter(Boolean)
}
function preview(text, box) {
  const d = understand(text)
  box.replaceChildren(...(d ? [el('b', {}, d.title), ...when(d).map(t => el('small', {}, t)), el('div', { className: 'go' }, el('span', {}, el('u'), 'Home'), el('button', { type: 'submit' }, 'Add Event'))] : []))
}
function save(text, chosen) {
  const d = understand(text, chosen)
  if (!d) return false
  const n = d.day ?? wall(d.start, home).day
  events.push({ day: n, start: d.start, title: d.title, color: C.home })
  Object.assign(view, { adding: false, typed: '' }); choose(n); did('add')
  return true
}
function side() {
  const list = on(view.selected), box = el('div', { className: 'draft' })
  const toggleAdd = () => { view.adding = !view.adding; if (!view.adding) view.typed = ''; draw(); if (view.adding) { did('plus'); kal.querySelector('input').focus({ preventScroll: true }) } }
  const s = el('div', { className: 'side' },
    el('div', { className: 'bar-top' }, el('span', {}, utc(view.selected, { dateStyle: 'full' })), button(view.adding ? 'lit' : '', 'plus', view.adding ? 'Cancel' : 'Add an event', toggleAdd), button(view.pinned ? 'lit pin' : 'pin', view.pinned ? 'pinned' : 'pin', view.pinned ? 'Unpin' : 'Keep Kalends open', () => pin(!view.pinned), { ariaPressed: String(view.pinned) })))
  if (view.adding) {
    const input = el('input', { type: 'text', value: view.typed, placeholder: 'Call with Luca Tue 3pm Munich', ariaLabel: 'New event', autocomplete: 'off', maxLength: 90, oninput: () => { view.typed = input.value; preview(input.value, box) } })
    s.append(el('form', { className: 'add', onsubmit: e => { e.preventDefault(); save(input.value) } }, input, box)); preview(view.typed, box)
  }
  if (list.length) s.append(el('div', { className: 'events' }, ...list.map(e => {
    const tag = el('span', { className: 'tag' }, e.start == null ? 'All Day' : clock(e.start)); tag.style.cssText = `background:${e.color};color:${ink(e.color)}`
    return el('div', { className: 'event' }, tag, el('span', {}, e.title), e.join && e.start > Date.now() - 36e5 ? join() : null)
  })))
  s.append(clocks())
  return s
}
function join() {
  const b = el('button', { type: 'button', className: 'join' }, use('video'), el('span', {}, 'Join'))
  b.onclick = call
  return b
}

function draw() {
  const focused = kal.contains(document.activeElement) ? document.activeElement : null, wasDay = focused?.dataset.day, label = focused?.getAttribute('aria-label')
  kal.classList.toggle('compact', shownCompact())
  kal.replaceChildren(side(), month())
  if (wasDay) kal.querySelector('.day.on')?.focus({ preventScroll: true })
  else if (label) [...kal.querySelectorAll('[aria-label]')].find(b => b.getAttribute('aria-label') === label)?.focus({ preventScroll: true })
  bigClocks()
}
kal.addEventListener('click', e => { const b = e.target.closest('.day'); if (b) { view.selected = +b.dataset.day; draw(); did('day') } })
kal.addEventListener('keydown', e => {
  if (e.key === 'Escape') { if (view.adding) { Object.assign(view, { adding: false, typed: '' }); draw() } else if (root.classList.contains('float')) close(); return }
  const step = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7 }[e.key]
  if (!e.target.closest('.day') || e.metaKey || e.ctrlKey || e.altKey) return
  if (step) { e.preventDefault(); choose(view.selected + step); did('day') }
  if (e.key === ' ') { e.preventDefault(); choose(today) }
})

// MARK: Dropping, pinning and closing

const slotSeen = () => $('drop').parentElement.getBoundingClientRect().bottom > 140
function float(yes) { root.classList.toggle('float', yes); root.classList.toggle('far', yes && !slotSeen()); draw() }
function pin(yes) {
  view.pinned = yes
  $('pinme').textContent = yes ? 'Unpin it' : 'Pin it to this page'; $('pinme').setAttribute('aria-pressed', yes)
  if (!yes) return unpin()
  const hanging = root.classList.contains('float') || (!view.closed && slotSeen())
  open(); float(true); did('pin'); tack(hanging)
}
function open() { view.closed = false; root.classList.remove('shut'); $('icon').setAttribute('aria-expanded', 'true') }
function close() { clearTimeout(later); view.pinned = false; $('tack').hidden = $('says').hidden = true; $('pinme').textContent = 'Pin it to this page'; $('pinme').setAttribute('aria-pressed', 'false'); root.classList.add('shut'); view.closed = true; $('icon').setAttribute('aria-expanded', 'false'); float(false) }
$('icon').onclick = () => {
  const showing = !view.closed && (root.classList.contains('float') || slotSeen())
  if (showing) return close()
  open(); float(!slotSeen())
}
$('pinme').onclick = () => pin(!view.pinned)
$('joinme').onclick = call
// A click somewhere else puts it away, unless it's pinned.
document.addEventListener('pointerdown', e => { if (root.classList.contains('float') && !view.pinned && !e.target.closest('#drop, #icon')) float(false) })
addEventListener('scroll', () => {
  if (!root.classList.contains('float')) return
  const near = slotSeen()
  if (near && !view.pinned) return float(false)
  if (root.classList.contains('far') === near) { root.classList.toggle('far', !near); if (narrow.matches) draw(); place() }
}, { passive: true })

// The pin lands hard, and Kalends has something to say about it.
const still = matchMedia('(prefers-reduced-motion: reduce)')
const play = (e, frames, options) => still.matches ? null : e.animate(frames, options)
let pinnedAt = 0, scrolled = false, later
function place() {
  if (!view.pinned) return
  // Measured from the bar, not from where the calendar is while it drops.
  const r = kal.getBoundingClientRect(), bar = 40, phone = narrow.matches, x = phone ? r.right - 30 : r.left + 12, y = phone ? bar + r.height - 12 : bar + 74, says = $('says')
  $('tack').style.cssText = `left:${x - 28}px;top:${y - 74}px`
  const beside = !phone && x > 340, list = kal.querySelector('.side').getBoundingClientRect().height
  says.dataset.from = phone ? 'right' : beside ? 'side' : 'left'
  says.style.cssText = beside ? `right:${root.clientWidth - x + 62}px;top:${bar + 16}px` : phone ? `right:20px;top:${bar + r.height + 16}px` : `left:${r.left + 8}px;top:${bar + (kal.classList.contains('compact') ? r.height : list) + 16}px`
}
function say(text) { const s = $('says'); s.hidden = false; s.textContent = text; place(); play(s, [{ transform: 'scale(.7)', opacity: 0 }, { transform: 'scale(1.06)', opacity: 1 }, { transform: 'none' }], { duration: 260, easing: 'ease-out' }) }
function tack(hanging) {
  clearTimeout(later); pinnedAt = scrollY; scrolled = false
  $('tack').hidden = false; place()
  if (!hanging) play(kal, [{ transform: 'translateY(-110%)' }, { transform: 'none' }], { duration: 320, easing: 'cubic-bezier(.2,.9,.3,1)' })
  const wait = hanging ? 0 : 300
  play($('tack'), [{ transform: 'translateY(-260px) scale(2.2) rotate(20deg)', opacity: 0 }, { opacity: 1, offset: .4 }, { transform: 'rotate(-20deg)' }], { duration: 260, delay: wait, easing: 'ease-in', fill: 'backwards' })
  play(kal, [0, 9, -7, 5, -3, 0].map((d, i) => ({ transform: `translate(${i % 2 ? -d / 3 : d / 3}px, ${d}px)` })), { duration: 360, delay: wait + 250 })
  $('says').hidden = true
  later = setTimeout(() => say('Pinned. Now try to scroll away from me.'), still.matches ? 0 : wait + 420)
}
function unpin() {
  clearTimeout(later); $('says').hidden = true
  const t = $('tack'), gone = () => { if (!view.pinned) t.hidden = true }, back = () => { if (!view.pinned) float(false) }
  const fly = play(t, [{ transform: 'rotate(-20deg)' }, { transform: 'translate(-50px, -190px) rotate(-200deg)', opacity: 0 }], { duration: 380, easing: 'ease-out' })
  const rise = root.classList.contains('far') && play(kal, [{ transform: 'none' }, { transform: 'translateY(-110%)' }], { duration: 320, delay: 160, easing: 'ease-in' })
  if (fly) fly.onfinish = gone; else gone()
  if (rise) rise.onfinish = back; else back()
}
$('tack').onclick = () => pin(false)
addEventListener('scroll', () => {
  if (!view.pinned || scrolled || Math.abs(scrollY - pinnedAt) < 220) return
  scrolled = true; clearTimeout(later); say('Told you. Clingy.')
  later = setTimeout(() => { say('Need space? Click the pin.'); later = setTimeout(() => { $('says').hidden = true }, 9000) }, 2600)
}, { passive: true })
addEventListener('resize', place)

// MARK: The call

const chat = [['luca', 'What’s that in your menu bar?'], ['you', 'Kalends.'], ['luca', 'It’s so pretty.'], ['you', 'I know.'], ['luca', 'Is this why you called?'], ['you', 'Yes.']]
let talking
function hush() { clearTimeout(talking); for (const who of ['you', 'luca']) $(who).classList.remove('talks') }
function talk(i) {
  hush()
  if (i === chat.length) return
  const [who, words] = chat[i], bubble = $(who).querySelector('.say')
  bubble.textContent = words; $(who).classList.add('talks'); $('heard').textContent = `${who === 'you' ? 'You' : 'Luca'}: ${words}`
  play(bubble, [{ transform: 'scale(.6)', opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 180, easing: 'ease-out' })
  talking = setTimeout(talk, 1100 + words.length * 45, i + 1)
}
function call() {
  for (const b of $('call').querySelectorAll('.say')) b.textContent = ''
  $('call').showModal(); hush(); talking = setTimeout(talk, 700, 0)
}
$('call').addEventListener('close', hush)
$('call').addEventListener('click', e => { if (e.target === $('call')) $('call').close() })

// On a phone, the month is as wide as the screen.
const fit = () => root.style.setProperty('--fit', ((Math.min(innerWidth, root.clientWidth) - 40) / 438).toFixed(4))
fit(); addEventListener('resize', fit)
narrow.addEventListener('change', draw)

// MARK: The note under the calendar: one thing to try at a time

const steps = [
  ['day', 'Go on, click a day'], ['plus', 'Smooth. Now press + and make a plan'],
  ['add', 'Type “Dinner Friday 8pm” and press return'], ['theme', 'Done. Now pick another color'],
  ['pin', 'Stunning. Press the pin, then scroll'],
]
const done = new Set()
function did(what) {
  done.add(what)
  if (what === 'add') done.add('plus')
  const next = steps.find(s => !done.has(s[0]))
  $('hint').textContent = next ? next[1] : view.pinned ? 'Now scroll. It’s coming with you' : 'You two look good together'
}

// MARK: Themes and icons

const vars = (t, dark) => {
  const d = dark ? 1 : 0, head = (dark && t.headDark) || t.head, cells = !dark && t.cells
  const s = (dark && t.sideDark) || t.side || ['#262626', '#2f2f2f', '#484848'], text = (!dark && t.sideText) || ['#ededed', '#a6a6a6']
  const c = cells || (dark ? ['#232323', '#4a4a4a', '#191919', '#555', '#232323', '#2c2c2c', '#9a9a9a'] : ['#fff', '#3c3c3c', '#d9d9d9', '#b4b4b4', '#fff', '#e2e2e2', '#6e6e6e'])
  return { page: t.page, onpage: t.on, h1: head[0], h2: head[1], ht: dark ? '#fff' : t.headText || '#fff', num: t.num[d], today: t.today[d], flat: t.pick[2], pn: t.pickNum, pt: t.pickToday, cell: c[0], line: c[1], out: c[2], outn: c[3], outl: c[4], wk: c[5], wkn: c[6], s1: s[0], s2: s[1], sl: s[2], st: text[0], sf: text[1] }
}
function dress() {
  for (const [k, v] of Object.entries(vars(themes[view.theme], view.dark))) root.style.setProperty('--' + k, v)
  root.dataset.theme = view.theme
  for (const b of $('themes').children) b.setAttribute('aria-pressed', b.dataset.theme === view.theme)
  $('dark').setAttribute('aria-pressed', !view.dark)
}
$('themes').append(...names.map(name => {
  const b = el('button', { type: 'button', title: name[0].toUpperCase() + name.slice(1), ariaLabel: name, onclick: () => { view.theme = name; dress(); did('theme') } }, el('i'))
  b.dataset.theme = name; b.style.cssText = `--a:${themes[name].head[0]};--b:${themes[name].pick[2]}`
  return b
}))
$('dark').onclick = () => { view.dark = !view.dark; dress(); did('theme') }

const icons = { modern: 'Weekday and number', classic: 'The classic, a homage to Calendars', modernMono: 'Weekday and number, monochrome', classicMono: 'The classic, monochrome' }
function icon(style) {
  const d = parts(today).d, w = utc(today, { weekday: 'short' }), id = 'm' + Math.random().toString(36).slice(2), font = 'font-family="-apple-system,system-ui,sans-serif" text-anchor="middle"'
  const face = (a, b) => `<text x="9.5" y="7.800" font-size="6.600" font-weight="600" fill="${a}" ${font}>${w}</text><text x="9.5" y="16.400" font-size="10.400" font-weight="500" fill="${b}" ${font}>${d}</text>`
  return `<svg viewBox="0 0 20 19" aria-hidden="true">` + {
    classic: `<rect x="1" y="2.500" width="18" height="16" rx="1.800" fill="#fff"/><path d="M1 7V4.300a1.800 1.800 0 0 1 1.800-1.800h14.400A1.800 1.800 0 0 1 19 4.300V7z" fill="#db3329"/><rect x="4.600" y=".5" width="1.800" height="4.900" rx=".9" fill="#eee" stroke="#555" stroke-width=".4"/><rect x="13.600" y=".5" width="1.800" height="4.900" rx=".9" fill="#eee" stroke="#555" stroke-width=".4"/><text x="10" y="16.600" font-size="10.500" font-weight="700" fill="#000" ${font}>${d}</text>`,
    modern: `<rect x=".5" y=".5" width="18" height="18" rx="4.300" fill="#fff"/>` + face('#f5423d', '#000'),
    classicMono: `<mask id="${id}"><rect width="20" height="19" fill="#fff"/><rect x="3.800" y="-1" width="3.400" height="7.100" rx="1.700"/><rect x="12.800" y="-1" width="3.400" height="7.100" rx="1.700"/></mask><g mask="url(#${id})"><rect x="1.600" y="2.900" width="16.800" height="15" rx="2" fill="none" stroke="currentColor" stroke-width="1.200"/><path d="M1.600 7.100V4.900a2 2 0 0 1 2-2h12.800a2 2 0 0 1 2 2v2.200z" fill="currentColor"/></g><rect x="4.700" y=".5" width="1.600" height="4.700" rx=".8" fill="currentColor"/><rect x="13.700" y=".5" width="1.600" height="4.700" rx=".8" fill="currentColor"/><text x="10" y="16" font-size="9.600" font-weight="700" fill="currentColor" ${font}>${d}</text>`,
    modernMono: `<mask id="${id}"><rect width="20" height="19" fill="#fff"/>${face('#000', '#000')}</mask><rect x=".5" y=".5" width="18" height="18" rx="4.300" fill="currentColor" mask="url(#${id})"/>`,
  }[style] + '</svg>'
}
function wear() {
  $('icon').innerHTML = icon(view.icon)
  const mono = view.icon.endsWith('Mono')
  $('bigicon').innerHTML = icon(mono ? 'modernMono' : 'modern')
  $('bigday').textContent = utc(today, { weekday: 'short' }); $('bigmonth').textContent = utc(today, { month: 'short' }); $('bigdate').textContent = parts(today).d
  $('icons').replaceChildren(...Object.entries(icons).map(([style, label]) => {
    const b = el('button', { type: 'button', innerHTML: icon(style), ariaLabel: label, title: label, ariaPressed: String(style === view.icon) })
    b.onclick = () => { view.icon = style; wear(); $('icons').querySelector('[aria-pressed="true"]').focus() }
    return el('div', {}, b, style === 'classic' ? el('small', {}, label) : null)
  }))
}

// The icon arrives, says what the clock says, and the clock lets go of it.
let acts = []
function show() {
  acts.forEach(clearTimeout)
  $('stage').dataset.step = 0
  acts = [900, 1900, 3300].map((t, i) => setTimeout(() => { $('stage').dataset.step = i + 1 }, t))
}
new IntersectionObserver((seen, watch) => { if (seen.some(s => s.isIntersecting)) { watch.disconnect(); show() } }, { threshold: .7 }).observe($('stage'))
$('replay').onclick = show

// MARK: Typing, big

function leaf() {
  const text = $('line').value || $('line').placeholder, d = understand(text, today)
  if (!d) return $('leaf').replaceChildren(el('p', { className: 'none' }, 'Now say when'))
  const n = d.day ?? wall(d.start, home).day, lines = when(d)
  $('leaf').replaceChildren(el('div', { className: 'date' }, el('span', {}, utc(n, { month: 'long' })), el('b', {}, String(parts(n).d)), el('span', {}, utc(n, { weekday: 'long' }))),
    el('div', { className: 'plan' }, el('strong', {}, d.title), el('p', {}, d.day != null ? 'All day' : `${clock(d.start)} to ${clock(d.end)}, your time`), lines[1] ? el('p', { className: 'there' }, lines[1]) : null))
}
$('line').addEventListener('input', leaf)
$('line').addEventListener('keydown', e => { if (e.key === 'Enter' && $('line').value && save($('line').value, today)) { $('line').value = ''; leaf(); open(); if (!slotSeen()) float(true) } })
$('tries').onclick = e => { if (e.target.tagName === 'BUTTON') { $('line').value = e.target.textContent; leaf() } }

// MARK: Start

if (change) {
  const nice = utc(change.n, { month: 'long', day: 'numeric' })
  $('shift').textContent = `The gap with ${change.city.name} changes on ${nice}. Kalends already knows.`
  $('jump').textContent = `Show me ${nice}`
  $('jump').onclick = () => { const back = view.selected === change.n; choose(back ? today : change.n); $('jump').textContent = back ? `Show me ${nice}` : 'Back to today' }
} else $('shift').parentElement.remove()
$('copy').onclick = async () => {
  const code = document.querySelector('.cmd code'); let said = 'Copied'
  try { await navigator.clipboard.writeText(code.innerText.trim()) } catch { getSelection().selectAllChildren(code); said = 'Now copy it' }
  $('copy').textContent = said; setTimeout(() => { $('copy').textContent = 'Copy' }, 2000)
}
function tick() {
  const now = Date.now(), t = wall(now, home).day
  if (t !== today) { if (view.selected === today) view.selected = view.anchor = t; today = t; wear() }
  $('clock').textContent = $('bigtime').textContent = clock(now)
  // While someone types, only the clocks change, so their cursor stays where it is.
  if (kal.contains(document.activeElement) && document.activeElement.tagName === 'INPUT') { kal.querySelector('.clocks').replaceWith(clocks()); bigClocks() } else draw()
}
dress(); wear(); leaf(); tick(); weather()
$('hint').textContent = steps[0][1]
setTimeout(function minute() { tick(); setTimeout(minute, 6e4 - Date.now() % 6e4) }, 6e4 - Date.now() % 6e4)
