const test = require('node:test')
const assert = require('node:assert/strict')
const {readFileSync} = require('node:fs')
const vm = require('node:vm')
const path = require('node:path')
const practice = {}
vm.runInNewContext(readFileSync(path.join(__dirname, '../apps/omarchy/Practice.js'), 'utf8'), practice)

test('practice samples without replacement and leaves saved order intact', () => {
    const saved = Object.freeze(Array.from({length: 27}, (_, i) => i))
    const round = practice.sample(saved, () => 0.999)
    assert.equal(round.length, 10)
    assert.equal(new Set(round).size, 10)
    assert.equal(round[0], 26)
    assert.deepEqual(practice.sample(['only'], () => 0), ['only'])
    assert.deepEqual(practice.sample([], () => 0), [])
})

test('the answer stays hidden until revealed and only a retry returns the card', () => {
    const initial = Object.freeze(['first', 'second'])
    let state = practice.advance(initial, false, false)
    assert.equal(state.revealed, true)
    assert.equal(state.cards, initial)
    state = practice.advance(state.cards, true, true)
    assert.equal(state.revealed, false)
    assert.deepEqual(state.cards, ['second', 'first'])
    state = practice.advance(state.cards, true, false)
    assert.deepEqual(state.cards, ['first'])
    assert.deepEqual(practice.advance(state.cards, true, true).cards, ['first'])
    assert.equal(practice.advance(state.cards, true, false).cards.length, 0)
})

test('only sampled words carry a saved meaning into practice', () => {
    const selected = {March: 'month', bank: 'river'}
    const prompts = practice.prompts(['bank', 'old', 'constructor'], selected)
    assert.deepEqual(JSON.parse(JSON.stringify(prompts)), [{word:'bank', senseId:'river'}, 'old', 'constructor'])
    assert.equal(practice.target(undefined, 'old'), '')
    assert.equal(practice.target(selected, 'March'), 'month')
})
