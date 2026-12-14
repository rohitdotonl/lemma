// Text passed to StyledText must always be escaped, including dictionary data.
function escapeText(value) {
    return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function prefix(word, query) {
    var n = query.trim().length
    if (!n || !word.toLowerCase().startsWith(query.trim().toLowerCase()))
        return escapeText(word)
    return "<b>" + escapeText(word.slice(0, n)) + "</b>" + escapeText(word.slice(n))
}

function tokens(text) {
    var pattern = /[A-Za-zÀ-ÖØ-öø-ÿĀ-ž]+(?:['’‐‑-][A-Za-zÀ-ÖØ-öø-ÿĀ-ž]+)*/g
    var found = [], match
    while ((match = pattern.exec(text)) !== null)
        found.push({start: match.index, end: pattern.lastIndex, word: match[0]})
    return found
}

function example(text, forms) {
    if (!forms || !forms.length) return escapeText(text)
    var words = tokens(text), last = 0, output = ""
    for (var i = 0; i + forms.length <= words.length; ++i) {
        var j = 0
        for (; j < forms.length; ++j) {
            var token = words[i + j].word.toLowerCase().replace(/’/g, "'")
            if (forms[j].indexOf(token) < 0 && forms[j].indexOf(token.replace(/'s$/, "")) < 0) break
        }
        if (j !== forms.length) continue
        var start = words[i].start
        output += escapeText(text.slice(last, start))
        i += j - 1
        last = words[i].end
        output += "<b>" + escapeText(text.slice(start, last)) + "</b>"
    }
    return output + escapeText(text.slice(last))
}

function at(text, pos) {
    var words = tokens(text)
    for (var i = 0; i < words.length; ++i) {
        var w = words[i]
        if (pos < w.start || pos >= w.end) continue
        var a = w.start, b = w.end
        while (a > 0 && w.start - a < 400 && !/[.!?\n]/.test(text[a - 1])) --a
        while (b < text.length && b - w.end < 400 && !/[.!?\n]/.test(text[b])) ++b
        return {word: w.word, context: text.slice(a, b).trim()}
    }
    return null
}

// Unscreened learner matches and summaries can describe a different reading.
function explanation(sense) {
    var text = sense && sense.explanation && sense.explanation.text
    if (typeof text !== "string" || sense.reference || sense.inflection)
        return ""
    return text.trim() === (sense.definition || "").trim() ? "" : text.trim()
}

function exampleHeading(examples, sources) {
  return examples.length && sources && examples.every(line => sources[line] === "lexcore-ai")
    ? "practiceExamples" : "examples"
}

function formGloss(text, word) {
    if (!word || !text.endsWith(" " + word)) return escapeText(text)
    return escapeText(text.slice(0, -word.length)) + '<a href="base">' + escapeText(word) + '</a>'
}

function comparisonText(item) {
    const labels = (item.usageLabels || item.tags || []).filter(label =>
        /^(UK|US|formal|informal|slang|colloquial|archaic|obsolete|dated|rare|dialectal|historical|literary|offensive|vulgar|derogatory|nonstandard)$/.test(label))
    const note = labels.length ? "<i>" + escapeText(labels.join(", ")) + "</i>  " : ""
    return '<a href="comparison"><b>' + escapeText(item.word) + "</b></a>  " + note + escapeText(item.definition)
}
