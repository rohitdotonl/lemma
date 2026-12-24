import QtQuick
import "Practice.js" as Practice
import "Reading.js" as Reading
import "Navigation.js" as Navigation
import QtQuick.Effects
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

KeyboardPanel {
  id: panel
  borderSpec: Commons.Border.flat(panel.subdued, Style.space(1))
  property var studyMaterial: ({})
  onDetailsOpenChanged: {
    fallback.reset()
    studyMaterial = ({})
    if (detailsOpen && firstSense.id && result.key)
      enqueue("study", firstGroup.spelling || result.key, nextLookup, false, firstSense.id)
  }

  property bool opened: false
  property bool libraryOpen: false
  property string roundStatus: ""
  property int roundSerial: 0
  property var roundCards: []
  property bool revealed: false
  property bool hintShown: false
  onRevealedChanged: hintShown = false
  onRoundStatusChanged: hintShown = false
  readonly property bool practicing: libraryOpen && roundStatus !== ""

  function endRound() {
    if (!roundStatus) return
    roundSerial++
    roundStatus = ""
    roundCards = []
    revealed = false
    pendingJobs = pendingJobs.filter(job => job.action !== "practice")
  }

  function beginRound() {
    if (!libraryOpen || libraryView !== "saved" || !libraryWords.length || practicing) return
    candidateIndex = -1
    roundStatus = "loading"
    const words = Practice.sample(libraryWords, Math.random)
    enqueue("practice", Practice.prompts(words, libraryData.savedReadings), ++roundSerial)
    if (search) search.forceActiveFocus()
  }

  function advanceRound(again) {
    if (!practicing || roundStatus === "loading") return
    if (!roundCards.length) {
      endRound()
    } else {
      const state = Practice.advance(roundCards, revealed, again)
      revealed = state.revealed
      roundCards = state.cards
      if (!roundCards.length) roundStatus = "roundDone"
    }
    if (loadedContent) loadedContent.offset = 0
    if (search) search.forceActiveFocus()
  }

  property bool historyEnabled: true
  property bool confirmClear: false
  property string libraryView: "history"
  property string libraryFilter: ""
  onLibraryViewChanged: {
    endRound()
    confirmClear = false
    candidateIndex = -1
    libraryLimit = 60
    if (loadedContent) loadedContent.offset = 0
  }
  property int libraryLimit: 60
  property bool showingRecent: false
  property var daily: ({})
  readonly property var libraryWords: {
    const all = libraryData[libraryView] || []
    const query = libraryFilter.trim().toLocaleLowerCase()
    return query ? all.filter(w => w.toLocaleLowerCase().includes(query)) : all
  }
  readonly property bool browsingSuggestions: !libraryOpen && !showingRecent && !result.query
    && !statusKey && !!searchValue.trim() && !searchValue.includes("|")
  readonly property var choices: libraryOpen ? libraryWords : candidates
  property var draftEntry: null
  property bool editingHome: false
  property string activeContext: ""
  property var activeSpan: null
  property real savedScroll: 0
  property string speakingRegion: ""
  property string notice: ""
  property Timer noticeTimer: Timer { interval: 1100; onTriggered: panel.notice = "" }
  readonly property int bodySize: Style.space(15)
  readonly property int smallSize: Style.space(13)
  readonly property int headingSize: Style.space(16)
  readonly property int iconPixels: Style.space(15)
  readonly property int inset: Style.space(9)

  function shortcut(key, keys) { return strings.t("shortcut").arg(strings.t(key)).arg(keys) }

  function snapshot() {
    return {query: displayQuery, context: activeContext, span: activeSpan, pos: firstGroup.pos || "", senseId: firstSense.id || "",
            expanded: detailsOpen, y: loadedContent ? loadedContent.offset : 0}
  }

  function remember() {
    if (libraryOpen || !result.word || trailIndex < 0 || !loadedContent) return
    const state = snapshot()
    if (trail[trailIndex].query === state.query) trail[trailIndex] = state
  }

  function restore(state) {
    if (!state || !result.word) return
    selectedGroup = Math.max(0, groups.findIndex(g => g.pos === state.pos))
    selectedSenseId = state.senseId || ""
    detailsOpen = !!state.expanded
    if (loadedContent) loadedContent.restoreOffset(state.y)
  }

  function toggleLibrary() {
    holdHeight()
    candidateIndex = -1
    libraryFilter = ""
    if (libraryOpen) {
      libraryOpen = false
      if (loadedContent) loadedContent.restoreOffset(savedScroll)
      if (showingRecent) recent()
      if (searchValue && searchValue !== candidateQuery && !searchValue.includes("|")) suggestTimer.restart()
    } else {
      remember()
      savedScroll = loadedContent ? loadedContent.offset : 0
      suggestTimer.stop()
      libraryOpen = true
      libraryLimit = 60
      enqueue("library", "")
    }
    releaseHeight.after(80)
    if (search) search.forceActiveFocus()
  }

  function recent() {
    if (libraryOpen || searchValue || statusKey || (activeJob && activeJob.action === "recent") || pendingJobs.some(j => j.action === "recent")) return
    enqueue("recent", "")
  }

  function resetReading() {
    trail = []
    trailIndex = -1
    draftEntry = null
    activeContext = ""
    activeSpan = null
    searchValue = ""
    candidates = []
    candidateParts = ({})
    candidateQuery = ""
    candidateIndex = -1
    clearResult()
    showingRecent = true
    editingHome = true
  }

  function escapeSearch() {
    if (practicing) { endRound(); if (search) search.forceActiveFocus(); return }
    if (confirmClear) { confirmClear = false; return }
    if (libraryOpen) {
      if (libraryFilter) filterLibrary("")
      else toggleLibrary()
    } else if (searchValue || statusKey) {
      suggest("")
    } else dismiss()
  }

  function filterLibrary(value) {
    endRound()
    confirmClear = false
    libraryFilter = value
    libraryLimit = 60
    candidateIndex = -1
    if (loadedContent) loadedContent.offset = 0
  }

  function edit(value) {
    if (libraryOpen) filterLibrary(value)
    else suggest(value)
  }

  function saveDraft() {
    if (!result.word) return
    remember()
    draftEntry = {data: result, state: snapshot(), saved: bookmarked}
  }

  function restoreDraft() {
    if (!draftEntry) return
    const previous = draftEntry
    draftEntry = null
    result = previous.data
    activeContext = previous.state.context
    activeSpan = previous.state.span || null
    bookmarked = previous.saved
    restore(previous.state)
  }

  property bool detailsOpen: false
  property bool bookmarked: false
  property AudioFallback audioFallback: AudioFallback {
    id: fallback
    onSearchRequested: function(url) { Qt.openUrlExternally(url) }
  }
  onLibraryOpenChanged: { endRound(); confirmClear = false; fallback.reset() }
  onOpenedChanged: {
    if (!opened) {
      previewDefinition = ""
      endRound()
      confirmClear = false
      fallback.reset()
      if (!historyEnabled) resetReading()
    }
    else if (result.word && !libraryOpen && trailIndex >= 0) {
      const state = trail[trailIndex]
      Qt.callLater(function() {
        if (panel.loadedContent && panel.displayQuery === state.query && !panel.libraryOpen)
          panel.loadedContent.restoreOffset(state.y)
      })
    }
  }
  property string searchValue: ""
  readonly property string displayQuery: result.typedQuery || result.query || ""
  readonly property var groups: result.groups || []
  property int selectedGroup: 0
  readonly property int remaining: Math.max(0, groups.reduce((n, group) => n + group.senses.length, 0) - 1)
  readonly property var firstGroup: groups[selectedGroup] || ({})
  property string selectedSenseId: ""
  readonly property bool capitalizedEntry: !!firstGroup.spelling && firstGroup.spelling !== result.key
  readonly property var readings: firstGroup.senses || []
  readonly property int senseIndex: Navigation.readingIndex(readings, selectedSenseId)
  readonly property var firstSense: readings[senseIndex] || ({})
  readonly property bool canStep: opened && !libraryOpen && !showingRecent && readings.length > 1

  function selectGroup(index) {
    if (index === selectedGroup || !groups[index]) return
    speakingRegion = ""
    selectedSenseId = ""
    selectedGroup = index
    if (loadedContent) loadedContent.fadeEntry()
    detailsOpen = false
    fallback.reset()
    if (loadedContent) loadedContent.offset = 0
  }

  function stepSense(delta) {
    if (!canStep) return
    const next = Navigation.nextIndex(senseIndex, delta, readings.length)
    detailsOpen = false
    fallback.reset()
    speakingRegion = ""
    selectedSenseId = readings[next].id
    if (loadedContent) loadedContent.restoreOffset(0)
  }

  readonly property var formPronunciations: (firstGroup.formRegions || []).some(row => row.ipa || row.recording)
    ? firstGroup.formRegions : []
  readonly property bool hasMoreMeanings: groups.length > 1 || (firstGroup.senses || []).length > 1
  readonly property bool hasRelatedWords: (firstSense.synonyms || []).length > 0
    || (firstSense.antonyms || []).length > 0 || (firstSense.seeAlso || []).length > 0
  readonly property var relatedPhrases: (result.phrases || []).map(row => row.word)
    .filter(word => !(result.combinations || []).includes(word) && !(result.expressions || []).includes(word)).slice(0, 4)
  readonly property bool hasDetails: relatedPhrases.length > 0 || (result.inflections || []).length > 0 || !!result.frequency || !!firstGroup.level || (result.expressions || []).length > 0 || (result.family || []).length > 0 || (result.combinations || []).length > 0
    || formPronunciations.length > 0 || !!firstSense.reference || hasMoreMeanings || hasRelatedWords || (result.origins || []).length > 0
    || !!(result.confused || {}).word
  property var result: ({})
  property var libraryData: ({})
  property string candidateQuery: ""
  property var candidates: []
  property var candidateParts: ({})
  property string candidateHint: ""
  property var candidateDefinitions: ({})
  property int submitMeaning: -1
  readonly property bool reverseMode: !libraryOpen && searchValue.trim().startsWith("?")
  property int candidateIndex: -1
  property var trail: []
  property int trailIndex: -1
  property var pendingJobs: []
  property var activeJob: null
  property string previewDefinition: ""
  property int nextLookup: 0
  onNextLookupChanged: previewDefinition = ""
  property string statusKey: ""
  property Timer loadingDelay: Timer {
    interval: 150
    running: panel.statusKey === "loading"
  }
  readonly property string backend: decodeURIComponent(String(Qt.resolvedUrl("client.py")).replace(/^file:\/\//, ""))
  readonly property var search: loadedContent ? loadedContent.searchField : null
  readonly property string readingFont: "Noto Sans"
  property FontLoader garamond: FontLoader { source: Qt.resolvedUrl("fonts/eb-garamond-latin-wght-normal.ttf") }
  property FontLoader garamondItalic: FontLoader { source: Qt.resolvedUrl("fonts/eb-garamond-latin-wght-italic.ttf") }
  property FontLoader sourceSerif: FontLoader { source: Qt.resolvedUrl("fonts/source-serif-4-latin-wght-normal.ttf") }
  property FontLoader sourceItalic: FontLoader { source: Qt.resolvedUrl("fonts/source-serif-4-latin-wght-italic.ttf") }
  readonly property string headwordFont: garamond.name || "Noto Serif"
  readonly property string bookFont: sourceSerif.name || "Noto Serif"
  readonly property color foreground: Commons.Color.popups.text
  readonly property color subdued: Qt.alpha(foreground, 0.76)
  readonly property color divider: Qt.alpha(foreground, 0.18)

  open: opened
  onResultChanged: {
    selectedSenseId = ""
    selectedGroup = 0
    notice = ""
    speakingRegion = ""
    fallback.reset()
  }
  property Process clipboardProcess: Process {
    id: clipboard
  }
  function copyDefinition() {
    if (!firstSense.definition || clipboard.running) return
    clipboard.command = ["wl-copy", "--", firstSense.definition]
    clipboard.running = true
  }
  contentWidth: fittedContentWidth(Style.space(455))
  // Keep the last frame's height through transient empty search layouts.
  // KeyboardPanel owns the single resize to the finished viewport.
  // Home and its suggestions share one viewport for the whole typing session.
  property real homeViewport: 0
  property int heldHeight: 0
  property Timer releaseHeight: Timer {
    function after(ms) { interval = ms; restart() }
    onTriggered: panel.heldHeight = 0
  }
  function holdHeight() {
    if (opened && heldHeight === 0) heldHeight = Math.round(drawnHeight)
    releaseHeight.after(600)
  }
  contentHeight: Math.max(heldHeight, fittedContentHeight(loadedContentHeight))
  focusTarget: search

  property double dismissedAt: 0
  readonly property var readingEntry: showingRecent ? daily : result

  function openDictionary(fromIcon) {
    if (Navigation.resume(fromIcon, dismissedAt, Date.now(), !!result.word, libraryOpen)) {
      openPanel()
      return
    }
    if (!libraryOpen) saveDraft()
    else if (result.word) draftEntry = {data: result, state: trail[trailIndex], saved: bookmarked}
    suggestTimer.stop()
    libraryOpen = false
    libraryFilter = ""
    searchValue = ""
    clearResult()
    candidates = []
    candidateIndex = -1
    showingRecent = true
    editingHome = true
    if (loadedContent) loadedContent.restoreOffset(0)
    openPanel()
  }

  function openPanel() {
    opened = true
    if (search) Qt.callLater(function() { if (panel.opened && panel.search) panel.search.forceActiveFocus() })
    if (!result.word && !searchValue && showingRecent) recent()
  }

  function dismiss() {
    if (!opened) return
    dismissedAt = Date.now()
    remember()
    opened = false
    suggestTimer.stop()
    if (candidateQuery !== searchValue && statusKey !== "loading") {
      candidates = []
      if (result.word) searchValue = displayQuery
    }
    releaseHeight.after(32)
    candidateIndex = -1
  }

  function lookupSelection() {
    enqueue("selection", "")
  }

  function lookup(value, recordTrail, context, targetId, span) {
    const query = String(value).trim()
    if (!query) return
    if (recordTrail && !libraryOpen) saveDraft()
    else remember()
    showingRecent = false
    editingHome = false
    homeViewport = 0
    holdHeight()
    openPanel()
    libraryOpen = false
    detailsOpen = false
    searchValue = query
    suggestTimer.stop()
    candidates = []
    candidateIndex = -1
    statusKey = "loading"
    result = ({})
    const serial = ++nextLookup
    enqueue("lookup", query, serial, recordTrail, context, targetId, span)
  }

  function clearResult() {
    ++nextLookup
    detailsOpen = false
    result = ({})
    bookmarked = false
    statusKey = ""
  }

  function moveTrail(delta) {
    if (delta < 0 && draftEntry && !result.word && statusKey !== "loading") {
      if (libraryOpen) toggleLibrary()
      editingHome = false
      suggest("")
      searchValue = displayQuery
      return
    }
    const index = trailIndex + delta
    if (index < 0 || index >= trail.length) return
    const target = trail[index]
    lookup(target.query, false, target.context, "", target.span)
    trailIndex = index
  }

  function enqueue(action, value, serial, recordTrail, context, targetId, span) {
    pendingJobs = Navigation.queue(pendingJobs, {
      action: action, value: value, serial: serial, recordTrail: recordTrail, context: context || "", span: span || null, targetId: targetId || ""
    })
    Qt.callLater(panel.startJob)
  }

  function startJob() {
    if (activeJob || !pendingJobs.length) return
    activeJob = pendingJobs[0]
    pendingJobs = pendingJobs.slice(1)
    idleTimer.stop()
    if (worker.running) worker.sendJob()
    else worker.running = true
  }

  function complete(job, data) {
    if (data.historyEnabled !== undefined) historyEnabled = data.historyEnabled
    if (!opened && !historyEnabled && job.action === "lookup") {
      resetReading()
      return
    }
    if (job.action === "practice") {
      if (practicing && job.serial === roundSerial) {
        roundCards = data.cards || []
        roundStatus = data.error ? "error" : roundCards.length ? "ready" : "roundEmpty"
      }
      return
    }
    if (job.action === "study") {
      if (detailsOpen && job.serial === nextLookup && job.context === firstSense.id)
        studyMaterial = data.card || ({})
      return
    }
    if (job.action === "recent") {
      if (!opened || libraryOpen || searchValue || statusKey) return
      daily = data.daily || ({})
      saveDraft()
      clearResult()
      showingRecent = true
      editingHome = true
      candidateQuery = ""
      candidateIndex = -1
      candidateParts = data.parts || ({})
      candidates = data.history
    } else if (job.action === "forget") {
      if (showingRecent) {
        candidates = candidates.filter(w => w !== data.key)
        enqueue("recent", "")
      }
      if (libraryOpen) enqueue("library", "")
      candidateIndex = -1
    } else if (job.action === "selection") {
      if (data.selection) lookup(data.selection, true, data.context, "", data.span)
      else {
        openPanel()
        libraryOpen = false
        searchValue = ""
        showingRecent = false
        candidates = []
        clearResult()
        statusKey = "noSelection"
      }
    } else if (job.action === "suggest") {
      if (opened && !libraryOpen && job.serial === nextLookup && job.value === searchValue) {
        const fromHome = showingRecent
        showingRecent = false
        clearResult()
        if (fromHome && loadedContent) loadedContent.fadeSuggestions()
        releaseHeight.after(32)
        candidateQuery = job.value
        candidateDefinitions = data.definitions || ({})
        candidateHint = data.hint || ""
        candidateParts = data.parts || ({})
        candidates = data.suggestions || []
        candidateIndex = -1
        if (reverseMode && submitMeaning === job.serial && candidates.length)
          openCandidate(candidates[0])
      }
    } else if (job.action === "lookup" && job.serial === nextLookup) {
      releaseHeight.after(32)
      activeContext = job.context
      activeSpan = job.span
      result = data
      bookmarked = !!data.saved
      statusKey = data.invalid ? "invalid" : ""
      candidateParts = data.parts || ({})
      candidateQuery = job.value
      if (!data.word) candidates = data.suggestions || []
      if (data.word) {
        draftEntry = null
        const updated = job.recordTrail && Navigation.visit(trail, trailIndex, data.typedQuery || data.query, job.context,
                                                            job.targetId, data.groups, job.span)
        if (updated) {
          trail = updated
          trailIndex = trail.length - 1
        }
        restore(trail[trailIndex])
        if (loadedContent) loadedContent.fadeEntry()
      }
    } else if (["clearHistory", "disableHistory", "enableHistory"].includes(job.action)) {
      libraryData = data
      candidateIndex = -1
      if (job.action === "clearHistory") {
        libraryFilter = ""
        resetReading()
      } else if (showingRecent && !historyEnabled) {
        candidates = []
      }
      if (!opened && !historyEnabled) resetReading()
      if (opened && showingRecent && !libraryOpen) recent()
    } else if (job.action === "library") {
      libraryData = data
    } else if (job.action === "save" || job.action === "remove") {
      if (daily.key === data.key) daily = Object.assign({}, daily, {saved: !!data.saved})
      if (result.key === data.key) {
        bookmarked = !!data.saved
        notice = strings.t(data.saved ? "savedNotice" : "removedNotice")
        noticeTimer.restart()
      }
      if (draftEntry && draftEntry.data.key === data.key) draftEntry.saved = !!data.saved
      if (libraryOpen) enqueue("library", "")
    }
  }

  function suggest(text) {
    if (showingRecent && !libraryOpen && loadedContent && !searchValue && text.trim())
      homeViewport = loadedContent.viewportHeight
    holdHeight()
    libraryOpen = false
    searchValue = text
    candidateIndex = -1
    suggestTimer.stop()
    ++nextLookup
    if (!text.trim()) {
      candidates = []
      showingRecent = false
      if (!result.word) clearResult()
      if (!editingHome) restoreDraft()
      if (!result.word && opened) recent()
      releaseHeight.after(100)
      return
    }
    saveDraft()
    statusKey = ""
    if (!reverseMode && text.includes("|")) {
      showingRecent = false
      candidates = []
      clearResult()
      releaseHeight.after(150)
      return
    }
    // Leave the current page in place until its replacement is ready.
    suggestTimer.restart()
  }

  function toggleBookmark() {
    const saved = showingRecent ? daily.saved : bookmarked
    const word = showingRecent ? daily.key : firstGroup.spelling || result.key
    const id = showingRecent ? daily.senseId : firstSense.id
    enqueue(saved ? "remove" : "save", word, 0, false, saved ? "" : id)
  }

  function openCandidate(word) {
    if (libraryOpen) {
      const id = libraryView === "saved" ? Practice.target(libraryData.savedReadings, word) : ""
      lookup(word, true, "", id)
      return
    }
    // Rank the entry using the dictionary gloss. Keep the description out of the trail.
    lookup(word, true, reverseMode ? candidateDefinitions[word] || "" : "")
  }

  function submitSearch(value) {
    if (practicing) { advanceRound(false); return }
    if (libraryOpen) {
      const selected = libraryWords[Math.max(0, candidateIndex)]
      if (selected) openCandidate(selected)
      return
    }
    if (value.trim().startsWith("?")) {
      if (value === candidateQuery && candidates.length) openCandidate(candidates[Math.max(0, candidateIndex)])
      else {
        suggest(value)
        submitMeaning = nextLookup
      }
      return
    }
    const at = value.indexOf("|")
    if (at > 0) lookup(value.slice(0, at), true, value.slice(at + 1).trim())
    else lookup(candidateQuery === value ? candidates[candidateIndex] || value : value, true)
  }

  function changeCandidate(delta) {
    if (practicing) return false
    if (!choices.length || (!libraryOpen && candidateQuery !== searchValue)) return false
    const index = Navigation.nextIndex(candidateIndex, delta, choices.length)
    if (libraryOpen && index >= libraryLimit) libraryLimit = index + 60
    candidateIndex = index
    return true
  }

  function posLabel(pos) {
    const key = "pos." + pos
    const name = strings.t(key)
    return name === key ? (pos || strings.t("pos.unknown")) : name
  }

  property Translations translationsObject: Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  property Timer suggestionTimerObject: Timer {
    id: suggestTimer
    interval: panel.reverseMode ? 140 : 45
    onTriggered: if (panel.opened && panel.searchValue && !panel.libraryOpen)
      panel.enqueue("suggest", panel.searchValue, panel.nextLookup, false)
  }

  property Timer idleWorkerTimer: Timer {
    id: idleTimer
    // The backend sheds idle model processes first. Keep the reader's
    // digest caches separate from the one-minute navigation resume window.
    interval: 15 * 60 * 1000
    onTriggered: if (!panel.activeJob && !panel.pendingJobs.length) worker.running = false
  }

  property Process workerObject: Process {
    id: worker
    command: ["python3", panel.backend, "serve"]
    stdinEnabled: true
    function sendJob() {
      const job = panel.activeJob
      const action = job.action === "lookup" && !job.recordTrail ? "revisit" : job.action
      write(JSON.stringify({action: action, value: job.value, context: job.context, span: job.span,
                            progressive: job.action === "lookup" && !!job.context && !job.targetId}) + "\n")
    }
    onStarted: sendJob()
    stdout: SplitParser { onRead: data => worker.finish(data) }
    onExited: if (panel.activeJob) finish("")
    function finish(response) {
      const job = panel.activeJob
      if (!job) return
      let data = null
      try { data = JSON.parse(response) } catch (error) {}
      // A provisional line belongs to this job. Keep the queue blocked
      // until its final reply, even when the selection has changed.
      if (data && typeof data.preview === "string") {
        if (panel.opened && !panel.libraryOpen && Navigation.acceptPreview(job, panel.nextLookup))
          panel.previewDefinition = data.preview
        return
      }
      panel.previewDefinition = ""
      panel.activeJob = null
      idleTimer.restart()
      try {
        if (!data || data.error) throw new Error("Lemma lookup failed")
        panel.complete(job, data)
      } catch (error) {
        if (job.action === "practice") panel.complete(job, {error: true})
        else if (job.action !== "study" && job.action !== "suggest" && (job.action !== "lookup" || job.serial === panel.nextLookup))
          panel.statusKey = "error"
        if (job.action === "suggest" && job.value === panel.searchValue) panel.candidates = []
        if ((job.action === "suggest" && job.value === panel.searchValue) ||
            (job.action === "lookup" && job.serial === panel.nextLookup))
          panel.releaseHeight.after(32)
        console.warn("Lemma:", String(error))
      }
      Qt.callLater(panel.startJob)
    }
  }

  function offlineSpeech(region) {
    if (speech.running || !readingEntry.key || libraryOpen) return
    const row = ((showingRecent ? daily : firstSense).regions || []).find(item => item.region === region)
    fallback.reset()
    speakingRegion = region
    speech.command = ["python3", backend, "speak", row ? row.spelling : readingEntry.key, region, row ? row.ipa : ""]
    speech.running = true
  }

  property Process speechObject: Process {
    id: speech
    onExited: function(code) { panel.speakingRegion = ""; fallback.finished(code) }
  }

  // A single read-only layout provides hit testing without a TextEdit per row.
  component Label: Text {
    id: readable
    property bool lookupEnabled: true
    MouseArea {
      anchors.fill: parent
      enabled: readable.lookupEnabled
      acceptedButtons: Qt.LeftButton
      onPressed: function(mouse) {
        if (readable.linkAt(mouse.x, mouse.y)) mouse.accepted = false
      }
      onDoubleClicked: function(mouse) {
        if (panel.loadedContent && !readable.linkAt(mouse.x, mouse.y))
          panel.loadedContent.lookupAt(readable, mouse.x, mouse.y)
      }
    }
    textFormat: Text.PlainText
    color: panel.foreground
    font.family: panel.readingFont
    font.pixelSize: panel.smallSize
    wrapMode: Text.Wrap
  }

  component SectionHeading: Label {
    required property string title
    property bool major: false

    text: title.toLocaleUpperCase()
    color: panel.foreground
    font.letterSpacing: Style.spaceReal(1.1)
    font.pixelSize: Style.space(major ? 13 : 12)
    font.family: panel.bookFont
    font.variableAxes: ({ "wght": 650 })
    Accessible.role: Accessible.Heading
  }

  component Action: Button {
    id: action
    iconSize: panel.iconPixels
    layer.enabled: selected || hot || activeFocus
    layer.effect: MultiEffect { saturation: -1 }
    fontFamily: text ? panel.readingFont : Style.font.family
    foreground: panel.foreground
    accent: panel.foreground
    tooltipBorder: panel.subdued
    focusable: true
    horizontalPadding: Style.space(5)
    verticalPadding: Style.space(3)
    Accessible.role: Accessible.Button
    Accessible.name: tooltipText || text
    onActiveFocusChanged: {
      if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(action)
    }
  }

  // Inline targets use the same monochrome hover fill as toolbar buttons.
  component TextHover: Rectangle {
    required property bool hot
    anchors.fill: parent
    anchors.leftMargin: -Style.space(2)
    anchors.rightMargin: -Style.space(2)
    z: -1
    radius: Style.cornerRadius
    color: hot ? Style.hoverFillFor(panel.foreground, panel.foreground) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  }

  component TextTab: Controls.AbstractButton {
    id: part
    property bool grammatical: false
    required property bool current
    Accessible.role: Accessible.PageTab
    Accessible.selected: current
    Accessible.name: text
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    padding: 0
    topPadding: part.grammatical ? 0 : Style.space(4)
    bottomPadding: part.grammatical ? 0 : Style.space(6)
    // Reserve the bold width so switching tabs keeps each target in place.
    implicitWidth: Math.ceil(measure.advanceWidth)
    TextMetrics {
      id: measure
      text: part.text
      font.family: part.grammatical ? panel.headwordFont : panel.bookFont
      font.italic: part.grammatical
      font.pixelSize: part.grammatical ? Style.space(17) : panel.bodySize
      font.bold: true
    }
    contentItem: Label {
      lookupEnabled: false
      text: part.text
      font.family: part.grammatical ? panel.headwordFont : panel.bookFont
      font.italic: part.grammatical
      font.pixelSize: part.grammatical ? Style.space(17) : panel.bodySize
      font.bold: part.current
      color: part.current || part.hovered || part.visualFocus ? panel.foreground : panel.subdued
      wrapMode: Text.NoWrap
    }
    background: Rectangle {
      color: "transparent"
      TextHover { hot: part.hovered || part.visualFocus }
      border.width: part.visualFocus ? 1 : 0
      border.color: panel.subdued
      Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: part.current ? Style.space(2) : 1
        visible: !part.grammatical && (part.current || part.hovered)
        color: part.current ? panel.foreground : panel.divider
      }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(part)
  }

  component Relation: Flow {
    id: relation
    required property string title
    required property var words
    required property var targets
    visible: words.length > 0
    spacing: Style.space(4)
    Label {
      text: relation.title.replace(/:$/, "").toLocaleUpperCase()
      font.family: panel.bookFont
      font.pixelSize: Style.space(11)
      font.letterSpacing: Style.spaceReal(1)
      topPadding: Style.space(3)
      rightPadding: Style.space(4)
      font.variableAxes: ({ "wght": 650 })
    }
    Repeater {
      model: relation.words
      delegate: TermLink {
        required property int index
        required property string modelData
        word: relation.targets[modelData] || ""
        text: index + 1 < relation.words.length ? strings.t("relationTerm").arg(modelData) : modelData
        Accessible.name: modelData
        width: Math.min(implicitWidth, relation.width)
      }
    }
  }

  component TermLink: Label {
    id: term
    property string targetId: ""
    required property string word
    readonly property bool linked: word.length > 0
    lookupEnabled: !linked
    text: word
    font.family: panel.bookFont
    font.pixelSize: Style.space(14)
    TextHover { hot: term.linked && (pointer.hovered || term.activeFocus) }
    font.underline: linked && (pointer.hovered || activeFocus)
    color: panel.foreground
    activeFocusOnTab: linked
    Accessible.role: linked ? Accessible.Link : Accessible.StaticText
    Accessible.name: word
    function follow() { if (linked) panel.lookup(word, true, "", targetId) }
    Accessible.onPressAction: follow()
    Keys.onReturnPressed: follow()
    Keys.onEnterPressed: follow()
    Keys.onSpacePressed: follow()
    onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(term)
    HoverHandler {
      id: pointer
      enabled: term.linked
      cursorShape: Qt.PointingHandCursor
    }
    TapHandler { enabled: term.linked; onTapped: term.follow() }
  }

  component DetailHeading: SectionHeading {
    Layout.fillWidth: true
    font.family: panel.bookFont
    major: true
  }

  component UsageNote: ColumnLayout {
    id: usage
    required property var pair
    visible: !!pair.word
    spacing: Style.space(6)

    DetailHeading { title: strings.t("usage") }
    Label {
      id: note
      Layout.fillWidth: true
      textFormat: Text.StyledText
      font.family: panel.bookFont
      font.pixelSize: panel.bodySize
      linkColor: panel.foreground
      text: {
        let index = 0
        return Reading.escapeText(usage.pair.note || "").replace(/\[([^\]]+)\]/g, function(match, word) {
          return '<a href="' + index++ + '"><i>' + word + '</i></a>'
        })
      }
      onLinkActivated: function(link) { panel.lookup(usage.pair.terms[Number(link)], true) }
      HoverHandler {
        enabled: !!note.hoveredLink
        cursorShape: Qt.PointingHandCursor
      }
      activeFocusOnTab: true
      Accessible.role: Accessible.Link
      Accessible.name: (usage.pair.note || "").replace(/[\[\]]/g, "")
      Accessible.onPressAction: panel.lookup(usage.pair.word, true)
      Keys.onReturnPressed: panel.lookup(usage.pair.word, true)
      Keys.onEnterPressed: panel.lookup(usage.pair.word, true)
      onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(note)
      Rectangle {
        anchors.fill: parent
        visible: note.activeFocus
        color: "transparent"
        border.color: panel.subdued
      }
    }
    Repeater {
      model: usage.pair.examples || []
      delegate: RowLayout {
        required property string modelData
        Layout.fillWidth: true
        spacing: Style.space(6)
        Label { Layout.alignment: Qt.AlignTop; text: "•"; color: panel.subdued }
        Label {
          Layout.fillWidth: true
          textFormat: Text.StyledText
          text: Reading.escapeText(parent.modelData).replace(/\[([^\]]+)\]/, "<b>$1</b>")
          font.family: panel.bookFont
          font.pixelSize: panel.bodySize
        }
      }
    }
  }

  component RelatedTerms: ColumnLayout {
    id: related
    required property var sense
    readonly property var targets: sense.relationTargets || ({})
    visible: hasTerms
    readonly property bool hasTerms: (sense.synonyms || []).length > 0 || (sense.antonyms || []).length > 0 || (sense.seeAlso || []).length > 0
    spacing: Style.space(5)

    Relation {
      Layout.fillWidth: true
      title: strings.t("synonyms")
      words: related.sense.synonyms || []
      targets: related.targets
    }
    Relation {
      Layout.fillWidth: true
      title: strings.t("antonyms")
      words: related.sense.antonyms || []
      targets: related.targets
    }
    Relation {
      Layout.fillWidth: true
      title: strings.t("seeAlso")
      words: related.sense.seeAlso || []
      targets: related.targets
    }
  }

  component ExampleBlock: ColumnLayout {
    id: block
    required property var examples
    required property var sources
    visible: examples.length > 0
    spacing: Style.space(8)
    SectionHeading {
      Layout.fillWidth: true
      Layout.topMargin: Style.space(10)
      title: strings.tn(Reading.exampleHeading(block.examples, block.sources), block.examples.length)
    }
    Repeater {
      model: block.examples
      delegate: RowLayout {
        id: example
        required property string modelData
        Layout.fillWidth: true
        spacing: Style.space(6)
        Label {
          Layout.alignment: Qt.AlignTop
          text: "•"
          color: panel.subdued
          font.pixelSize: panel.bodySize
        }
        Label {
          Layout.fillWidth: true
          textFormat: Text.StyledText
          text: Reading.example(example.modelData, panel.readingEntry.exampleForms)
          font.family: panel.bookFont
          font.italic: true
          lineHeight: 1.08
          color: panel.foreground
          font.pixelSize: panel.bodySize
        }
      }
    }
  }

  component Definition: RowLayout {
    id: definition
    required property var sense
    property bool primary: false
    property int senseNumber: 0
    property bool explaining: false
    readonly property var relatedGloss: sense.glossReading &&
      (!Reading.explanation(sense) || sense.explanation.source === "lexcore-rule") ? sense.glossReading : ({})
    readonly property string explanationText: relatedGloss.definition || Reading.explanation(sense)
    readonly property var baseReading: sense.baseReading || ({})
    onSenseChanged: explaining = false
    spacing: Style.space(8)

    Label {
      Layout.alignment: Qt.AlignTop
      Layout.preferredWidth: Style.space(20)
      visible: definition.senseNumber > 0
      readonly property string numberText: Commons.I18n.formatNumber(definition.senseNumber)
      text: strings.t("senseMarker").arg(numberText)
      font.family: panel.bookFont
      font.pixelSize: panel.headingSize
      font.bold: true
      Accessible.name: strings.t("senseNumber").arg(numberText)
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(4)

      Label {
        Layout.fillWidth: true
        id: gloss
        readonly property string baseWord: definition.sense.baseWord || ""
        readonly property string wording: Reading.wording(definition.sense, definition.primary ? null : panel.firstSense)
        textFormat: baseWord ? Text.StyledText : Text.PlainText
        text: baseWord ? Reading.formGloss(wording, baseWord) : wording
        linkColor: panel.foreground
        function followBase() {
          if (baseWord) panel.lookup(baseWord, true, panel.activeContext, definition.baseReading.id)
        }
        onLinkActivated: followBase()
        HoverHandler {
          enabled: !!gloss.hoveredLink
          cursorShape: Qt.PointingHandCursor
        }
        activeFocusOnTab: !!baseWord
        Accessible.role: baseWord ? Accessible.Link : Accessible.StaticText
        Accessible.name: wording
        Accessible.onPressAction: followBase()
        Keys.onReturnPressed: followBase()
        Keys.onEnterPressed: followBase()
        onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(gloss)
        Rectangle {
          anchors.fill: parent
          visible: gloss.activeFocus
          color: "transparent"
          border.color: panel.subdued
        }
        font.family: panel.bookFont
        font.pixelSize: definition.primary ? Style.space(18) : panel.headingSize
        font.variableAxes: ({ "wght": definition.primary ? 550 : 500 })
      }
      TermLink {
        Layout.fillWidth: true
        readonly property var reference: definition.sense.reference || ({})
        word: reference.word || ""
        targetId: reference.id || ""
        visible: linked
        text: definition.sense.definition || ""
        textFormat: Text.PlainText
        Accessible.name: text
        font.italic: true
        font.pixelSize: panel.smallSize
        color: panel.subdued
      }
      Label {
        Layout.fillWidth: true
        visible: !!text
        text: (definition.sense.usageLabels || definition.sense.tags || []).join(", ")
        font.family: panel.bookFont
        font.italic: true
        color: panel.subdued
        font.pixelSize: panel.smallSize
      }
      ColumnLayout {
        Layout.fillWidth: true
        visible: definition.primary && !!definition.baseReading.preview
        spacing: Style.space(3)
        Label {
          Layout.fillWidth: true
          text: strings.t("possibleMeaning")
          color: panel.subdued
          font.family: panel.bookFont
          font.italic: true
          font.pixelSize: panel.smallSize
        }
        Label {
          Layout.fillWidth: true
          text: definition.baseReading.definition || ""
          textFormat: Text.PlainText
          font.family: panel.bookFont
          font.pixelSize: panel.bodySize
        }
      }
      Action {
        visible: !!definition.explanationText
        horizontalPadding: 0
        foreground: panel.subdued
        text: definition.explaining ? strings.t("hideExplanation")
          : definition.relatedGloss.word ? strings.t("glossHelp").arg(definition.relatedGloss.word)
          : strings.t("explainSimply")
        onClicked: definition.explaining = !definition.explaining
      }
      TermLink {
        Layout.fillWidth: true
        word: definition.relatedGloss.word || ""
        targetId: definition.relatedGloss.id || ""
        Accessible.name: text
        visible: definition.explaining && !!text
        text: definition.explanationText
        font.family: panel.bookFont
        font.pixelSize: panel.headingSize
        font.italic: true
      }
      ExampleBlock {
        Layout.fillWidth: true
        sources: definition.sense.exampleSources || ({})
        examples: (definition.sense.examples || []).slice(0, 3)
      }
      Label {
        id: alternative
        Layout.fillWidth: true
        Layout.topMargin: Style.space(8)
        readonly property bool eligible: definition.primary && !!panel.activeContext &&
          !panel.detailsOpen && !panel.result.expression
        readonly property var form: eligible ? Reading.formAlternative(panel.groups, panel.firstGroup, definition.sense.id) : null
        readonly property string wording: form ? strings.t("verbForm").arg(form.word)
          : eligible ? Reading.alternative(panel.firstGroup, definition.sense.id) : ""
        visible: !!wording
        font.family: panel.bookFont
        font.pixelSize: panel.bodySize
        color: panel.subdued
        linkColor: panel.foreground
        textFormat: Text.StyledText
        text: visible ? "<i>" + Reading.escapeText(strings.t("alsoPossible")) + "</i>  <a href='next'>" +
          Reading.escapeText(wording) + "</a>" : ""
        function follow() {
          if (!visible || !wording) return
          if (form) panel.selectGroup(form.index)
          else {
            const index = Reading.alternativeIndex(panel.firstGroup, definition.sense.id)
            if (index > 0) panel.stepSense(index - panel.senseIndex)
          }
        }
        onLinkActivated: follow()
        activeFocusOnTab: true
        Accessible.role: Accessible.Link
        Accessible.name: strings.t("alsoPossible") + " " + wording
        Accessible.onPressAction: follow()
        Keys.onReturnPressed: follow()
        Keys.onEnterPressed: follow()
        onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(alternative)
        HoverHandler {
          enabled: !!alternative.hoveredLink
          cursorShape: Qt.PointingHandCursor
        }
        Rectangle {
          anchors.fill: parent
          visible: alternative.activeFocus
          color: "transparent"
          border.color: panel.subdued
        }
      }
      ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(12)
        spacing: Style.space(5)
        visible: definition.primary && !panel.detailsOpen && (synonymRow.words.length > 0 || !!compareRow.partner)
        Relation {
          id: synonymRow
          Layout.fillWidth: true
          title: strings.t("synonyms")
          words: (definition.sense.synonyms || []).slice(0, 3)
          targets: definition.sense.relationTargets || ({})
        }
        Relation {
          id: compareRow
          readonly property string partner: panel.capitalizedEntry ? "" : (panel.result.confused || {}).word || ""
          Layout.fillWidth: true
          title: strings.t("compare")
          words: partner ? [partner] : []
          targets: ({[partner]: partner})
        }
      }
      ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(5)
        visible: terms.hasTerms && (!definition.primary || panel.detailsOpen)
        spacing: Style.space(8)
        DetailHeading {
          visible: definition.primary
          title: strings.t("relatedWords")
        }
        RelatedTerms {
          id: terms
          Layout.fillWidth: true
          sense: definition.sense
        }
      }
      PronunciationList {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(14)
        primary: definition.primary
        regions: definition.sense.regions || []
      }
    }
  }

  component PronunciationList: ColumnLayout {
    id: pronunciationList
    required property bool primary
    required property var regions
    property string displayedWord: panel.readingEntry.word || ""
    readonly property var pending: fallback.target && fallback.target.ownerList === pronunciationList ? fallback.target : null
    visible: regions.length > 0
    spacing: Style.space(4)

    Flow {
      id: pronunciations
      Layout.fillWidth: true
      spacing: Style.space(16)
      Repeater {
        model: pronunciationList.regions
        delegate: PronunciationItem {
          required property var modelData
          regional: modelData
          ownerList: pronunciationList
          width: Math.min(Math.ceil(implicitWidth), pronunciations.width)
        }
      }
    }
    Label {
      Layout.fillWidth: true
      visible: !!pronunciationList.pending
      text: pronunciationList.pending
        ? strings.t((fallback.failed ? "failed." : "missing.") + pronunciationList.pending.regional.region)
        : ""
      Accessible.role: Accessible.StaticText
      color: panel.subdued
    }
  }

  component PronunciationLine: Label {
    id: line
    lookupEnabled: false
    Layout.fillWidth: true
    Layout.preferredWidth: Math.ceil(implicitWidth)
    Layout.maximumWidth: Layout.preferredWidth
    wrapMode: Text.NoWrap
    elide: Text.ElideRight
    fontSizeMode: Text.HorizontalFit
    minimumPixelSize: Style.space(10)
    Controls.ToolTip.visible: truncated && fullTextHover.hovered
    Controls.ToolTip.text: text
    Controls.ToolTip.delay: 400

    HoverHandler {
      id: fullTextHover
      enabled: line.truncated
    }
  }

  component PronunciationItem: RowLayout {
    id: pronunciation
    required property var regional
    required property Item ownerList
    readonly property bool available: !!regional.recording && panel.readingEntry.audio === true
    readonly property bool playing: speech.running && (fallback.playing === pronunciation ||
      (panel.speakingRegion === regional.region && ownerList.primary))
    readonly property bool pending: fallback.target === pronunciation
    readonly property string playbackLabel: strings.t((pending ? "youtube." : available ? "play." : "noRecording.") + regional.region)
    spacing: Style.space(5)

    Item {
      Layout.alignment: Qt.AlignVCenter
      implicitWidth: audioButton.implicitWidth
      implicitHeight: audioButton.implicitHeight
      opacity: pronunciation.pending || pronunciation.available || pronunciation.playing ? 1 : 0.46
      Action {
        id: audioButton
        enabled: !speech.running
        property real pulse: 1
        opacity: pronunciation.playing && !Style.reduceMotion ? pulse : 1
        SequentialAnimation on pulse {
          running: pronunciation.playing && !Style.reduceMotion
          loops: Animation.Infinite
          NumberAnimation { from: 1; to: 0.42; duration: 360 }
          NumberAnimation { from: 0.42; to: 1; duration: 360 }
        }
        iconText: "\u2003"
        iconSize: Style.space(15)
        text: pronunciation.pending ? "󰏌" : "󰕾"
        fontFamily: Style.font.family
        fontSize: Style.space(12)
        leftAlign: true
        horizontalPadding: 0
        verticalPadding: 0
        tooltipText: pronunciation.playbackLabel + (pronunciation.ownerList.primary ? "\n" + strings.t("speak." + pronunciation.regional.region) : "")
        Accessible.name: pronunciation.playing ? strings.t("playing").arg(pronunciation.regional.region) : pronunciation.playbackLabel
        onClicked: {
          if (fallback.activate(pronunciation, pronunciation.available)) {
            speech.command = ["python3", panel.backend, "play", pronunciation.regional.recording]
            speech.running = true
          }
        }
      }
      // Keep the flag outside the control’s grayscale focus and hover layer.
      Text {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, (audioButton.iconSize - width) / 2)
        text: pronunciation.regional.region === "UK" ? "🇬🇧" : "🇺🇸"
        font.pixelSize: Style.space(14)
        Accessible.ignored: true
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0
      PronunciationLine {
        id: spelling
        visible: isAlternate
        readonly property bool isAlternate: text !== pronunciation.ownerList.displayedWord

        function openEntry() {
          if (isAlternate) panel.lookup(text, true)
        }

        text: pronunciation.regional.spelling
        TextHover { hot: spelling.isAlternate && (spellingHover.hovered || spelling.activeFocus) }
        font.underline: isAlternate && (spellingHover.hovered || activeFocus)
        activeFocusOnTab: isAlternate
        Accessible.role: isAlternate ? Accessible.Link : Accessible.StaticText
        Accessible.name: text
        Accessible.onPressAction: openEntry()
        Keys.onReturnPressed: openEntry()
        Keys.onEnterPressed: openEntry()
        Keys.onSpacePressed: openEntry()
        onActiveFocusChanged: {
          if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(spelling)
        }

        HoverHandler {
          id: spellingHover
          enabled: spelling.isAlternate
          cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
          enabled: spelling.isAlternate
          onTapped: spelling.openEntry()
        }
      }
      PronunciationLine {
        visible: !!pronunciation.regional.ipa
        text: [pronunciation.regional.ipa || ""].concat(pronunciation.regional.ipaAlternatives || []).join(", ")
        color: panel.subdued
        font.pixelSize: Style.space(12)
      }
    }
  }

  component ResultsWheel: WheelHandler {
    id: resultsWheel
    required property Flickable view
    enabled: view.interactive
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    orientation: Qt.Vertical
    target: null

    onWheel: function(event) {
      const pixels = event.pixelDelta.y
      const angle = event.angleDelta.y
      // Wayland can provide pixels alongside the angle for the same wheel notch.
      const fullNotch = angle !== 0 && angle % 120 === 0 && (pixels === 0 || Math.abs(pixels - angle / 8) <= 1)
      const delta = pixels && !fullNotch
        ? pixels * Style.touchpadScrollFactor * 1.65
        : angle / 120 * Style.space(156)
      if (delta === 0) {
        event.accepted = false
        return
      }
      view.moveBy(-delta)
      event.accepted = true
    }
  }

  content: ColumnLayout {
    id: body
    TextEdit {
      id: hitLayout
      visible: false
      enabled: false
      readOnly: true
      padding: 0
      wrapMode: TextEdit.Wrap
    }
    function lookupAt(label, x, y) {
      hitLayout.width = label.width
      hitLayout.font = label.font
      hitLayout.textFormat = label.textFormat === Text.PlainText ? TextEdit.PlainText : TextEdit.RichText
      hitLayout.text = label.text
      let i = hitLayout.positionAt(x, y)
      if (i < 0) return
      let caret = hitLayout.positionToRectangle(i)
      if (x < caret.x || y < caret.y) --i
      if (i < 0 || i >= hitLayout.length) return
      caret = hitLayout.positionToRectangle(i)
      const next = hitLayout.positionToRectangle(i + 1)
      if (y < caret.y || y >= caret.y + caret.height || x < caret.x ||
          (next.y === caret.y ? x > next.x : x > caret.x + label.font.pixelSize)) return
      const hit = Reading.at(hitLayout.getText(0, hitLayout.length), i)
      if (hit) panel.lookup(hit.word, true, hit.context)
    }

    property alias searchField: field
    property alias offset: scroll.contentY
    readonly property real viewportHeight: scroll.height
    function fadeSuggestions() {
      if (panel.opened && !Style.reduceMotion) suggestionFade.restart()
    }
    NumberAnimation {
      id: suggestionFade
      target: wordList
      property: "opacity"
      from: 0.55
      to: 1
      duration: Style.duration(110)
    }
    function restoreOffset(value) {
      restoreTimer.value = value || 0
      restoreTimer.restart()
    }
    // Wait for the expanded details loader and the panel resize to settle.
    Timer {
      id: restoreTimer
      property real value: 0
      interval: 50
      onTriggered: scroll.moveBy(value - scroll.contentY)
    }
    function fadeEntry() {
      if (panel.opened && !Style.reduceMotion) entryFade.restart()
    }
    NumberAnimation {
      id: entryFade
      target: entry
      property: "opacity"
      from: 0.72
      to: 1
      duration: Style.duration(100)
    }
    Shortcut { sequence: "Ctrl+U"; enabled: panel.opened; onActivated: panel.offlineSpeech("UK") }
    Shortcut { sequence: "Ctrl+Shift+U"; enabled: panel.opened; onActivated: panel.offlineSpeech("US") }
    Shortcut { sequence: "Ctrl+L"; enabled: panel.opened; onActivated: { field.forceActiveFocus(); field.selectAll() } }
    Shortcut { sequence: "Ctrl+D"; enabled: panel.opened && !!panel.readingEntry.key && !panel.libraryOpen; onActivated: panel.toggleBookmark() }
    Shortcut { sequence: "Ctrl+C"; enabled: panel.opened && !!panel.result.key && !panel.libraryOpen && !field.selectedText; onActivated: panel.copyDefinition() }
    Shortcut { sequence: "Alt+Up"; enabled: panel.canStep; onActivated: panel.stepSense(-1) }
    Shortcut { sequence: "Alt+Down"; enabled: panel.canStep; onActivated: panel.stepSense(1) }
    Shortcut { sequence: "Alt+Left"; enabled: panel.opened; onActivated: panel.moveTrail(-1) }
    Shortcut { sequence: "Alt+Right"; enabled: panel.opened; onActivated: panel.moveTrail(1) }

    function revealFocusedAction(action) {
      if (!scroll.interactive) return
      let ancestor = action.parent
      while (ancestor && ancestor !== results) ancestor = ancestor.parent
      if (ancestor !== results) return

      const margin = Style.space(4)
      const top = action.mapToItem(scroll.contentItem, 0, 0).y
      const bottom = top + action.height
      if (top - margin < scroll.contentY) {
        scroll.moveBy(top - margin - scroll.contentY)
      } else if (bottom + margin > scroll.contentY + scroll.height) {
        scroll.moveBy(bottom + margin - scroll.contentY - scroll.height)
      }
    }

    spacing: Style.space(8)
    Keys.onEscapePressed: panel.escapeSearch()
    Keys.onPressed: function(event) {
      if (!scroll.interactive || (event.key !== Qt.Key_PageDown && event.key !== Qt.Key_PageUp)) return
      const direction = event.key === Qt.Key_PageDown ? 1 : -1
      scroll.moveBy(direction * scroll.height * 0.82)
      event.accepted = true
    }

    ColumnLayout {
      id: controls
      Layout.fillWidth: true
      spacing: body.spacing

      ResultsWheel { view: scroll }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(4)
        Layout.leftMargin: panel.inset
        Layout.rightMargin: panel.inset
        Item {
          Layout.fillWidth: true
          implicitHeight: Style.space(32)
          TextField {
            id: field
            selectionTint: Qt.alpha(panel.foreground, 0.18)
            anchors.fill: parent
            horizontalPadding: Style.space(8)
            trailingPadding: searchButton.width + (clearSearch.visible ? clearSearch.width : 0) + Style.space(6)
            font.pixelSize: panel.smallSize
            background: Rectangle {
              color: "transparent"
              border.width: Style.space(1)
              border.color: field.activeFocus ? panel.subdued : panel.divider
            }
            foreground: panel.foreground
            accent: panel.foreground
            font.family: panel.readingFont
            placeholderText: strings.t(panel.libraryOpen ? panel.libraryView + ".placeholder" : "placeholder")
            Accessible.name: placeholderText
            text: panel.practicing ? "" : panel.libraryOpen ? panel.libraryFilter : panel.searchValue
            maximumLength: 1024
            selectByMouse: true
            Keys.onEscapePressed: panel.escapeSearch()
            Keys.onDownPressed: function(event) { event.accepted = panel.changeCandidate(1) }
            Keys.onUpPressed: function(event) { event.accepted = panel.changeCandidate(-1) }
            onAccepted: panel.submitSearch(text)
            onTextEdited: panel.edit(text)
            onActiveFocusChanged: if (activeFocus && !text && !panel.result.word && panel.opened) panel.recent()
            TapHandler { onTapped: if (!field.text) panel.recent() }
            Controls.ToolTip.visible: hovered && !activeFocus && !clearSearch.hot && !searchButton.hot
            Controls.ToolTip.delay: 600
            Controls.ToolTip.text: panel.shortcut("focusSearch", "Ctrl+L")
          }
          Action {
            id: clearSearch
            anchors.right: searchButton.left
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height - Style.space(6)
            width: Style.space(24)
            visible: field.length > 0
            text: "×"
            fontSize: Style.space(17)
            horizontalPadding: 0
            verticalPadding: 0
            tooltipText: panel.shortcut("clearSearch", "Esc")
            onClicked: {
              panel.edit("")
              field.forceActiveFocus()
            }
          }
          Action {
            id: searchButton
            visible: !panel.practicing
            anchors.right: parent.right
            anchors.rightMargin: Style.space(3)
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(24)
            height: parent.height - Style.space(6)
            horizontalPadding: 0
            verticalPadding: 0
            iconText: "󰍉"
            tooltipText: panel.shortcut("search", "Enter")
            onClicked: panel.submitSearch(field.text)
          }
        }
        Action {
          opacity: enabled ? 1 : 0.35
          enabled: panel.trailIndex > 0 || !!panel.draftEntry
          iconText: Commons.I18n.rightToLeft ? "󰁔" : "󰁍"
          tooltipText: panel.shortcut("previous", "Alt+Left")
          onClicked: panel.moveTrail(-1)
        }
        Action {
          opacity: enabled ? 1 : 0.35
          enabled: panel.trailIndex < panel.trail.length - 1
          iconText: Commons.I18n.rightToLeft ? "󰁍" : "󰁔"
          tooltipText: panel.shortcut("next", "Alt+Right")
          onClicked: panel.moveTrail(1)
        }
        Action {
          text: strings.t(panel.libraryOpen ? "done" : "library")
          Layout.preferredWidth: Math.max(libraryWidth.advanceWidth, doneWidth.advanceWidth) + Style.space(16)
          TextMetrics { id: libraryWidth; text: strings.t("library"); font.family: panel.readingFont; font.pixelSize: Style.font.body }
          TextMetrics { id: doneWidth; text: strings.t("done"); font.family: panel.readingFont; font.pixelSize: Style.font.body }
          onClicked: panel.toggleLibrary()
        }
      }

      Label {
        Layout.fillWidth: true
        Layout.leftMargin: panel.inset
        visible: (!panel.libraryOpen && !!panel.previewDefinition) ||
                 (!!panel.statusKey && !(panel.statusKey === "loading" && panel.loadingDelay.running) && (!panel.libraryOpen || panel.statusKey === "error"))
        text: panel.previewDefinition ? strings.t("checkingContext") : panel.statusKey ? strings.t(panel.statusKey) : ""
        color: panel.subdued
      }
      Label {
        Layout.fillWidth: true
        Layout.leftMargin: panel.inset
        Layout.rightMargin: panel.inset
        visible: !panel.libraryOpen && !!panel.previewDefinition
        text: panel.previewDefinition
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        maximumLineCount: 4
        elide: Text.ElideRight
        font.family: panel.bookFont
        font.pixelSize: panel.bodySize
      }
      Label {
        Layout.fillWidth: true
        Layout.leftMargin: panel.inset
        Layout.rightMargin: panel.inset
        visible: !panel.libraryOpen && !!panel.result.query && !panel.result.word
        font.family: panel.bookFont
        font.pixelSize: panel.bodySize
        text: strings.t(panel.candidates.length ? "noMatchSuggestions" : "noMatch").arg(panel.result.query || "")
      }

      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: panel.inset
        visible: panel.libraryOpen
        spacing: Style.space(16)

        Repeater {
          model: ["history", "saved"]
          delegate: TextTab {
            required property string modelData
            text: strings.t(modelData)
            current: panel.libraryView === modelData
            onClicked: { panel.libraryView = modelData; field.forceActiveFocus() }
          }
        }
        Item { Layout.fillWidth: true }
        Action {
          Layout.rightMargin: panel.inset
          visible: panel.libraryView === "saved" && panel.libraryWords.length > 0
          text: strings.t(panel.practicing ? "endRound" : "practice")
          tooltipText: panel.practicing ? panel.shortcut("endRound", "Esc") : strings.t("practiceHint")
          onClicked: {
            if (panel.practicing) panel.endRound()
            else panel.beginRound()
            field.forceActiveFocus()
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: panel.inset
        Layout.rightMargin: panel.inset
        visible: panel.libraryOpen && panel.libraryView === "history" && panel.libraryData.history !== undefined
        spacing: Style.space(8)
        Action {
          visible: !panel.confirmClear
          horizontalPadding: 0
          text: strings.t(panel.historyEnabled ? "historyOff" : "historyOn")
          tooltipText: strings.t(panel.historyEnabled ? "historyOffHint" : "historyOnHint")
          onClicked: {
            panel.enqueue(panel.historyEnabled ? "disableHistory" : "enableHistory", "")
            field.forceActiveFocus()
          }
        }
        Label {
          visible: panel.confirmClear
          Layout.fillWidth: true
          wrapMode: Text.WordWrap
          text: strings.t("clearHistoryPrompt")
          color: panel.foreground
        }
        Item { visible: !panel.confirmClear; Layout.fillWidth: true }
        Action {
          visible: panel.confirmClear
          text: strings.t("confirmHistory")
          onClicked: {
            panel.confirmClear = false
            panel.enqueue("clearHistory", "")
            field.forceActiveFocus()
          }
        }
        Action {
          visible: (panel.libraryData.history || []).length > 0
          text: strings.t(panel.confirmClear ? "cancelHistory" : "clearHistory")
          onClicked: {
            panel.confirmClear = !panel.confirmClear
            field.forceActiveFocus()
          }
        }
      }
    }

    Flickable {
      id: scroll
      readonly property real scrollbarGutter: Style.space(16)
      readonly property real availableViewportHeight: Math.max(0,
        (panel.availableCardHeight || Style.space(650)) - panel.verticalContentInset - controls.implicitHeight - body.spacing)
      readonly property bool expandingEntry: !panel.libraryOpen && panel.detailsOpen
      readonly property real viewportLimit: expandingEntry ? availableViewportHeight
        : Math.min(Style.space(560), availableViewportHeight)
      Layout.fillWidth: true
      readonly property real suggestionHeight: Style.space(338)
      readonly property bool home: panel.showingRecent && !panel.libraryOpen
      Layout.preferredHeight: Math.min(viewportLimit, Math.max(contentHeight,
        panel.browsingSuggestions ? Math.max(panel.homeViewport, suggestionHeight)
        : home || panel.practicing ? suggestionHeight : 0))
      visible: contentHeight > 0
      contentWidth: width
      contentHeight: results.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height + 1
      clip: true

      function moveBy(delta) {
        const bottom = originY + Math.max(0, contentHeight - height)
        if (flicking) cancelFlick()
        contentY = Math.max(originY, Math.min(bottom, contentY + delta))
      }

      ResultsWheel { view: scroll }

      Controls.ScrollBar.vertical: Controls.ScrollBar {
        id: scrollbar
        width: Style.space(12)
        x: scroll.LayoutMirroring.enabled ? 0 : scroll.width - width
        padding: Style.space(2)
        minimumSize: Math.min(1, Style.space(32) / Math.max(height, 1))
        policy: scroll.interactive ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
        interactive: true
        Accessible.name: strings.t("scrollResults")

        background: Rectangle {
          radius: width / 2
          color: Qt.alpha(panel.foreground, 0.10)
        }
        contentItem: Rectangle {
          radius: width / 2
          color: Qt.alpha(panel.foreground, scrollbar.pressed ? 0.68 : scrollbar.hovered ? 0.54 : 0.40)
        }
      }

      Connections {
        target: panel
        function onResultChanged() { restoreTimer.stop(); scroll.contentY = 0 }
        function onRoundStatusChanged() { scroll.contentY = 0 }
        function onLibraryFilterChanged() { scroll.contentY = 0 }
        function onLibraryOpenChanged() { restoreTimer.stop(); scroll.contentY = 0 }
        function onLibraryViewChanged() { panel.candidateIndex = -1; panel.libraryLimit = 60; scroll.contentY = 0 }
      }

      ColumnLayout {
        id: results
        x: scroll.LayoutMirroring.enabled && scroll.interactive ? scroll.scrollbarGutter : 0
        width: Math.max(1, scroll.width - (scroll.interactive ? scroll.scrollbarGutter : 0))
        spacing: Style.space(7)

        ColumnLayout {
          Layout.fillWidth: true
          Layout.leftMargin: panel.inset
          Layout.rightMargin: panel.inset
          Layout.topMargin: Style.space(16)
          visible: panel.showingRecent && !panel.libraryOpen && !!panel.daily.key
          spacing: Style.space(6)

          SectionHeading { title: strings.t("daily") }
          RowLayout {
            Layout.fillWidth: true
            Label {
              Layout.fillWidth: true
              text: panel.daily.word || ""
              font.family: panel.headwordFont
              font.pixelSize: Style.space(38)
              font.bold: true
            }
            Action {
              iconText: panel.daily.saved ? "󰃀" : "󰃃"
              tooltipText: strings.t(panel.daily.saved ? "remove" : "save")
              onClicked: panel.toggleBookmark()
            }
          }
          Label {
            text: panel.daily.pos ? panel.posLabel(panel.daily.pos).toLocaleLowerCase() : ""
            font.family: panel.headwordFont
            font.pixelSize: Style.space(17)
            font.italic: true
            color: panel.subdued
          }
          Label {
            Layout.fillWidth: true
            text: panel.daily.definition || ""
            font.family: panel.bookFont
            font.pixelSize: Style.space(18)
            font.weight: Font.Medium
          }
          ExampleBlock {
            Layout.fillWidth: true
            sources: panel.daily.exampleSources || ({})
            examples: panel.daily.examples || []
          }
          PronunciationList {
            Layout.fillWidth: true
            Layout.topMargin: Style.space(10)
            primary: true
            regions: panel.daily.regions || []
          }
          Action {
            Layout.topMargin: Style.space(10)
            horizontalPadding: 0
            text: strings.t("readEntry")
            onClicked: panel.lookup(panel.daily.key, true)
          }
        }

        ColumnLayout {
          id: practiceView
          readonly property var card: panel.roundCards[0] || ({})
          readonly property bool ready: panel.roundStatus === "ready" && !!card.word
          Layout.fillWidth: true
          Layout.leftMargin: panel.inset
          Layout.rightMargin: panel.inset
          Layout.topMargin: Style.space(16)
          visible: panel.practicing
          spacing: Style.space(10)

          Label {
            Layout.fillWidth: true
            color: panel.subdued
            lookupEnabled: false
            text: practiceView.ready ? [
              strings.t("roundRemaining").arg(panel.roundCards.length),
              practiceView.card.pos ? panel.posLabel(practiceView.card.pos).toLocaleLowerCase() : "",
              practiceView.card.source === "lexcore-ai" ? strings.t("aiClue") : ""
            ].filter(Boolean).join("  ·  ")
              : panel.roundStatus && panel.roundStatus !== "ready" ? strings.t(panel.roundStatus) : ""
          }
          Label {
            Layout.fillWidth: true
            visible: practiceView.ready && !panel.revealed
            text: strings.t(practiceView.card.sentence ? "missingWord" : "recallWord")
            lookupEnabled: false
          }
          Label {
            Layout.fillWidth: true
            visible: practiceView.ready
            font.family: panel.bookFont
            font.pixelSize: panel.revealed ? panel.headingSize : panel.bodySize
            font.bold: panel.revealed
            text: panel.revealed ? practiceView.card.word || ""
              : panel.hintShown && practiceView.card.hint ? practiceView.card.hint : practiceView.card.clue || ""
          }
          Label {
            Layout.fillWidth: true
            visible: practiceView.ready && panel.revealed
            text: visible ? practiceView.card.definition || "" : ""
            font.family: panel.bookFont
            font.pixelSize: panel.bodySize
          }
          Label {
            Layout.fillWidth: true
            visible: practiceView.ready && panel.revealed && !!practiceView.card.sentence
            text: visible ? "•  " + practiceView.card.sentence : ""
            font.family: panel.bookFont
            font.pixelSize: panel.bodySize
            font.italic: true
            color: panel.subdued
          }
          RowLayout {
            visible: panel.roundStatus !== "loading"
            spacing: Style.space(18)
            Action {
              horizontalPadding: 0
              text: strings.t(!practiceView.ready ? "backToSaved" : panel.revealed ? "gotIt" : "reveal")
              onClicked: panel.advanceRound(false)
            }
            Action {
              id: hintControl
              visible: practiceView.ready && !panel.revealed && !!practiceView.card.hint
              horizontalPadding: 0
              text: strings.t(panel.hintShown ? "hideHint" : "showHint")
              onClicked: {
                panel.hintShown = !panel.hintShown
                if (panel.search) panel.search.forceActiveFocus()
              }
            }
            Action {
              visible: practiceView.ready && panel.revealed
              horizontalPadding: 0
              text: strings.t("again")
              onClicked: panel.advanceRound(true)
            }
          }
        }

        ColumnLayout {
          id: wordList
          FontMetrics {
            id: wordMetrics
            font.family: panel.bookFont
            font.pixelSize: panel.headingSize
            font.weight: Font.Bold
          }
          // Keep the grammar column steady for ordinary prefixes. Long terms can
          // still take more space when needed.
          readonly property real columnWidth: Math.min(width * 0.64,
            Math.max(panel.browsingSuggestions ? width * 0.40 : 0,
              Math.ceil(panel.candidates.reduce((w, term) => Math.max(w, wordMetrics.advanceWidth(term)), 0)) + Style.space(2)))
          Layout.fillWidth: true
          Layout.leftMargin: panel.inset
          Layout.rightMargin: panel.inset
          visible: !panel.practicing && (panel.libraryOpen || panel.browsingSuggestions || panel.candidates.length > 0)
          enabled: panel.libraryOpen || panel.candidateQuery === panel.searchValue
          spacing: Style.space(1)
          SectionHeading {
            Layout.fillWidth: true
            Layout.topMargin: Style.space(16)
            Layout.bottomMargin: Style.space(7)
            visible: !panel.libraryOpen && !panel.result.query
            title: strings.t(panel.showingRecent ? "recent" : panel.reverseMode ? "byMeaning" : "suggestions")
          }
          Label {
            Layout.fillWidth: true
            visible: panel.libraryOpen && panel.libraryData[panel.libraryView] !== undefined && panel.libraryWords.length === 0
            text: strings.t(panel.libraryFilter.trim() ? "filterEmpty"
              : panel.libraryView === "history" && !panel.historyEnabled ? "historyDisabled" : panel.libraryView + ".empty")
            font.family: panel.bookFont
            color: panel.subdued
          }
          Label {
            Layout.fillWidth: true
            visible: panel.browsingSuggestions && !panel.candidates.length
            text: strings.t(panel.reverseMode ? panel.candidateHint || "describeWord" : "noSuggestions")
            lookupEnabled: false
            font.family: panel.bookFont
            color: panel.subdued
          }
          Repeater {
            model: panel.libraryOpen ? panel.libraryWords.slice(0, panel.libraryLimit) : panel.candidates
            delegate: Controls.AbstractButton {
              id: suggestion
              required property string modelData
              required property int index
              readonly property string parts: panel.libraryOpen ? "" : (panel.candidateParts[modelData] || [])
                .map(pos => panel.posLabel(pos).toLocaleLowerCase()).join(", ")
              readonly property bool selected: panel.candidateIndex === index
              readonly property bool marked: selected || visualFocus || (hovered && panel.candidateIndex < 0)
              Layout.fillWidth: true
              implicitHeight: Style.space(32)
              padding: 0
              readonly property bool canForget: panel.libraryOpen ? panel.libraryView === "history" : panel.showingRecent
              rightPadding: canForget ? Style.space(30) : 0
              Action {
                id: removeHistory
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: suggestion.canForget && (suggestion.hovered || suggestion.visualFocus || suggestion.selected || hot || activeFocus)
                width: Style.space(26)
                height: Style.space(26)
                horizontalPadding: 0
                verticalPadding: 0
                text: "×"
                fontSize: Style.space(19)
                tooltipText: strings.t("forget").arg(suggestion.modelData)
                onClicked: {
                  field.forceActiveFocus()
                  panel.enqueue("forget", suggestion.modelData)
                }
              }
              hoverEnabled: true
              focusPolicy: Qt.StrongFocus
              Accessible.name: modelData
              Accessible.description: parts
              Accessible.selected: selected
              onSelectedChanged: if (selected) Qt.callLater(function() { body.revealFocusedAction(suggestion) })
              onActiveFocusChanged: if (activeFocus) body.revealFocusedAction(suggestion)
              onClicked: panel.openCandidate(modelData)
              Keys.onReturnPressed: clicked()
              Keys.onEnterPressed: clicked()
              HoverHandler { cursorShape: Qt.PointingHandCursor }
              background: Item {
                TextHover { hot: suggestion.hovered || suggestion.visualFocus }
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.left: parent.left
                  anchors.leftMargin: -Style.space(9)
                  width: Style.space(3)
                  height: width
                  radius: width / 2
                  color: panel.foreground
                  visible: suggestion.marked
                }
              }
              contentItem: RowLayout {
                spacing: Style.space(8)
                Label {
                  Layout.alignment: Qt.AlignBaseline
                  lookupEnabled: false
                  Layout.fillWidth: panel.libraryOpen
                  Layout.minimumWidth: panel.libraryOpen ? 0 : wordList.columnWidth
                  Layout.maximumWidth: panel.libraryOpen ? suggestion.availableWidth : wordList.columnWidth
                  textFormat: Text.StyledText
                  text: Reading.prefix(suggestion.modelData, panel.libraryOpen ? panel.libraryFilter : panel.result.query ? "" : panel.candidateQuery)
                  font.family: panel.bookFont
                  font.pixelSize: panel.headingSize
                  font.weight: panel.showingRecent && !panel.libraryOpen ? Font.DemiBold : Font.Normal
                  font.underline: suggestion.hovered || suggestion.visualFocus
                  wrapMode: Text.NoWrap
                  elide: Text.ElideRight
                }
                Label {
                  Layout.alignment: Qt.AlignBaseline
                  Layout.fillWidth: true
                  lookupEnabled: false
                  visible: !panel.libraryOpen
                  text: panel.reverseMode ? panel.candidateDefinitions[suggestion.modelData] || suggestion.parts : suggestion.parts
                  font.family: panel.bookFont
                  font.pixelSize: panel.smallSize
                  font.italic: true
                  color: panel.subdued
                  wrapMode: Text.NoWrap
                  elide: Text.ElideRight
                }

              }
            }
          }
          Action {
            visible: panel.libraryOpen && panel.libraryWords.length > panel.libraryLimit
            text: strings.t("showMore")
            onClicked: panel.libraryLimit += 60
          }
          Label {
            Layout.topMargin: Style.space(8)
            visible: !panel.libraryOpen && !panel.showingRecent && panel.candidates.length > 0
            Layout.fillWidth: true
            text: strings.t("guide")
            font.pixelSize: Style.space(11)
            color: panel.subdued
          }
        }

        ColumnLayout {
          id: entry
          Layout.fillWidth: true
          Layout.leftMargin: panel.inset
          Layout.rightMargin: panel.inset
          visible: !panel.libraryOpen && !!panel.result.word
          Layout.topMargin: Style.space(16)
          spacing: Style.space(4)
          RowLayout {
            Layout.fillWidth: true
            Label {
              Layout.alignment: Qt.AlignBaseline
              Layout.maximumWidth: Math.max(Style.space(95), entry.width - Style.space(50))
              text: panel.firstGroup.spelling || panel.result.word || ""
              font.family: panel.headwordFont
              font.pixelSize: Style.space(38)
              font.bold: true
            }
            Item { Layout.fillWidth: true }
            Action {
              iconText: panel.bookmarked ? "󰃀" : "󰃃"
              tooltipText: panel.notice ? "" : panel.shortcut(panel.bookmarked ? "remove" : "save", "Ctrl+D")
              Controls.ToolTip.visible: !!panel.notice && visible && panel.opened
              Controls.ToolTip.text: panel.notice
              Accessible.name: strings.t(panel.bookmarked ? "remove" : "save")
              onClicked: panel.toggleBookmark()
            }
          }
          Label {
            Layout.fillWidth: true
            visible: !!panel.result.key && panel.result.key !== panel.result.query
            text: (panel.result.correction || panel.result.match === "spacing") ? strings.t("corrected").arg(panel.result.word || "").arg(panel.result.query || "") : strings.t("base").arg(panel.result.query || "")
            color: panel.subdued
          }
          Label {
            Layout.fillWidth: true
            visible: !!panel.result.contextLimited
            text: strings.t("contextLimited")
            wrapMode: Text.Wrap
            color: panel.subdued
          }
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(4)
            Label {
              Layout.fillWidth: true
              visible: panel.groups.length === 1
              text: visible ? panel.posLabel(panel.firstGroup.pos).toLocaleLowerCase() : ""
              font.family: panel.headwordFont
              font.pixelSize: Style.space(17)
              font.italic: true
              color: panel.subdued
            }
            Flow {
              Layout.fillWidth: true
              visible: panel.groups.length > 1
              spacing: Style.space(16)
              Repeater {
                model: panel.groups.length > 1 ? panel.groups : []
                delegate: TextTab {
                  required property int index
                  required property var modelData
                  grammatical: true
                  current: panel.selectedGroup === index
                  text: panel.posLabel(modelData.pos).toLocaleLowerCase()
                  onClicked: panel.selectGroup(index)
                }
              }
            }
            RowLayout {
              visible: panel.readings.length > 1
              spacing: 0
              Action {
                text: "‹"
                tooltipText: panel.shortcut("previousMeaning", "Alt+Up")
                onClicked: panel.stepSense(-1)
              }
              Label {
                lookupEnabled: false
                color: panel.subdued
                font.family: panel.bookFont
                font.pixelSize: panel.smallSize
                readonly property string total: Commons.I18n.formatNumber(panel.readings.length)
                text: strings.t("meaningPosition").arg(Commons.I18n.formatNumber(panel.senseIndex + 1)).arg(total)
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: Math.ceil(positionWidth.advanceWidth)
                TextMetrics {
                  id: positionWidth
                  font.family: panel.bookFont
                  font.pixelSize: panel.smallSize
                  text: strings.t("meaningPosition").arg("8".repeat(String(panel.readings.length).length))
                    .arg(Commons.I18n.formatNumber(panel.readings.length))
                }
                wrapMode: Text.NoWrap
                Accessible.name: text
              }
              Action {
                text: "›"
                tooltipText: panel.shortcut("nextMeaning", "Alt+Down")
                onClicked: panel.stepSense(1)
              }
            }
          }
          Label {
            Layout.fillWidth: true
            Layout.topMargin: Style.space(8)
            readonly property var phrase: panel.result.expression || ({})
            visible: !!phrase.word
            font.family: panel.bookFont
            font.pixelSize: panel.bodySize
            textFormat: Text.StyledText
            text: visible ? "<a href='phrase' style='color:" + panel.foreground + "'>" +
              Reading.escapeText(phrase.word) + "</a>  " + Reading.usageNote(phrase) +
              Reading.escapeText(phrase.definition) : ""
            onLinkActivated: panel.lookup(phrase.word, true, phrase.definition)
          }
          Definition {
            Layout.fillWidth: true
            Layout.topMargin: Style.space(12)
            sense: panel.firstSense
            primary: true
          }
          Action {
            Layout.fillWidth: true
            Layout.topMargin: Style.space(16)
            leftAlign: true
            foreground: panel.subdued
            horizontalPadding: 0
            visible: panel.hasDetails
            text: panel.detailsOpen ? strings.t("less") : panel.remaining
              ? strings.tn("moreCount", panel.remaining).arg(Commons.I18n.formatNumber(panel.remaining))
              : strings.t("more")
            iconText: "▾"
            iconRotation: panel.detailsOpen ? 180 : 0
            onClicked: panel.detailsOpen = !panel.detailsOpen
            Accessible.name: text
          }
          Loader {
            Layout.fillWidth: true
            active: panel.detailsOpen
            visible: active
            sourceComponent: ColumnLayout {
              spacing: Style.space(17)

              Label {
                Layout.fillWidth: true
                color: panel.subdued
                font.family: panel.bookFont
                font.italic: true
                visible: !!text
                text: [!panel.capitalizedEntry && panel.result.frequency ? strings.t("frequency").arg(panel.result.frequency) : "",
                       panel.firstGroup.level ? strings.t("level").arg(panel.firstGroup.level) : ""].filter(Boolean).join("  ·  ")
              }
              Label {
                Layout.fillWidth: true
                visible: !!text
                text: (panel.studyMaterial.grammar || []).map(item => item.explanation).join(" ")
                color: panel.subdued
                font.family: panel.bookFont
              }
              Relation {
                Layout.fillWidth: true
                title: strings.t("forms")
                words: panel.studyMaterial.inflections || []
                targets: ({})
              }
              ColumnLayout {
                Layout.fillWidth: true
                visible: panel.formPronunciations.length > 0
                spacing: Style.space(4)
                Label {
                  Layout.fillWidth: true
                  font.family: panel.bookFont
                  font.italic: true
                  color: panel.subdued
                  text: strings.t("pronunciationOf").arg(panel.result.query || "")
                }
                PronunciationList {
                  Layout.fillWidth: true
                  primary: false
                  displayedWord: (panel.formPronunciations[0] || {}).spelling || ""
                  regions: panel.formPronunciations
                }
              }
              Relation {
                Layout.fillWidth: true
                title: strings.t("phrases")
                words: panel.capitalizedEntry ? [] : (panel.result.expressions || []).concat(panel.relatedPhrases)
                targets: words.reduce((links,w) => { links[w] = w; return links }, {})
              }
              Relation {
                Layout.fillWidth: true
                title: strings.t("family")
                words: panel.capitalizedEntry ? [] : panel.result.family || []
                targets: words.reduce((links,w) => { links[w] = w; return links }, {})
              }
              Relation {
                Layout.fillWidth: true
                title: strings.t("combinations")
                words: panel.capitalizedEntry ? [] : panel.result.combinations || []
                targets: words.reduce((links,w) => { links[w] = w; return links }, {})
              }
              ColumnLayout {
                Layout.fillWidth: true
                visible: comparisons.count > 0
                spacing: Style.space(7)
                DetailHeading { title: strings.t("wordChoice") }
                Repeater {
                  id: comparisons
                  model: (panel.studyMaterial.alternatives || []).filter(item =>
                    item.definition !== panel.firstSense.definition && item.definition.length <= 145)
                  delegate: Label {
                    required property var modelData
                    Layout.fillWidth: true
                    font.family: panel.bookFont
                    font.pixelSize: panel.bodySize
                    textFormat: Text.StyledText
                    id: comparison
                    text: Reading.comparisonText(modelData)
                    linkColor: panel.foreground
                    function follow() { panel.lookup(modelData.word, true, "", modelData.senseId) }
                    onLinkActivated: follow()
                    HoverHandler {
                      enabled: !!comparison.hoveredLink
                      cursorShape: Qt.PointingHandCursor
                    }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Link
                    Accessible.name: modelData.word + ". " + modelData.definition
                    Accessible.onPressAction: follow()
                    Keys.onReturnPressed: follow()
                    Keys.onEnterPressed: follow()
                    onActiveFocusChanged: if (activeFocus && panel.loadedContent) panel.loadedContent.revealFocusedAction(comparison)
                    Rectangle {
                      anchors.fill: parent
                      visible: comparison.activeFocus
                      color: "transparent"
                      border.color: panel.subdued
                    }
                  }
                }
              }
              UsageNote {
                Layout.fillWidth: true
                pair: panel.capitalizedEntry ? ({}) : panel.result.confused || ({})
              }
              ColumnLayout {
                Layout.fillWidth: true
                visible: panel.hasMoreMeanings
                spacing: Style.space(10)
                DetailHeading { title: strings.t("moreMeanings") }
                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(22)

                  Repeater {
                    model: panel.groups
                    delegate: ColumnLayout {
                      id: group
                      required property int index
                      required property var modelData
                      readonly property int primaryIndex: group.index === panel.selectedGroup ? panel.senseIndex : -1
                      readonly property var meanings: Navigation.otherReadings(modelData.senses, primaryIndex)
                      readonly property var headings: Navigation.sectionStarts(modelData, primaryIndex)
                      Layout.fillWidth: true
                      visible: meanings.length > 0
                      spacing: Style.space(7)

                      RowLayout {
                        Layout.fillWidth: true
                        spacing: Style.space(7)
                        SectionHeading {
                          title: panel.posLabel(group.modelData.pos).toLocaleUpperCase()
                          font.letterSpacing: Style.space(1)
                          font.pixelSize: Style.space(11)
                        }
                        Label {
                          text: Commons.I18n.formatNumber(group.meanings.length)
                          color: panel.subdued
                          font.pixelSize: Style.space(11)
                        }
                      }
                      Repeater {
                        model: group.meanings
                        delegate: ColumnLayout {
                          id: readingRow
                          required property int index
                          required property var modelData
                          readonly property var heading: group.headings[index] || null
                          Layout.fillWidth: true
                          Layout.topMargin: index > 0 ? Style.space(17) : 0
                          spacing: Style.space(8)
                          Label {
                            Layout.fillWidth: true
                            visible: !!readingRow.heading
                            text: visible ? Commons.I18n.formatNumber(readingRow.heading.first) + "–" +
                              Commons.I18n.formatNumber(readingRow.heading.last) + "   " + readingRow.heading.title : ""
                            font.family: panel.bookFont
                            font.pixelSize: panel.bodySize
                            font.bold: true
                            color: panel.subdued
                            Accessible.role: Accessible.Heading
                          }
                          Definition {
                            Layout.fillWidth: true
                            sense: readingRow.modelData
                            senseNumber: Navigation.readingNumber(readingRow.index, group.primaryIndex)
                          }
                        }
                      }
                    }
                  }
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                visible: (panel.capitalizedEntry ? [] : panel.result.origins || []).length > 0
                spacing: Style.space(6)
                DetailHeading { title: strings.t("origin") }
                Label { Layout.fillWidth: true; font.family: panel.bookFont; font.pixelSize: panel.bodySize; text: (panel.capitalizedEntry ? [] : panel.result.origins || []).join("\n\n") }
              }

            }
          }
        }
      }
    }
  }
}
