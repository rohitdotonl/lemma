// Pure decisions shared by keyboard, icon and IPC entry points.
function resume(fromIcon, dismissedAt, now, hasWord, libraryOpen) {
    const elapsed = now - dismissedAt
    return fromIcon && dismissedAt > 0 && elapsed >= 0 && elapsed < 60000 && hasWord && !libraryOpen
}

function nextIndex(current, delta, count) {
    if (!count) return -1
    if (current < 0 || current >= count) return delta < 0 ? count - 1 : 0
    return (current + delta + count) % count
}

function visit(trail, index, query, context, targetId, groups) {
    // Follow the comparison's exact sense even after an earlier visit to a
    // different reading of the word. Ignore stale IDs after a data update.
    if (targetId && groups) {
        const group = groups.find(g => g.senses.some(s => s.id === targetId))
        if (group) {
            const entry = {query: query, context: context, pos: group.pos, senseId: targetId,
                           expanded: false, y: 0}
            return trail.slice(0, index + 1).concat([entry]).slice(-50)
        }
    }
    function matches(item) {
        return item && item.query === query && item.context === context
    }
    if (matches(trail[index])) return null
    // A repeated word can have a different sense in another sentence.
    const previous = trail.slice().reverse().find(matches)
    return trail.slice(0, index + 1).concat([previous || {query: query, context: context}]).slice(-50)
}

function queue(pending, job) {
    const supersedes = job.action === "suggest" || job.action === "lookup"
    const waiting = supersedes ? pending.filter(item => item.action !== "suggest") : pending
    return waiting.concat([job])
}

// Revisit by stable reading ID even if the engine returned a different order.
function readingIndex(senses, id) {
    return id ? Math.max(0, senses.findIndex(s => s.id === id)) : 0
}

function otherReadings(senses, selected) {
    return senses.filter((_, index) => index !== selected)
}

function readingNumber(index, selected) {
    return index + (selected >= 0 && index >= selected ? 2 : 1)
}
