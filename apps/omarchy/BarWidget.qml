import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lexcore.dictionary"
  implicitWidth: icon.implicitWidth
  implicitHeight: icon.implicitHeight

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened : false
  property bool popoutSwitchClosing: false

  function open(fromIcon) { if (panelLoader.item) panelLoader.item.openDictionary(fromIcon === true) }
  function close() { if (panelLoader.item) panelLoader.item.dismiss() }
  function closeForPopoutSwitch() {
    popoutSwitchClosing = true
    close()
    popoutSwitchClosing = false
  }
  function toggle(fromIcon) { if (opened) close(); else open(fromIcon) }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Loader {
    id: panelLoader
    active: root.bar !== null && root.bar !== undefined
    sourceComponent: DictionaryPanel { bar: root.bar; anchorItem: icon; owner: root }
  }

  ShellIpc {
    target: root.moduleName
    function open(): void { root.open() }
    function toggle(): void { root.toggle(true) }
    function lookup(word: string): void { if (panelLoader.item) panelLoader.item.lookup(word, true) }
    function lookupContext(word: string, sentence: string): void {
      if (panelLoader.item) panelLoader.item.lookup(word, true, sentence)
    }
    function suggest(prefix: string): void {
      if (!panelLoader.item) return
      root.open()
      panelLoader.item.suggest(prefix.slice(0, 80))
    }
    function toggleDetails(): void {
      const panel = panelLoader.item
      if (panel && panel.opened && !panel.libraryOpen && panel.hasDetails)
        panel.detailsOpen = !panel.detailsOpen
    }
    function selection(): void { if (panelLoader.item) panelLoader.item.lookupSelection() }
  }

  WidgetButton {
    id: icon
    anchors.fill: parent
    bar: root.bar
    foreground: root.bar ? root.bar.barForeground : (Color.popups ? Color.popups.text : "#d7daea")
    hasVisualContent: true
    fixedWidth: vertical ? barSize : Style.bar.iconSlot
    fixedHeight: vertical ? Style.bar.iconSlot : barSize
    Shape {
      anchors.centerIn: parent
      width: 24
      height: 24
      scale: Style.spaceReal(16) / 24 * icon.pressScale
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: -1
        fillColor: icon.foreground
        fillRule: ShapePath.OddEvenFill
        PathSvg { path: "M4 1H16Q18 1 18 3V8.8A6.55 6.55 0 0 0 13.24 21H4Q1 21 1 18V4Q1 1 4 1Z" }
      }
      ShapePath {
        fillColor: "transparent"
        strokeColor: icon.foreground
        strokeWidth: 1.8
        capStyle: ShapePath.RoundCap
        PathSvg { path: "M20 14.85A4.5 4.5 0 1 1 11 14.85A4.5 4.5 0 1 1 20 14.85M18.68 18.03L22.2 21.55" }
      }
    }
    tooltipText: strings.t("dictionary")
    onPressed: function(button) { if (button === Qt.LeftButton) root.toggle(true) }
  }
}
