#!/usr/bin/env node
//
// Every string the interface shows must have an Arabic translation, or the app is half English.
//
//   node tools/check-i18n.mjs
//
// Exits non-zero when a string in the QML has no entry in qml/i18n-ar.js, so a label added later
// cannot quietly ship in English.

import { readFileSync, readdirSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const root = join(here, '..')

// The dictionary keys.
const dict = readFileSync(join(root, 'qml', 'i18n-ar.js'), 'utf8')
const known = new Set()
for (const m of dict.matchAll(/^\s{4}"((?:[^"\\]|\\.)*)":/gm))
    known.add(m[1])

// The strings the QML asks for.
const used = new Map()
for (const file of readdirSync(join(root, 'qml')).filter(f => f.endsWith('.qml'))) {
    const src = readFileSync(join(root, 'qml', file), 'utf8')
    for (const m of src.matchAll(/Tr\.t\("((?:[^"\\]|\\.)*)"\)/g)) {
        if (!used.has(m[1]))
            used.set(m[1], file)
    }
}

const missing = [...used].filter(([text]) => !known.has(text))
const unused = [...known].filter(text => !used.has(text))

console.log(`  ${used.size} strings in the interface, ${known.size} in the dictionary`)

if (unused.length) {
    console.log(`\n  \x1b[33munused\x1b[0m (in the dictionary, not in the QML): ${unused.length}`)
    for (const text of unused.slice(0, 10))
        console.log(`    ${text}`)
}

if (missing.length) {
    console.log(`\n  \x1b[31mnot translated\x1b[0m: ${missing.length}`)
    for (const [text, file] of missing)
        console.log(`    ${file}: ${text}`)
    process.exit(1)
}

console.log('\n  \x1b[32mevery string in the interface has an Arabic translation\x1b[0m\n')
