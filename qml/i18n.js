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

// A string that starts with a digit is laid out left to right by Qt, so "5:18" + " ص" comes out
// with the ص on the right of the number instead of the left. A leading RLM sets the paragraph
// direction the language actually reads in.
function bidi(text, language) {
    return language === "ar" ? "\u200F" + text : text
}

// "in 5 min", "45 min": a pattern from the dictionary with its number filled in.
function fill(pattern, value, language) {
    return t(pattern, language).replace("%1", value)
}
