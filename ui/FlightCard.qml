import QtQuick
import qs.Commons
import qs.Commons as Commons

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
      text: root.flightNumber || "—"
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    Label {
      anchors.right: parent.right
      anchors.baseline: title.baseline
      visible: root.details !== null
      text: root.details ? root.strings.t("status." + root.details.status) : ""
      color: root.details && (root.details.status === "cancelled" || root.details.status === "diverted")
        ? Commons.Color.urgent : Commons.Color.accent
    }
  }

  Label {
    visible: root.details === null
    width: parent.width
    wrapMode: Text.WordWrap
    horizontalAlignment: Text.AlignLeft
    opacity: 0.7
    text: root.strings.t(root.flightNumber === "" ? "unset" : root.problem || "loading")
  }

  // Takeoff to landing, with the plane where it should be by now.
  Item {
    id: track
    visible: root.details !== null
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
    visible: root.details !== null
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
    visible: root.details !== null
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
}
