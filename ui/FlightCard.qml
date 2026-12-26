import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: root

  required property var strings
  property string flightNumber: ""
  property var details: null
  property string problem: ""
  property real progress: 0
  property int minutesLeft: 0
  property bool airborne: false

  readonly property color ink: Commons.Color.popups.text

  // Changing the number of a flight that is already tracked.
  property bool editing: false
  readonly property bool showForm: editing || flightNumber === ""
  readonly property Item focusTarget: showForm ? field : root

  // An empty number stops tracking.
  signal trackRequested(string number)
  signal closeRequested()

  // "aa 2503" -> "AA2503", or "" when it can't be a flight number. The same
  // shape flight.py accepts.
  function normalized(text) {
    var number = String(text).replace(/[\s-]/g, "").toUpperCase()
    return /^([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])[0-9]{1,4}[A-Z]?$/.test(number) ? number : ""
  }

  function submit() {
    var number = normalized(field.text)
    if (number === "") {
      invalid.visible = true
      field.forceActiveFocus()
      return
    }
    trackRequested(number)
    editing = false
  }

  function dismissForm() {
    if (editing) editing = false
    else closeRequested()
  }

  onShowFormChanged: {
    field.text = flightNumber
    field.selectAll()
    invalid.visible = false
    // Later, once the field is visible or gone.
    Qt.callLater(function() { root.focusTarget.forceActiveFocus() })
  }

  Keys.onEscapePressed: showForm ? dismissForm() : closeRequested()

  spacing: Style.space(12)

  component Label: Text {
    textFormat: Text.PlainText
    color: root.ink
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  Item {
    width: parent.width
    height: title.implicitHeight
    Label {
      id: title
      anchors.left: parent.left
      text: root.showForm ? root.strings.t("formTitle") : root.flightNumber
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    Label {
      anchors.right: parent.right
      anchors.baseline: title.baseline
      visible: root.details !== null && !root.showForm
      text: root.details ? root.strings.t("status." + root.details.status) : ""
      color: root.details && (root.details.status === "cancelled" || root.details.status === "diverted")
        ? Commons.Color.urgent : Commons.Color.accent
    }
  }

  Column {
    visible: root.showForm
    width: parent.width
    spacing: Style.space(8)

    Label {
      width: parent.width
      wrapMode: Text.WordWrap
      horizontalAlignment: Text.AlignLeft
      opacity: 0.7
      text: root.strings.t("formHint")
    }
    TextField {
      id: field
      width: parent.width
      foreground: root.ink
      maximumLength: 12
      placeholderText: root.strings.t("formPlaceholder")
      onTextEdited: invalid.visible = false
      onAccepted: root.submit()
    }
    Label {
      id: invalid
      visible: false
      width: parent.width
      wrapMode: Text.WordWrap
      horizontalAlignment: Text.AlignLeft
      color: Commons.Color.urgent
      text: root.strings.t("formInvalid")
    }
    Row {
      spacing: Style.space(8)
      Button {
        text: root.strings.t("track")
        foreground: root.ink
        bordered: true
        focusable: true
        onClicked: root.submit()
      }
      Button {
        visible: root.editing
        text: root.strings.t("cancel")
        foreground: root.ink
        focusable: true
        onClicked: root.dismissForm()
      }
    }
  }

  Label {
    visible: root.details === null && !root.showForm
    width: parent.width
    wrapMode: Text.WordWrap
    horizontalAlignment: Text.AlignLeft
    opacity: 0.7
    text: root.strings.t(root.problem || "loading")
  }

  // Takeoff to landing, with the plane where it should be by now.
  Item {
    id: track
    visible: root.details !== null && !root.showForm
    width: parent.width
    height: plane.implicitHeight
    readonly property real at: root.progress * (width - plane.implicitWidth)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: Math.max(1, Style.space(2))
      color: root.ink
      opacity: 0.2
    }
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      width: track.at
      height: Math.max(1, Style.space(2))
      color: Commons.Color.accent
    }
    Label {
      id: plane
      x: Commons.I18n.rightToLeft ? track.width - implicitWidth - track.at : track.at
      rotation: Commons.I18n.rightToLeft ? -135 : 45 // the glyph points up and right
      text: "󰀝"
      color: Commons.Color.accent
      font.pixelSize: Style.font.subtitle * 1.3
    }
  }

  Row {
    visible: root.details !== null && !root.showForm
    width: parent.width
    spacing: Style.space(20)
    FlightEnd {
      width: (parent.width - parent.spacing) / 2
      strings: root.strings
      heading: root.strings.t("departure")
      info: root.details ? root.details.departure : ({})
    }
    FlightEnd {
      width: (parent.width - parent.spacing) / 2
      strings: root.strings
      heading: root.strings.t("arrival")
      info: root.details ? root.details.arrival : ({})
    }
  }

  Column {
    visible: root.details !== null && !root.showForm
    width: parent.width
    spacing: Style.space(3)
    Label {
      visible: root.airborne && root.minutesLeft > 0
      text: root.strings.t("remaining")
        .arg(Commons.I18n.formatNumber(Math.floor(root.minutesLeft / 60)))
        .arg(Commons.I18n.formatNumber(root.minutesLeft % 60))
    }
    Label {
      width: parent.width
      elide: Text.ElideRight
      horizontalAlignment: Text.AlignLeft
      opacity: 0.6
      visible: text !== ""
      text: root.details && root.details.aircraft ? root.details.aircraft : ""
    }
    Label {
      opacity: 0.6
      text: {
        if (!root.details) return ""
        var when = Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.details.fetched * 1000), Commons.I18n.formatLocale === "en-US" ? "h:mm AP" : Qt.locale(Commons.I18n.formatLocale).timeFormat(Locale.ShortFormat))
        return root.strings.t(root.details.stale || root.problem !== "" ? "stale" : "updated").arg(when)
      }
    }
  }

  Row {
    visible: !root.showForm
    spacing: Style.space(8)
    Button {
      text: root.strings.t("change")
      foreground: root.ink
      bordered: true
      focusable: true
      onClicked: root.editing = true
    }
    Button {
      text: root.strings.t("stop")
      foreground: root.ink
      bordered: true
      focusable: true
      onClicked: root.trackRequested("")
    }
  }
}
