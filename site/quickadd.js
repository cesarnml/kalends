// A port of Sources/QuickAdd.swift and the clocks in Sources/Core.swift, so the page understands what the app does.
// Site tests: bun site-tests.js, which runs the app's own examples through this file.
// A day is a whole number: days since January 1, 1970. A moment is a timestamp in milliseconds.
const DAY = 864e5
export const day = (y, m, d) => Date.UTC(y, m - 1, d) / DAY
export const parts = n => { const t = new Date(n * DAY); return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate(), w: t.getUTCDay() } }

const formats = {}
/** The wall clock in a zone: its day, and minutes into it. */
export function wall(t, zone) {
  const f = formats[zone] ??= new Intl.DateTimeFormat('en-US', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric' })
  const p = Object.fromEntries(f.formatToParts(t).map(x => [x.type, +x.value]))
  return { day: day(p.year, p.month, p.day), minutes: p.hour * 60 + p.minute }
}
export function offset(t, zone) { const w = wall(t, zone); return Math.round(w.day * 1440 + w.minutes - Math.floor(t / 6e4)) }
/** The moment it's that many minutes into that day in a zone. */
export function moment(n, minutes, zone) {
  const local = (n * 1440 + minutes) * 6e4
  const guess = local - offset(local, zone) * 6e4
  return local - offset(guess, zone) * 6e4
}
export function gap(t, zone, home) {
  const m = offset(t, zone) - offset(t, home)
  if (!m) return 'same'
  const size = Math.abs(m), rest = size % 60
  return (m < 0 ? '−' : '+') + Math.floor(size / 60) + (rest ? ':' + String(rest).padStart(2, '0') : '') + 'h'
}

const zones = { utc: 'UTC', gmt: 'UTC', bst: 'Europe/London', cet: 'Europe/Berlin', cest: 'Europe/Berlin', et: 'America/New_York', est: 'America/New_York', edt: 'America/New_York', ct: 'America/Chicago', cst: 'America/Chicago', cdt: 'America/Chicago', mst: 'America/Denver', mdt: 'America/Denver', pt: 'America/Los_Angeles', pst: 'America/Los_Angeles', pdt: 'America/Los_Angeles' }
const weekday = '(?:sun(?:day)?|mon(?:day)?|tue(?:s|sday)?|wed(?:s|nesday)?|thu(?:r|rs|rsday)?|fri(?:day)?|sat(?:urday)?)'
const weekdays = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat']
const months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec']
const monthPattern = '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)'
const lengthPattern = String.raw`(?:(\d+(?:\.\d+)?)\s*(?:hours?|hrs?|h)(?:\s*(?:and\s+)?(\d+)\s*(?:minutes?|mins?|m)|(?<=h)(\d{2}))?|(\d+)\s*(?:minutes?|mins?|m))(?!\S)`
const R = String.raw

class Line {
  constructor(text) { this.text = text }
  take(pattern, good = () => true, leaving = () => ' ') {
    for (const g of this.text.matchAll(new RegExp(pattern, 'gi'))) {
      if (!good(g)) continue
      this.text = this.text.slice(0, g.index) + leaving(g) + this.text.slice(g.index + g[0].length)
      return g
    }
  }
  get title() { return this.text.split(/\s+/).filter(Boolean).join(' ').replace(/^[ ,;\-–@]+|[ ,;\-–@]+$/g, '') }
}

function minutes(hour, minute, half) {
  let h = hour == null ? NaN : +hour
  const m = +(minute ?? 0)
  if (!Number.isInteger(h) || m >= 60) return null
  if (half) {
    if (h < 1 || h > 12) return null
    h = h % 12 + (/p/i.test(half) ? 12 : 0)
  }
  return h < 24 ? h * 60 + m : null
}
function guess(hour, minute, part) {
  const plain = minutes(hour, minute)
  if (plain == null) return null
  const h = +hour
  const late = part === 'late' ? h >= 1 && h <= 11 : part == null && hour.length === 1 && h >= 1 && h <= 7
  return late ? plain + 720 : plain
}
function length(g) {
  const total = +(g[1] ?? 0) * 60 + +(g[2] ?? g[3] ?? g[4] ?? 0)
  return total >= 1 && total <= 1440 ? Math.floor(total) : null
}
const part = word => word.toLowerCase() === 'morning' ? 'morning' : 'late'

function partOfDay(line) {
  const next = R`(?=\s*(?:$|[,;@\d]|at\b|from\b))`
  let g
  if (g = line.take(R`(?<!\S)this\s+(morning|afternoon|evening)` + next, undefined, () => 'today ')) return [part(g[1]), true]
  if (g = line.take(R`(?<!\S)in\s+the\s+(morning|afternoon|evening)(?=$|[\s,;])`)) return [part(g[1]), true]
  if (g = line.take(R`(?<!\S)(today|tomorrow|tmrw?|${weekday})\s+(morning|afternoon|evening|night)` + next, undefined, g => g[1] + ' ')) return [part(g[2]), true]
  const words = line.text.toLowerCase().split(/[^\p{L}]+/u)
  if (words.includes('tonight')) return ['late', true]
  const word = words.find(w => ['morning', 'afternoon', 'evening', 'night'].includes(w))
  return word ? [part(word), false] : null
}

function time(line, cities, when) {
  const before = line.text
  const taken = line.take(R`(?<!\S)(?<!\bin\s)(?:for\s+)?` + lengthPattern, g => length(g) != null)
  const names = [...cities.map(c => c.name), ...Object.keys(zones)].sort((a, b) => b.length - a.length).map(s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))
  const place = R`(?:\s+(` + names.join('|') + R`)(?:\s+time)?(?!\S))?`
  const one = R`(\d{1,2})(?:[:.](\d{2}))?((?:\s*[ap]\.?m\b\.?)|[ap])?`, at = R`(?<!\S)(?:at\s+|from\s+|@\s*)?`, stop = R`(?![\w/:\-]|\.\d)`
  const sure = when?.[1] ? when[0] : null
  let start = null, end = null, city, g
  if (g = line.take(at + one + R`\s*(?:-|–|to|until)\s*` + one + stop + place, g => (g[3] || g[6] || g[0].includes(':')) && minutes(g[1], g[2], g[3] ?? g[6]) != null && minutes(g[4], g[5], g[6]) != null)) {
    if (!g[3] && !g[6]) { start = guess(g[1], g[2], sure); end = minutes(g[4], g[5]) }
    else {
      start = minutes(g[1], g[2], g[3] ?? g[6]); end = minutes(g[4], g[5], g[6])
      if (!g[3] && start > end && start >= 720) start -= 720
    }
    if (!g[6] && end <= start) end = end < 720 && end + 720 > start ? end + 720 : end === 720 ? 0 : end
    city = g[7]
  } else if (g = line.take(at + R`(noon|midnight)\b` + place)) { start = /noon/i.test(g[1]) ? 720 : 0; city = g[2] }
  else if (g = line.take(at + one + stop + place, g => (g[3] || g[0].includes(':') || (g[2] && /^at/i.test(g[0]))) && minutes(g[1], g[2], g[3]) != null)) {
    start = g[3] ? minutes(g[1], g[2], g[3]) : guess(g[1], g[2], sure); city = g[4]
  } else if (g = line.take(R`(?<!\S)(?:at\s+|@\s*)(\d{1,2})` + stop + place, g => minutes(g[1]) != null)) { start = guess(g[1], null, when?.[0]); city = g[2] }
  else if (when?.[1] && (g = line.take(R`(?<!\S)(\d{1,2})(?=\s*$)`, g => minutes(g[1]) != null))) start = guess(g[1], null, sure)
  if (start == null) { line.text = before; return null }
  const where = city && (cities.find(c => c.name.toLowerCase() === city.toLowerCase()) ?? { name: city.toUpperCase(), zone: zones[city.toLowerCase()] })
  return { start, end, length: taken ? length(taken) : null, city: where }
}

function findDay(line, today, first, monthFirst) {
  const on = R`(?<!\S)(?:on\s+)?`, dated = on + `(?:${weekday},?\\s+)?` + R`(?:on\s+)?`, ends = R`(?=$|[\s,;])`
  const index = (word, list) => list.indexOf(word.toLowerCase().slice(0, 3))
  const date = (y, m, d) => {
    const from = y ?? parts(today).y
    for (let year = from; year <= (y ?? from + 4); year++) {
      const n = day(year, m, d), p = parts(n)
      if (p.m === m && p.d === d && (y != null || n >= today)) return n
    }
    return null
  }
  const num = s => s == null ? undefined : +s
  const forms = [
    [dated + R`(\d{4})-(\d{1,2})-(\d{1,2})` + ends, g => date(+g[1], +g[2], +g[3])],
    [dated + monthPattern + R`\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?` + ends, g => date(num(g[3]), index(g[1], months) + 1, +g[2])],
    [dated + R`(\d{1,2})(?:st|nd|rd|th)?\s+` + monthPattern + R`(?:,?\s+(\d{4}))?` + ends, g => date(num(g[3]), index(g[2], months) + 1, +g[1])],
    [dated + R`(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d{2}))?(?!\s+(?:days?|hours?)\b)` + ends, g => {
      const y = g[3] == null ? undefined : +g[3] < 100 ? +g[3] + 2000 : +g[3]
      return monthFirst ? date(y, +g[1], +g[2]) : date(y, +g[2], +g[1])
    }],
  ]
  let g
  for (const [pattern, read] of forms) if (g = line.take(pattern, g => read(g) != null)) return { day: read(g) }
  if (g = line.take(on + '(today|tonight|tomorrow|tmrw?)' + ends)) return { day: today + (/^to(d|n)/i.test(g[1]) ? 0 : 1) }
  if (g = line.take(R`(?<!\S)(on\s+)?(?:(next|this)\s+)?(${weekday})(\s*$)?` + ends, g => !['sat', 'sun'].includes(g[3]) || g[1] != null || g[2] != null || g[4] != null)) {
    const wanted = index(g[3], weekdays), w = parts(today).w
    if (g[2]?.toLowerCase() === 'next') return { day: today - (w - first + 7) % 7 + 7 + (wanted - first + 7) % 7 }
    return { day: today + (wanted - w + 7) % 7, weekday: true }
  }
}

/** first: 0 is Sunday. Gives { title, start, end, city } with moments, or { title, day } for all day. */
export function read(text, { chosen, now, cities, home, first = 1, monthFirst = true }) {
  const line = new Line(text), when = partOfDay(line), clock = time(line, cities, when)
  let g
  if (!clock && (g = line.take(R`(?<!\S)in\s+` + lengthPattern, g => length(g) != null))) {
    const start = Math.ceil(now / 6e4) * 6e4 + length(g) * 6e4
    const taken = line.take(R`(?<!\S)for\s+` + lengthPattern, g => length(g) != null)
    return line.title ? { title: line.title, start, end: start + (taken ? length(taken) : 60) * 6e4 } : null
  }
  const zone = clock?.city?.zone ?? home, today = wall(now, zone).day
  const named = findDay(line, today, first, monthFirst), title = line.title
  if (!title) return null
  let date = named?.day ?? chosen
  if (!clock) return { title, day: date }
  if (named?.weekday && date === today && moment(date, clock.start, zone) <= now) date += 7
  const start = moment(date, clock.start, zone)
  let end = start + (clock.length ?? 60) * 6e4
  if (clock.end != null) { end = moment(date, clock.end, zone); if (end <= start) end = moment(date + 1, clock.end, zone) }
  return { title, start, end, city: clock.city }
}
