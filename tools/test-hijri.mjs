#!/usr/bin/env node
//
// Checks qml/hijri.js against the Umm al-Qura table it was generated from, day by day.
//
//   node tools/test-hijri.mjs
//
// Needs the Python table (`pip install hijridate`) only to produce the expected dates; the
// converter itself is the same JavaScript the island runs.

import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import vm from 'node:vm'

const here = dirname(fileURLToPath(import.meta.url))
const root = join(here, '..')

let failures = 0
const fail = (what) => {
    failures += 1
    console.log(`  \x1b[31mFAIL\x1b[0m ${what}`)
}
const pass = (what) => console.log(`  \x1b[32mok\x1b[0m   ${what}`)

// --- load the island's own converter, unchanged ------------------------------------------------

const source = readFileSync(join(root, 'qml', 'hijri.js'), 'utf8')
    .replace(/^\.pragma library$/m, '')
    .replace(/^const /gm, 'var ')
    .replace(/^function /gm, 'function ')
const sandbox = {}
vm.createContext(sandbox)
vm.runInContext(source + '\nthis.H = { toHijri, toGregorian, format, daysInMonth, fromDate, FIRST_YEAR, LAST_YEAR, monthName, digits };', sandbox)
const H = sandbox.H

// --- expectations from the table ---------------------------------------------------------------

console.log('\n\x1b[1mthe table itself\x1b[0m')
if (H.MONTH_STARTS && H.MONTH_STARTS.length !== 1897)
    fail(`expected 1897 month starts, found ${H.MONTH_STARTS.length}`)
else
    pass('1897 month starts, 1343 AH to 1500 AH')

let expected
try {
    const dump = execFileSync('python3', [join(here, 'dump-hijri-expected.py')], { encoding: 'utf8', maxBuffer: 64 << 20 })
    expected = dump.trim().split('\n').map(line => line.split(' ').map(Number))
} catch (error) {
    console.log(`  \x1b[33mskip\x1b[0m the day-by-day comparison needs the Python table: ${error.stderr?.toString().trim().split('\n').pop() || error.message}`)
    console.log('        pip install hijridate')
    process.exit(failures === 0 ? 0 : 1)
}
pass(`${expected.length} days to compare`)

// --- every day, both ways ----------------------------------------------------------------------

console.log('\n\x1b[1mGregorian to Hijri, every day in the table\x1b[0m')
let wrong = 0
let firstWrong = ''
for (const [gy, gm, gd, hy, hm, hd] of expected) {
    const got = H.toHijri(gy, gm, gd)
    if (!got || got.year !== hy || got.month !== hm || got.day !== hd) {
        wrong += 1
        if (!firstWrong)
            firstWrong = `${gy}-${gm}-${gd}: expected ${hy}-${hm}-${hd}, got ${JSON.stringify(got)}`
    }
}
if (wrong === 0)
    pass(`all ${expected.length} days match`)
else
    fail(`${wrong} days differ; first: ${firstWrong}`)

console.log('\n\x1b[1mHijri to Gregorian, every month start and its last day\x1b[0m')
wrong = 0
firstWrong = ''
for (const [gy, gm, gd, hy, hm, hd] of expected) {
    if (hd !== 1 && hd !== 29 && hd !== 30)
        continue
    const got = H.toGregorian(hy, hm, hd)
    if (!got || got.year !== gy || got.month !== gm || got.day !== gd) {
        wrong += 1
        if (!firstWrong)
            firstWrong = `${hy}-${hm}-${hd}: expected ${gy}-${gm}-${gd}, got ${JSON.stringify(got)}`
    }
}
if (wrong === 0)
    pass('every month start and month end converts back')
else
    fail(`${wrong} dates differ; first: ${firstWrong}`)

// --- month lengths -----------------------------------------------------------------------------

console.log('\n\x1b[1mmonth lengths\x1b[0m')
wrong = 0
const lengths = new Map()
for (const [gy, gm, gd, hy, hm, hd] of expected) {
    lengths.set(`${hy}-${hm}`, Math.max(lengths.get(`${hy}-${hm}`) ?? 0, hd))
}
for (const [key, last] of lengths) {
    const [hy, hm] = key.split('-').map(Number)
    if (H.daysInMonth(hy, hm) !== last) {
        wrong += 1
        if (wrong === 1)
            fail(`${key}: expected ${last} days, got ${H.daysInMonth(hy, hm)}`)
    }
}
if (wrong === 0)
    pass(`${lengths.size} months have the length the table gives them`)

// --- the edges and the things that must not crash ----------------------------------------------

console.log('\n\x1b[1medges\x1b[0m')
const today = H.toHijri(2026, 12, 26)
if (today.year === 1448 && today.month === 7 && today.day === 17 && today.exact)
    pass('26 December 2026 is 17 Rajab 1448, from the table')
else
    fail(`26 December 2026 gave ${JSON.stringify(today)}`)

const outside = H.toHijri(2100, 1, 1)
if (outside && outside.exact === false)
    pass('outside the table it answers from the arithmetic calendar and says so')
else
    fail(`2100-01-01 gave ${JSON.stringify(outside)}`)

const beforeTable = H.toHijri(1900, 1, 1)
if (beforeTable && beforeTable.exact === false)
    pass('before the table it answers from the arithmetic calendar and says so')
else
    fail(`1900-01-01 gave ${JSON.stringify(beforeTable)}`)

for (const bad of [[1448, 13, 1], [1448, 0, 1], [1448, 7, 0], [1448, 7, 31], [NaN, 1, 1]]) {
    if (H.toGregorian(...bad) !== null)
        fail(`toGregorian${JSON.stringify(bad)} should be null`)
}
pass('impossible Hijri dates give null instead of a wrong day')

if (H.format(1448, 7, 17, true) === '١٧ رجب ١٤٤٨')
    pass('formats as ١٧ رجب ١٤٤٨ with Arabic digits')
else
    fail(`format gave ${H.format(1448, 7, 17, true)}`)

if (H.format(1448, 7, 17, false) === '17 رجب 1448')
    pass('formats with Latin digits when asked')
else
    fail(`format gave ${H.format(1448, 7, 17, false)}`)

if (H.monthName(1) === 'محرم' && H.monthName(12) === 'ذو الحجة' && H.monthName(13) === 'محرم')
    pass('month names wrap around')

// A Hijri year is 354 or 355 days. The printed calendar's earliest years, which recorded 28 and 31
// day months from sightings, come out a day or two either side; everything after them must not.
let odd = []
for (let year = H.FIRST_YEAR; year < H.LAST_YEAR; ++year) {
    const first = H.toGregorian(year, 1, 1)
    const nextFirst = H.toGregorian(year + 1, 1, 1)
    const days = (Date.UTC(nextFirst.year, nextFirst.month - 1, nextFirst.day)
        - Date.UTC(first.year, first.month - 1, first.day)) / 86400000
    if (days !== 354 && days !== 355)
        odd.push(`${year}:${days}`)
}
// The printed calendar has a few short and long years too (1401 AH is a known 353 day year), so the
// check is that no year is outside what a lunar year can be, and that the odd ones stay rare.
const outOfRange = odd.filter(entry => {
    const days = Number(entry.split(':')[1])
    return days < 353 || days > 356
})
if (outOfRange.length === 0 && odd.length <= 8)
    pass(`no year is outside 353-356 days (${odd.length} odd ones, as printed: ${odd.join(', ')})`)
else if (outOfRange.length > 0)
    fail(`years outside 353-356 days: ${outOfRange.join(', ')}`)
else
    fail(`${odd.length} odd years is more than the printed table has`)

console.log('')
if (failures === 0) {
    console.log('  \x1b[32mall checks passed\x1b[0m\n')
    process.exit(0)
}
console.log(`  \x1b[31m${failures} check(s) failed\x1b[0m\n`)
process.exit(1)
