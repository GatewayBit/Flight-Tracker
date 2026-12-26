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
  property bool updating: false
  property bool hasLink: false
  property int secondsToUpdate: 0
  // The card is on screen; the wave only moves while it is.
  property bool shown: false

  readonly property color ink: Commons.Color.popups.text

  // Changing the number of a flight that is already tracked.
  property bool editing: false
  readonly property bool showForm: editing || flightNumber === ""
  readonly property Item focusTarget: showForm ? field : root

  // An empty number stops tracking.
  signal trackRequested(string number)
  signal closeRequested()
  signal linkRequested()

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
      anchors.right: parent.right
      width: parent.width - (track.at > 0 ? track.at + plane.implicitWidth / 2 : 0)
      height: Math.max(1, Style.space(2))
      color: root.ink
      opacity: 0.2
    }
    // The way travelled. In the air it is a slow wave that leaves the plane's
    // tail and settles into a faint, still line behind it.
    Canvas {
      id: wake
      anchors.fill: parent
      visible: track.at > 0

      readonly property color tint: Commons.Color.accent
      readonly property real thickness: Math.max(1, Style.space(2))
      readonly property real wavelength: Style.space(44)
      readonly property real swell: Style.space(5)
      readonly property real reach: track.at
      readonly property bool mirrored: Commons.I18n.rightToLeft
      readonly property bool waving: root.airborne
      property real phase: 0

      onTintChanged: requestPaint()
      onReachChanged: requestPaint()
      onWavingChanged: requestPaint()
      onMirroredChanged: requestPaint()
      onPhaseChanged: requestPaint()

      // One wavelength every five seconds. 30 frames a second is plenty for
      // something this slow.
      Timer {
        interval: 33
        repeat: true
        running: root.shown && !root.showForm && wake.visible && wake.waving && !Style.reduceMotion
        onTriggered: wake.phase = (Date.now() % 5000) / 5000 * 2 * Math.PI
      }

      // Height of the wave `d` behind the plane: nothing at the tail, a quick
      // rise, then a long fade.
      function lift(d, shift) {
        var fade = Math.min(reach, wavelength * 4)
        if (d >= fade) return 0
        var rise = Math.min(1, d / (wavelength * 0.6))
        var fall = 1 - d / fade
        return swell * Math.min(1, reach / wavelength) * rise * rise * (3 - 2 * rise) * fall * fall
          * Math.sin(d / wavelength * 2 * Math.PI - phase + shift)
      }

      function stroke(ctx, shift, scale, near, far) {
        var tail = reach + plane.implicitWidth * 0.2
        var gradient = ctx.createLinearGradient(tail, 0, Math.max(0, tail - wavelength * 5), 0)
        gradient.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, near))
        gradient.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, far))
        ctx.strokeStyle = gradient
        ctx.beginPath()
        ctx.moveTo(tail, height / 2)
        for (var x = tail - 2; x > 0; x -= 2) ctx.lineTo(x, height / 2 + lift(tail - x, shift) * scale)
        ctx.lineTo(0, height / 2)
        ctx.stroke()
      }

      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        if (mirrored) { ctx.translate(width, 0); ctx.scale(-1, 1) }
        ctx.lineWidth = thickness
        ctx.lineJoin = "round"
        if (waving) {
          stroke(ctx, -1.1, 0.7, 0.35, 0)
          stroke(ctx, 0, 1, 1, 0.4)
        } else {
          stroke(ctx, 0, 0, 1, 1)
        }
      }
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

  Item {
    visible: root.details !== null && !root.showForm && root.airborne && root.minutesLeft > 0
    width: parent.width
    height: countdown.implicitHeight
    Label {
      id: countdown
      anchors.left: parent.left
      text: root.strings.t("remaining")
        .arg(Commons.I18n.formatNumber(Math.floor(root.minutesLeft / 60)))
        .arg(Commons.I18n.formatNumber(root.minutesLeft % 60))
    }
    Label {
      anchors.right: parent.right
      text: root.strings.t("percentLeft").arg(Commons.I18n.formatNumber(Math.max(1, Math.round((1 - root.progress) * 100))))
      color: Commons.Color.accent
    }
  }

  // Travelled on the left and left to go on the right, as on the line above.
  Item {
    visible: root.details !== null && !root.showForm && root.airborne
      && typeof root.details.flown === "number" && typeof root.details.toGo === "number"
    width: parent.width
    height: flown.implicitHeight
    Label {
      id: flown
      anchors.left: parent.left
      opacity: 0.6
      text: parent.visible ? root.strings.t("milesFlown").arg(Commons.I18n.formatNumber(root.details.flown)) : ""
    }
    Label {
      anchors.right: parent.right
      opacity: 0.6
      text: parent.visible ? root.strings.t("milesToGo").arg(Commons.I18n.formatNumber(root.details.toGo)) : ""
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
      width: parent.width
      elide: Text.ElideRight
      horizontalAlignment: Text.AlignLeft
      opacity: 0.6
      visible: text !== ""
      text: root.details && root.details.aircraft ? root.details.aircraft : ""
    }
    Row {
      spacing: Style.space(6)
      Label {
        opacity: 0.6
        text: {
          if (!root.details) return ""
          var when = Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.details.fetched * 1000), Commons.I18n.formatLocale === "en-US" ? "h:mm AP" : Qt.locale(Commons.I18n.formatLocale).timeFormat(Locale.ShortFormat))
          return root.strings.t(root.details.stale || root.problem !== "" ? "stale" : "updated").arg(when)
        }
      }
      Label { opacity: 0.6; text: "·" }
      Label {
        opacity: 0.6
        text: root.updating ? root.strings.t("updating")
          : root.strings.t("nextUpdate").arg(Commons.I18n.formatNumber(root.secondsToUpdate))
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

  // Leaves the card for the browser, so it is a wide, tinted button with the
  // open-in-new mark rather than one more like the two above.
  Button {
    visible: !root.showForm && root.hasLink
    width: parent.width
    text: root.strings.t("openLink") + "  󰏌"
    tooltipText: root.strings.t("openLinkHint")
    foreground: Commons.Color.accent
    background: Util.alpha(Commons.Color.accent, 0.12)
    focusable: true
    onClicked: root.linkRequested()
  }
}
