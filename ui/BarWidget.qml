import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A plane in the bar; clicking it opens a card with the flight's times,
// terminals and gates, or a field to enter a flight when none is tracked.
// flight.py does the fetching, validation and caching.
BarWidget {
  id: root
  moduleName: "gatewaybit.flight"

  readonly property string flightNumber: String(setting("flight", "")).replace(/\s/g, "").toUpperCase().slice(0, 8)
  readonly property string flightDate: String(setting("date", "")).slice(0, 10)
  readonly property string request: flightNumber + " " + flightDate

  property var details: null
  property string problem: ""
  property string link: ""
  property bool popupOpen: false
  property real now: Date.now() / 1000
  readonly property int refreshSeconds: 120
  property real nextRefresh: 0

  readonly property bool airborne: details !== null && details.status === "airborne"
  readonly property real progress: {
    if (!details) return 0
    if (details.status === "landed" || details.status === "arrived") return 1
    if (!airborne || !(details.landing > details.takeoff)) return 0
    return Math.max(0, Math.min(1, (now - details.takeoff) / (details.landing - details.takeoff)))
  }
  readonly property int minutesLeft: airborne && details.landing ? Math.max(0, Math.round((details.landing - now) / 60)) : 0

  function close() { popupOpen = false }

  // Saves to this widget's shell.json entry. The date belongs to the old
  // flight, so a new number starts without one and follows the current flight.
  function track(number) {
    if (number === flightNumber) return
    var entry = { id: moduleName }
    for (var key in settings) entry[key] = settings[key]
    entry.flight = number
    entry.date = ""
    settings = entry
    if (bar && bar.shell && typeof bar.shell.updateEntryInline === "function")
      bar.shell.updateEntryInline(moduleName, entry)
  }

  function openLink() {
    if (link === "") return
    Util.execArgv(["omarchy-launch-browser", link])
    close()
  }

  function refresh() {
    if (flightNumber === "" || fetcher.running) return
    now = Date.now() / 1000
    nextRefresh = now + refreshSeconds
    fetcher.asked = request
    fetcher.command = ["python3", Qt.resolvedUrl("../flight.py").toString().replace(/^file:\/\//, ""), flightNumber, flightDate]
    fetcher.running = true
  }

  function receive(raw) {
    var result
    try { result = JSON.parse(raw) } catch (e) { result = { error: "failed" } }
    link = /^https:\/\/www\.flightaware\.com\/live\/flight\/[A-Z0-9]+$/.test(result.url) ? result.url : ""
    if (result.error) {
      problem = result.error === "notFound" ? "notFound" : "failed"
    } else {
      problem = ""
      details = result
    }
    now = Date.now() / 1000
  }

  // The settings arrive one after another; ask once they have settled.
  onRequestChanged: { details = null; problem = ""; link = ""; settle.restart() }
  Component.onCompleted: settle.restart()
  Timer { id: settle; interval: 200; onTriggered: root.refresh() }

  onPopupOpenChanged: {
    card.editing = false
    if (popupOpen) { now = Date.now() / 1000; refresh() }
  }

  // One clock for the countdowns and the refresh they count down to.
  Timer {
    interval: 1000
    repeat: true
    running: root.popupOpen && root.flightNumber !== ""
    onTriggered: {
      root.now = Date.now() / 1000
      if (root.now >= root.nextRefresh) root.refresh()
    }
  }

  Process {
    id: fetcher
    property string asked: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (fetcher.asked === root.request) root.receive(String(text || "").slice(0, 16384))
    }
    onExited: if (asked !== root.request) settle.restart()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: catalog; directory: Qt.resolvedUrl("../i18n") }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰀝"
    slotSize: Style.bar.statusSlot
    dimmed: root.flightNumber === ""
    // flightNumber comes from settings; only letters and digits reach the tooltip.
    tooltipText: root.flightNumber === "" ? catalog.t("tooltipUnset")
      : catalog.t("tooltip").arg(root.flightNumber.replace(/[^A-Z0-9]/g, ""))
    onPressed: root.popupOpen = !root.popupOpen
  }

  // A KeyboardPanel rather than a PopupCard: only it can take typing.
  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: card.focusTarget
    contentWidth: popup.fittedContentWidth(Style.space(410))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    FlightCard {
      id: card
      width: parent.width
      strings: catalog
      flightNumber: root.flightNumber
      details: root.details
      problem: root.problem
      progress: root.progress
      minutesLeft: root.minutesLeft
      airborne: root.airborne
      shown: root.popupOpen
      updating: fetcher.running
      secondsToUpdate: Math.max(0, Math.min(root.refreshSeconds, Math.ceil(root.nextRefresh - root.now)))
      onTrackRequested: function(number) { root.track(number) }
      hasLink: root.link !== ""
      onLinkRequested: root.openLink()
      onCloseRequested: root.close()
    }
  }
}
