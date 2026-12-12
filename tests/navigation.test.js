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
