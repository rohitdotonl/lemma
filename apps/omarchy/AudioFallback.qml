import QtQuick

QtObject {
  id: fallback
  property Item target: null
  property Item playing: null
  property bool failed: false
  signal searchRequested(string url)
  property Timer expiry: Timer {
    interval: 5000
    onTriggered: fallback.reset()
  }

  function reset() {
    expiry.stop()
    target = null
    playing = null
    failed = false
  }

  function activate(item, available) {
    if (target === item && expiry.running) {
      const region = item.regional.region === "UK" ? "British" : "American"
      const query = item.regional.spelling + " " + region + " pronunciation"
      reset()
      searchRequested("https://www.youtube.com/results?search_query=" + encodeURIComponent(query))
      return false
    }
    reset()
    if (available) {
      playing = item
      return true
    }
    target = item
    expiry.restart()
    return false
  }

  function finished(code) {
    if (playing && code !== 0) {
      failed = true
      target = playing
      expiry.restart()
    }
    playing = null
  }
}
