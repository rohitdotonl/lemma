const assert = require('node:assert/strict')
const {readFileSync} = require('node:fs')
const vm = require('node:vm')
const path = require('node:path')
const reading = {}
vm.runInNewContext(readFileSync(path.join(__dirname,'../apps/omarchy/Reading.js'),'utf8'), reading)
assert.equal(reading.prefix('Affected', 'aff'), '<b>Aff</b>ected')
assert.equal(reading.prefix('effect', 'aff'), 'effect')
assert.equal(reading.example('Affected <a> & effects.', [['affect','affected']]), '<b>Affected</b> &lt;a&gt; &amp; effects.')
assert.equal(reading.example('He gave up coffee.', [['give','gave'],['up']]), 'He <b>gave up</b> coffee.')
assert.equal(reading.example('She gave a talk.', [['give','gave'],['up']]), 'She gave a talk.')
const text = 'I left. We sat on the river bank. We ate.'
const hit = reading.at(text, text.indexOf('bank')+3)
assert.equal(hit.word, 'bank')
assert.equal(hit.context, 'We sat on the river bank')
assert.equal(reading.at(text, 1), null)
assert.equal(reading.at("don't",2).word, "don't")
assert.equal(reading.at("self-aware",6).word, "self-aware")

assert.equal(reading.explanation({learnerDefinition: 'Raw match.', summary: 'Preview.'}), '')
assert.equal(reading.explanation({definition: 'Same.', explanation: {text: ' Same.'}}), '')
assert.equal(reading.explanation({inflection: true, explanation: {text: 'Wrong.'}}), '')
assert.equal(reading.explanation({definition: 'Gloss.', explanation: {text: 'Clear.'}}), 'Clear.')
assert.equal(reading.explanation({}), '')

assert.equal(reading.exampleHeading(['A.', 'B.'], {'A.': 'lexcore-ai', 'B.': 'lexcore-ai'}), 'practiceExamples')
assert.equal(reading.exampleHeading(['A.'], {'A.': 'wiktionary'}), 'examples')
assert.equal(reading.exampleHeading(['A.'], undefined), 'examples')
assert.equal(reading.exampleHeading([], {}), 'examples')

assert.equal(reading.formGloss('simple past of break', 'break'), 'simple past of <a href="base">break</a>')
assert.equal(reading.formGloss('A & B <test> of go', 'go'), 'A &amp; B &lt;test&gt; of <a href="base">go</a>')
assert.equal(reading.formGloss('plural of cats', 'cat'), 'plural of cats')

assert.equal(reading.comparisonText({word:'x & y',definition:'<test>',tags:['informal','transitive']}),
             '<a href="comparison"><b>x &amp; y</b></a>  <i>informal</i>  &lt;test&gt;')
