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

const repeated = 'She deposited cash at the bank, then sat on the river bank.'
assert.equal(reading.at(repeated, repeated.indexOf('bank')).context, 'She deposited cash at the bank')
assert.equal(reading.at(repeated, repeated.lastIndexOf('bank')).context, 'then sat on the river bank')
const triple = 'Book a seat; she read a book and I will book a hotel.'
assert.equal(reading.at(triple, 0).context, 'Book a seat')
assert.equal(reading.at(triple, triple.indexOf('book')).context, 'she read a book')
assert.equal(reading.at(triple, triple.lastIndexOf('book')).context, 'I will book a hotel')
assert.equal(reading.at('They book a book.', 5).context, 'They book a book')
assert.equal(reading.at('Run, run home!', 0).context, 'Run, run home')
assert.equal(reading.at('We ate, and then left.', 4).context, 'We ate, and then left')

const close = {alternativeId:'b', senses:[{id:'a'}, {id:'b', definition:'To move <quickly> & quietly.'}]}
assert.equal(reading.escapeText(reading.alternative(close, 'a')), 'To move &lt;quickly&gt; &amp; quietly.')
assert.equal(reading.alternative(close, 'b'), '')
assert.equal(reading.alternative({...close, alternativeId:'stale'}, 'a'), '')
assert.equal(reading.alternative({senses:close.senses}, 'a'), '')
assert.equal(reading.alternative({...close, senses:close.senses.slice(0,1)}, 'a'), '')
const clustered = {...close, alternativeId:'c', senses:[...close.senses, {id:'c', definition:'A distinct reading.'}]}
assert.equal(reading.alternativeIndex(clustered, 'a'), 2)
assert.equal(reading.alternative(clustered, 'a'), 'A distinct reading.')
assert.equal(reading.alternativeIndex(clustered, 'b'), -1)
assert.equal(reading.alternativeIndex({...clustered, alternativeId:'missing'}, 'a'), -1)
close.senses[1].reference = {}
assert.equal(reading.alternative(close, 'a'), '')
assert.equal(reading.formGloss('past of go.', 'go'), 'past of <a href="base">go</a>.')
const noun = {formAlternativeId:'b', senses:[{id:'a'}]}
const verb = {pos:'verb', senses:[{id:'b', inflection:true, baseWord:'stockpile'}]}
assert.equal(reading.formAlternative([noun,verb], noun, 'a').word, 'stockpile')
assert.equal(reading.formAlternative([noun,verb], noun, 'a').index, 1)
assert.equal(reading.formAlternative([noun,verb], noun, 'b'), null)
assert.equal(reading.formAlternative([noun], noun, 'a'), null)
assert.equal(reading.formAlternative([noun,{...verb,pos:'adj'}], noun, 'a'), null)
verb.senses[0].baseWord = ''
assert.equal(reading.formAlternative([noun,verb], noun, 'a'), null)

const mass = {definition: 'A weaving technique.'}
const textile = {definition: 'A fabric made by this technique.',
    displayDefinition: 'A weaving technique. A fabric made by this technique.'}
assert.equal(reading.wording(textile), textile.displayDefinition)
assert.equal(reading.wording(textile, mass), textile.definition)
assert.equal(reading.wording(textile, {definition: 'Another meaning.'}), textile.displayDefinition)
assert.equal(reading.wording({...textile, reference: mass}), mass.definition)

assert.equal(reading.usageNote({usageLabels: ['euphemistic', 'intransitive', 'slang']}),
    '<i>euphemistic, slang</i>  ')
assert.equal(reading.usageNote({usageLabels: ['UK', 'separable']}), '<i>UK</i>  ')
assert.equal(reading.usageNote({usageLabels: ['US', 'transitive']}), '<i>US</i>  ')
assert.equal(reading.usageNote({usageLabels: ['<a>', 'separable']}), '')
assert.equal(reading.usageNote({}), '')
