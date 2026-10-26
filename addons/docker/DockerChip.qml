import QtQuick
import "../../components"

// A row action: a glyph, or a word, in a capsule. Same shape as the mission
// cards' chips, small enough to sit in a container row.
Rectangle {
  id: chip
  required property var theme
  property string glyph: ""
  property string label: ""
  property string tip: ""
  property bool urgent: false
  // Held means it is mid-gesture (the delete confirmation), so it stays lit.
  property bool held: false
  signal clicked()

  readonly property color ink: urgent ? theme.urgent : theme.text
  width: Math.max(inner.implicitWidth + theme.px(16), theme.px(26))
  height: theme.px(21)
  radius: height / 2
  color: (hover.hovered || held) ? theme.withAlpha(ink, 0.24) : theme.withAlpha(ink, 0.10)
  border.color: theme.withAlpha(ink, hover.hovered || held ? 0.5 : 0.28)
  border.width: 1
  Behavior on color { MotionColorAnimation { theme: chip.theme } }

  Row {
    id: inner
    anchors.centerIn: parent
    spacing: theme.px(4)
    Text {
      visible: chip.glyph !== ""
      text: chip.glyph
      color: chip.ink
      font.family: theme.fontFamily
      font.pixelSize: theme.px(12)
    }
    Text {
      visible: chip.label !== ""
      text: chip.label
      color: chip.ink
      font.family: theme.textFontFamily
      font.pixelSize: theme.px(11)
      font.weight: Font.Medium
    }
  }

  HoverHandler { id: hover }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: chip.clicked()
  }
}
