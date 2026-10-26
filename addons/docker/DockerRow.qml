import QtQuick
import "../../components"

// One container. Closed it says name, what it is doing, and (while it runs)
// what it costs; opened it says which image, which compose project, which ports,
// and offers the things you do less often.
//
// The chips are built from the container's state, so a row never offers an action
// docker would refuse. `remove` is never one click: the first tap relabels it and
// the row's own timer expires that offer, because the reader can only delete
// created/exited/dead and nothing can undo it afterwards.
Rectangle {
  id: card
  required property var view
  required property var dock
  required property var row
  required property bool selected
  required property bool opened
  signal clicked()

  readonly property var theme: view.theme
  readonly property color ink: view.tone(row)
  readonly property var stat: dock.statOf(row)
  readonly property bool busy: dock.busyName === row.name && dock.busyAction !== ""

  width: view.width
  height: opened ? 46 + detail.height + theme.px(10) : theme.px(46)
  radius: theme.px(11)
  color: selected ? theme.withAlpha(theme.accent, 0.13) : theme.withAlpha(theme.muted, 0.07)
  border.width: 1
  border.color: selected ? theme.withAlpha(theme.accent, 0.5) : "transparent"
  opacity: busy ? 0.5 : 1
  Behavior on color { MotionColorAnimation { theme: card.theme } }
  Behavior on border.color { MotionColorAnimation { theme: card.theme } }
  Behavior on opacity { MotionColorAnimation { theme: card.theme } }
  Behavior on height { MotionAnimation { theme: card.theme } }

  // The card itself is the click target for selecting and opening; it is drawn
  // first so the chips above it keep their own clicks.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: card.clicked()
  }

  Row {
    id: head
    x: theme.px(12)
    y: theme.px(9)
    width: card.width - theme.px(24)
    spacing: theme.px(8)

    Rectangle {
      id: dot
      anchors.verticalCenter: parent.verticalCenter
      width: theme.px(8); height: theme.px(8); radius: theme.px(4)
      color: card.ink
      // A running container breathes, a stopped one holds still: the pulse is the
      // only motion in this view, so it means something.
      SequentialAnimation on scale {
        running: card.row.state === "running" && view.host.settings.motionScale !== 0
        loops: Animation.Infinite
        NumberAnimation { from: 1; to: 0.6; duration: 1300 }
        NumberAnimation { from: 0.6; to: 1; duration: 1300 }
      }
    }
    Text {
      width: Math.max(0, head.width - dot.width - stateText.width - stats.width
        - head.spacing * 3)
      text: String(row.name)
      color: view.ink
      font.family: theme.textFontFamily
      font.pixelSize: theme.px(13)
      font.weight: Font.DemiBold
      elide: Text.ElideMiddle
    }
    Text {
      id: stateText
      text: String(row.state) + (row.health === "healthy" ? " · healthy"
        : row.health === "unhealthy" ? " · unhealthy" : "")
      color: card.ink
      font.family: theme.textFontFamily
      font.pixelSize: theme.px(11)
      font.weight: Font.Medium
    }
    // The three you reach for, until the row is opened.
    Row {
      id: stats
      spacing: theme.px(6)
      visible: !card.opened
      Text {
        text: card.stat ? card.dock.percent(card.stat.cpu) + " 核 · "
          + card.dock.short(card.stat.mem) : ""
        color: view.inkFaint
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(11)
        visible: text !== ""
      }
      // An inline delegate, not DockerChip straight off the Repeater: a component
      // used as a delegate cannot declare `required property var modelData`, and
      // without it the name resolves to the *row's* modelData one scope up, so
      // every chip would read fields that only the action record has.
      Repeater {
        model: card.dock.rowActions(card.row)
        Item {
          required property var modelData
          width: actionChip.width
          height: actionChip.height
          DockerChip {
            id: actionChip
            theme: card.theme
            glyph: String(modelData.glyph || "")
            urgent: modelData.urgent === true
            enabled: !card.busy
            onClicked: card.view.actOn(String(modelData.key || ""), card.row)
          }
        }
      }
      DockerChip {
        theme: card.theme
        glyph: "\u2304"
        onClicked: card.view.toggleOpen(card.row)
      }
    }
  }

  // Opened: the identity of the thing, and the rest of the menu.
  Column {
    id: detail
    x: theme.px(12)
    anchors.top: head.bottom
    anchors.topMargin: theme.px(7)
    width: card.width - theme.px(24)
    spacing: theme.px(4)
    visible: card.opened

    Text {
      width: parent.width
      text: card.dock.shortImage(row.image)
        + (String(row.project || "") !== "" ? " · " + row.project : "")
        + (row.restarts > 0 ? " · 重启 " + row.restarts + " 次" : "")
        + ((row.ports || []).length > 0 ? " · " + row.ports.join(" ") : "")
      color: view.inkMuted
      font.family: theme.textFontFamily
      font.pixelSize: theme.px(11)
      elide: Text.ElideMiddle
      wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }

    Row {
      spacing: theme.px(6)
      Repeater {
        model: card.dock.rowMenu(card.row, card.dock.firstPort(card.row) !== "")
        Item {
          required property var modelData
          width: menuChip.width
          height: menuChip.height
          DockerChip {
            id: menuChip
            theme: card.theme
            label: String(modelData.label || "")
            glyph: String(modelData.glyph || "")
            urgent: modelData.urgent === true
            // The delete chip changes under your finger while the offer is live.
            held: modelData.key === "remove" && card.dock.pendingRemove === card.row.name
            enabled: !card.busy
            onClicked: card.view.actOn(String(modelData.key || ""), card.row)
          }
        }
      }
    }
  }
}
