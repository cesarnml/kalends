// bun site-tests.js: runs the app's own typed-event examples, from Tests/main.swift, through the page's copy of the reader.
import { readFileSync } from 'node:fs'
import { day, gap, moment, parts, read, wall } from './site/quickadd.js'
const home = 'Asia/Bangkok', now = moment(day(2027, 1, 1), 589, home), pad = n => String(n).padStart(2, '0')
const cities = [['Bangkok', home], ['UTC', 'UTC'], ['London', 'Europe/London'], ['Munich', 'Europe/Berlin'], ['New York', 'America/New_York']].map(([name, zone]) => ({ name, zone }))
const date = n => { const p = parts(n); return `${p.y}-${pad(p.m)}-${pad(p.d)}` }
const typed = (text, chosen = day(2027, 1, 1), at = now) => {
  const d = read(text, { chosen, now: at, cities, home })
  if (!d) return 'nothing'
  if (d.day != null) return `${d.title} | ${date(d.day)}`
  const w = wall(d.start, home)
  return `${d.title} | ${date(w.day)} ${pad(Math.floor(w.minutes / 60))}:${pad(w.minutes % 60)} | ${(d.end - d.start) / 6e4}m${d.city ? ' | ' + d.city.name : ''}`
}
let failed = 0, count = 0
const expect = (got, want, what) => { count++; if (got !== want) { failed++; console.log(`FAIL ${what}\n  got  ${got}\n  want ${want}`) } }
const swift = readFileSync(new URL('./Tests/main.swift', import.meta.url), 'utf8')
const examples = [...swift.slice(swift.indexOf('for (text, want) in ['), swift.indexOf('] { expect(typed(text), want, text) }')).matchAll(/\("([^"]*)", "([^"]*)"\)/g)]
if (examples.length < 70) { console.log(`FAIL only found ${examples.length} examples`); failed++ }
for (const [, text, want] of examples) expect(typed(text), want, text)
expect(typed('Call 3pm Munich', day(2027, 1, 20)), 'Call | 2027-01-20 21:00 | 60m | Munich', 'the chosen day')
expect(typed('Call Mon 9am New York', undefined, moment(day(2027, 1, 5), 120, home)), 'Call | 2027-01-11 21:00 | 60m | New York', 'next Monday')
expect(gap(now, 'Europe/Berlin', home), '−6h', 'Munich gap'); expect(gap(moment(day(2027, 3, 28), 720, home), 'Europe/Berlin', home), '−5h', 'after the clocks change')
expect(gap(now, 'Asia/Kolkata', home), '−1:30h', 'half hours')
console.log(failed ? `${failed} of ${count} failed` : `${count} site checks passed`)
process.exit(failed ? 1 : 0)
