.pragma library
.import "i18n-ar.js" as Ar

// Translation for the text the interface builds rather than looks up: day names, "in 5 min", the
// weather's words, "All day". The language is passed in rather than kept here, so a binding that
// calls one of these depends on Tr.effectiveLanguage and re-evaluates when it changes.
function t(text, language) {
    if (language !== "ar")
        return text
    return Ar.STRINGS[text] !== undefined ? Ar.STRINGS[text] : text
}

// "in 5 min", "45 min": a pattern from the dictionary with its number filled in.
function fill(pattern, value, language) {
    return t(pattern, language).replace("%1", value)
}
