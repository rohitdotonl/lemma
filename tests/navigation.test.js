const test = require('node:test')
const assert = require('node:assert/strict')
const {readFileSync} = require('node:fs')
const vm = require('node:vm')
const path = require('node:path')
const nav = {}
vm.runInNewContext(readFileSync(path.join(__dirname, '../apps/omarchy/Navigation.js'), 'utf8'), nav)

test('only the icon resumes a recently closed entry', () => {
    for (const elapsed of [-1, 0, 59999, 60000, 60001]) {
        assert.equal(nav.resume(true, 100, 100 + elapsed, true, false), elapsed >= 0 && elapsed < 60000)
        assert.equal(nav.resume(false, 100, 100 + elapsed, true, false), false)
    }
    assert.equal(nav.resume(true, 100, 110, true, true), false)
    assert.equal(nav.resume(true, 100, 110, false, false), false)
})
test('history branches, keeps context and restores reading position', () => {
    const first = {query:'bank', context:'river', y:150}
    let trail = nav.visit([first], 0, 'bank', 'money')
    assert.equal(trail.length, 2)
    assert.equal(nav.visit(trail, 1, 'bank', 'money'), null)
    trail = nav.visit(trail, 1, 'bank', 'river')
    assert.equal(trail[2].y, 150)
    trail = nav.visit(trail, 0, 'read', '')
    assert.equal(trail.length, 2)
    for (let i=0; i<60; ++i) trail = nav.visit(trail, trail.length-1, String(i), '')
    assert.equal(trail.length, 50)
})
test('suggestions coalesce without losing writes', () => {
    const queue = nav.queue([{action:'save'}, {action:'suggest'}], {action:'lookup'})
    assert.equal(queue.map(job => job.action).join(','), 'save,lookup')
})
test('arrow navigation handles an empty or shortened list', () => {
    assert.equal(nav.nextIndex(-1, -1, 3), 2)
    assert.equal(nav.nextIndex(0, 1, 0), -1)
    assert.equal(nav.nextIndex(112, 1, 3), 0)
})

test('stepping through readings keeps all other meanings and their numbers', () => {
    const senses = [{id:'a'}, {id:'b'}, {id:'c'}]
    for (const selected of [-1, 0, 1, 2]) {
        const rest = nav.otherReadings(senses, selected)
        assert.equal(rest.length, selected < 0 ? 3 : 2)
        rest.forEach((sense, i) => {
            assert.equal(nav.readingNumber(i, selected), senses.indexOf(sense) + 1)
            assert.notEqual(senses.indexOf(sense), selected)
        })
    }
    assert.equal(nav.readingIndex(senses, 'b'), 1)
    assert.equal(nav.readingIndex([senses[1], senses[0]], 'b'), 0)
    assert.equal(nav.readingIndex(senses, 'missing'), 0)
    assert.equal(nav.readingIndex([], undefined), 0)
    assert.equal(nav.nextIndex(2, 1, 3), 0)
    assert.equal(nav.nextIndex(0, -1, 3), 2)
})

test('a comparison selects its exact reading without changing a previous visit', () => {
    const previous = {query:'fast',context:'',pos:'verb',senseId:'abstain',y:80}
    const groups = [{pos:'verb',senses:[{id:'abstain'}]}, {pos:'adj',senses:[{id:'firm'},{id:'speed'}]}]
    const trail = nav.visit([previous], 0, 'fast', '', 'speed', groups)
    assert.equal(trail.length, 2)
    assert.equal(trail[0].senseId, 'abstain')
    assert.equal(trail[1].pos, 'adj')
    assert.equal(trail[1].senseId, 'speed')
    assert.equal(trail[1].y, 0)
    assert.equal(nav.visit([], -1, 'fast', '', 'missing', groups)[0].senseId, undefined)
})

test('section ranges keep source numbering when the primary reading is elsewhere', () => {
    const group = {senses: Array(9).fill({}), sections: [
        {start:0, count:4, title:'Movement'}, {start:5, count:4, title:'Water'}
    ]}
    const starts = selected => JSON.parse(JSON.stringify(nav.sectionStarts(group, selected)))
    assert.deepEqual(starts(-1), {
        0:{title:'Movement', first:1, last:4}, 5:{title:'Water', first:6, last:9}
    })
    assert.deepEqual(starts(0), {
        0:{title:'Movement', first:2, last:4}, 4:{title:'Water', first:6, last:9}
    })
    assert.equal(starts(3)[0].last, 3)
    assert.equal(starts(5)[5].first, 7)
    assert.equal(starts(7)[5].last, 9)
    assert.equal(starts(8)[5].last, 8)
    assert.equal(Object.keys(nav.sectionStarts({senses: []}, -1)).length, 0)
    group.sections = [{start:-1, count:3, title:'bad'}, {start:7, count:3, title:'outside page'}]
    assert.deepEqual(starts(-1), {})
})

test('two selections of the same spelling keep independent navigation entries', () => {
    const line = 'I saw the bank near the bank.'
    const first = nav.visit([], -1, 'bank', line, '', [], [10, 14])
    const next = nav.visit(first, 0, 'bank', line, '', [], [24, 28])
    assert.equal(next.length, 2)
    assert.equal(nav.visit(next, 1, 'bank', line, '', [], [24, 28]), null)
    assert.equal(next[0].span[0], 10)
})

test('a temporary definition belongs only to the current contextual lookup', () => {
    const job = {action: 'lookup', context: 'We sat on the bank.', serial: 7}
    assert.ok(nav.acceptPreview(job, 7))
    assert.equal(nav.acceptPreview(job, 8), false)
    assert.equal(nav.acceptPreview({...job, action: 'study'}, 7), false)
    assert.equal(nav.acceptPreview({...job, targetId: 'saved-reading'}, 7), false)
    assert.equal(nav.acceptPreview({...job, context: ''}, 7), false)
})
