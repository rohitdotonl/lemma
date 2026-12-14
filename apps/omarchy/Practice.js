// A session is ephemeral. Never modify the library order or enqueue visits.
function sample(words, random) {
    const copy = words.slice()
    const size = Math.min(10, copy.length)
    for (let i = 0; i < size; i++) {
        const pick = i + Math.floor(random() * (copy.length - i))
        const value = copy[pick]
        copy[pick] = copy[i]
        copy[i] = value
    }
    return copy.slice(0, size)
}

function advance(cards, revealed, again) {
    if (!cards.length) return {cards: [], revealed: false}
    if (!revealed) return {cards: cards, revealed: true}
    const rest = cards.slice(1)
    if (again) rest.push(cards[0])
    return {cards: rest, revealed: false}
}

function target(readings, word) {
    const id = (readings || {})[word]
    return typeof id === "string" ? id : ""
}

function prompts(words, readings) {
    return words.map(word => {
        const id = target(readings, word)
        return id ? {word: word, senseId: id} : word
    })
}
