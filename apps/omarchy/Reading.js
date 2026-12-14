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

// Keep the whole sentence unless the clicked spelling occurs more than once.
// Prefer punctuation to a conjunction when both can separate the two uses.
function clauseBoundary(text, start, end, right) {
    var gap = text.slice(start, end)
    var separator = /[;:—–]|,\s*(?:(?:and|but|or|yet|while|whereas)\b)?/gi
    var match = separator.exec(gap)
    if (!match) {
        separator = /\b(?:and|but|or|yet|while|whereas)\b/gi
        match = separator.exec(gap)
    }
    if (!match) return -1
    if (!right) return start + match.index
    var next
    while ((next = separator.exec(gap)) !== null) match = next
    return start + match.index + match[0].length
}

function at(text, pos) {
    var words = tokens(text)
    for (var i = 0; i < words.length; ++i) {
        var w = words[i]
        if (pos < w.start || pos >= w.end) continue
        var a = w.start, b = w.end
        while (a > 0 && w.start - a < 400 && !/[.!?\n]/.test(text[a - 1])) --a
        while (b < text.length && b - w.end < 400 && !/[.!?\n]/.test(text[b])) ++b
        var left = a, right = b
        for (var j = 0; j < words.length; ++j) {
            var other = words[j]
            if (j === i || other.start < a || other.end > b ||
                    other.word.toLowerCase() !== w.word.toLowerCase()) continue
            if (j < i) {
                left = clauseBoundary(text, other.end, w.start, true)
            } else {
                right = clauseBoundary(text, w.end, other.start, false)
                break
            }
        }
        if (left >= 0 && right >= 0 && (left !== a || right !== b)) {
            var clause = text.slice(left, right).trim()
            if (tokens(clause).length >= 3) return {word: w.word, context: clause}
        }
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

function wording(sense, primary) {
    if (!sense) return ""
    const text = (sense.reference && sense.reference.definition) || sense.displayDefinition || sense.definition || ""
    // A dependent count noun needs context when shown on its own.
    if (primary && sense.definition && text === wording(primary, null) + " " + sense.definition)
        return sense.definition
    return text
}

function formGloss(text, word) {
    const ending = text.endsWith(".") ? "." : ""
    const gloss = ending ? text.slice(0, -1) : text
    if (!word || !gloss.endsWith(" " + word)) return escapeText(text)
    return escapeText(gloss.slice(0, -word.length)) + '<a href="base">' + escapeText(word) + '</a>' + ending
}

function usageNote(item) {
    const labels = (item.usageLabels || item.tags || []).filter(label =>
        /^(UK|US|formal|informal|slang|colloquial|archaic|obsolete|dated|rare|dialectal|historical|literary|offensive|vulgar|derogatory|nonstandard|euphemistic|slur|British|American)$/.test(label))
    return labels.length ? "<i>" + escapeText(labels.join(", ")) + "</i>  " : ""
}

function comparisonText(item) {
    return '<a href="comparison"><b>' + escapeText(item.word) + "</b></a>  " +
        usageNote(item) + escapeText(item.definition)
}

// Clustered results may skip near-duplicates before the suggested meaning.
function alternativeIndex(group, current) {
    if (!group || !group.alternativeId || !group.senses || group.senses.length < 2)
        return -1
    const first = group.senses[0]
    if (first.id !== current || first.reference || first.inflection) return -1
    return group.senses.findIndex((sense, index) => index > 0 && sense.id === group.alternativeId &&
        !sense.reference && !sense.inflection)
}

function alternative(group, current) {
    const index = alternativeIndex(group, current)
    return index < 0 ? "" : wording(group.senses[index], group.senses[0])
}

function formAlternative(groups, group, current) {
    if (!group || !group.formAlternativeId || !group.senses || !group.senses.length ||
        group.senses[0].id !== current) return null
    for (let index = 0; index < groups.length; index++) {
        const other = groups[index]
        const form = other.senses && other.senses[0]
        if (other.pos === "verb" && form && form.id === group.formAlternativeId &&
            form.inflection && form.baseWord) return {index, word: form.baseWord}
    }
    return null
}
