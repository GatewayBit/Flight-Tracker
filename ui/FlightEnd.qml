import QtQuick
import qs.Commons
import qs.Commons as Commons

// One end of the flight: airport, time, terminal and gate.
Column {
  id: root

  required property string heading
  required property var strings
  property var info: ({})

  readonly property color ink: Commons.Color.popups.text
  readonly property string time: clock(info.time)
  readonly property string scheduled: clock(info.scheduled)

  // Parts are the airport's own wall clock: [year, month, day, hour, minute].
  function clock(parts) {
    if (!parts || parts.length !== 5) return ""
    return Qt.locale(Commons.I18n.formatLocale).toString(
      new Date(2000, 0, 1, parts[3], parts[4]), Commons.I18n.formatLocale === "en-US" ? "h:mm AP" : Qt.locale(Commons.I18n.formatLocale).timeFormat(Locale.ShortFormat))
  }

  spacing: Style.space(3)

  component Label: Text {
    textFormat: Text.PlainText
    width: root.width
    elide: Text.ElideRight
    horizontalAlignment: Text.AlignLeft
    color: root.ink
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  component Fact: Row {
    property string name
    property string value
    width: root.width
    Label { width: parent.width * 0.55; text: parent.name; opacity: 0.6 }
    Label { width: parent.width * 0.45; text: parent.value || root.strings.t("unknown"); font.bold: true }
  }

  Label { text: root.heading; opacity: 0.6 }
  Label { text: root.info.code || root.strings.t("unknown"); font.pixelSize: Style.font.subtitle * 1.5; font.bold: true }
  Label { text: root.info.place || ""; opacity: 0.6 }
  Item { width: 1; height: Style.space(6) }
  Label { text: root.time || root.strings.t("unknown"); font.pixelSize: Style.font.subtitle; font.bold: true }
  Label {
    opacity: 0.6
    text: root.scheduled === "" ? "" : root.scheduled === root.time
      ? root.strings.t("onTime") : root.strings.t("scheduled").arg(root.scheduled)
  }
  Item { width: 1; height: Style.space(6) }
  Fact { name: root.strings.t("terminal"); value: root.info.terminal || "" }
  Fact { name: root.strings.t("gate"); value: root.info.gate || "" }
}
