import QtQuick
import "../../components"

// The container list. `dock` is the DockerAddon, which does the reading and
// owns the timers, so the control center tile and this view never disagree.
//
// Rows lead with the container name and what it is doing; the image, the compose
// project, the ports and the restart count only show once a row is opened up,
// because the thing you scan for is "is my db still healthy", not its digest.
// The chips start, stop and restart - the three you actually reach for; the rest
// (logs, shell, pause, kill, port, remove) waits in the opened row, and remove is
// the one that asks twice.
Item {
  id: panel
  required property var host
  required property var dock
  property bool active: false

  readonly property var theme: host.theme
  readonly property color ink: theme.text
  readonly property color inkMuted: theme.muted
  readonly property color inkFaint: theme.withAlpha(theme.text, 0.42)
  readonly property color up: "#34c759"
  readonly property color late: theme.urgent

  readonly property var rows: panel.dock.shown
  readonly property int rowSpan: 44

  implicitHeight: column.height
  implicitWidth: 460

  onActiveChanged: if (active) { row = 0; panel.forceActiveFocus() }

  // ---------- the picked row ----------

  property int row: 0
  property string open: ""
  readonly property int clamped: rows.length === 0 ? 0 : Math.max(0, Math.min(row, rows.length - 1))
  function picked() { return rows[clamped] || null }
  function move(by) {
    if (rows.length === 0) return
    row = Math.max(0, Math.min(clamped + by, rows.length - 1))
    panel.forceActiveFocus()
  }
  function toggleOpen(row) { open = open === row.name ? "" : row.name }
  function actOn(key, row) {
    if (key === "logs") panel.dock.leaveFor("logs", row)
    else if (key === "shell") panel.dock.leaveFor("shell", row)
    else if (key === "open") panel.dock.leaveFor("open", row, panel.dock.firstPort(row))
    else if (key === "remove") panel.dock.askRemove(row)
    else panel.dock.act(key, row.name)
  }

  onRowsChanged: row = Math.max(0, Math.min(row, Math.max(0, rows.length - 1)))

  Keys.onEscapePressed: function (event) {
    if (panel.open !== "") { panel.open = ""; event.accepted = true; return }
    host.view = "rest"
  }
  Keys.onUpPressed: function (event) { panel.move(-1); event.accepted = true }
  Keys.onDownPressed: function (event) { panel.move(1); event.accepted = true }
  // Enter is the one thing you mean: up goes down, down goes up.
  Keys.onReturnPressed: function (event) { panel.primary(panel.picked()); event.accepted = true }
  Keys.onSpacePressed: function (event) {
    var r = panel.picked()
    if (r) panel.toggleOpen(r)
    event.accepted = true
  }
  Keys.onPressed: function (event) {
    var r = panel.picked()
    if (!r) return
    if (event.key === Qt.Key_R) { panel.dock.readList(); event.accepted = true }
    else if (event.key === Qt.Key_L) { panel.actOn("logs", r); event.accepted = true }
    else if (event.key === Qt.Key_X) { panel.toggleOpen(r); event.accepted = true }
  }

  // Start or stop, whichever this container would accept.
  function primary(r) {
    if (!r) return
    panel.dock.act(r.state === "running" || r.state === "restarting" ? "stop" : "start", r.name)
  }

  function tone(r) {
    if (panel.dock.isAttention(r)) return panel.late
    return r.state === "running" ? panel.up : panel.inkMuted
  }

  Column {
    id: column
    width: parent.width
    spacing: 10

    // ---------- the header ----------

    Item {
      width: parent.width
      height: 22

      Text {
        id: title
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: "容器"
        color: panel.dock.attentionCount > 0 ? panel.late : panel.theme.accent
        font.family: panel.theme.textFontFamily
        font.pixelSize: panel.theme.px(15)
        font.weight: Font.Bold
        font.letterSpacing: 0.3
      }
      Rectangle {
        anchors.left: title.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: badge.implicitWidth + 16
        height: 20
        radius: 10
        visible: panel.dock.ready && panel.rows.length > 0
        color: panel.theme.withAlpha(panel.dock.attentionCount > 0 ? panel.late : panel.theme.accent, 0.16)
        Text {
          id: badge
          anchors.centerIn: parent
          text: panel.dock.runningCount + " / " + panel.rows.length + " 在跑"
          color: panel.dock.attentionCount > 0 ? panel.late : panel.theme.accent
          font.family: panel.theme.textFontFamily
          font.pixelSize: panel.theme.px(11)
          font.weight: Font.DemiBold
          font.features: { "tnum": 1 }
        }
      }
      Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: !panel.dock.ready ? "没装读取脚本"
          : panel.dock.listError !== "" ? "读不到"
            : panel.dock.runningCount > 0
              ? panel.dock.percent(panel.dock.cpuTotal) + " 核 · " + panel.dock.size(panel.dock.memTotalMb)
              : ""
        color: panel.inkFaint
        font.family: panel.theme.textFontFamily
        font.pixelSize: panel.theme.px(12)
        font.weight: Font.Medium
      }
    }

    // ---------- the list ----------

    Flickable {
      id: scroller
      width: parent.width
      height: Math.min(body.height, 420)
      contentHeight: body.height
      contentWidth: width
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      visible: panel.rows.length > 0

      Column {
        id: body
        width: scroller.width
        spacing: 4

        Repeater {
          model: panel.rows
          DockerRow {
            required property var modelData
            required property int index
            width: body.width
            view: panel
            dock: panel.dock
            row: modelData
            selected: panel.clamped === index
            opened: panel.open === modelData.name
            onClicked: { panel.row = index; panel.forceActiveFocus() }
          }
        }
      }
    }

    // ---------- what the last click did ----------

    Text {
      width: parent.width
      visible: panel.dock.note !== "" || panel.dock.listError !== ""
      text: panel.dock.listError !== "" ? panel.dock.listError : panel.dock.note
      color: panel.dock.listError !== "" ? panel.late : panel.up
      font.family: panel.theme.textFontFamily
      font.pixelSize: panel.theme.px(12)
      font.weight: Font.Medium
      wrapMode: Text.WordWrap
    }

    // The empty states say what would fill the pane, since an empty daemon and a
    // machine without the reader plugin look the same from here.
    Text {
      width: parent.width
      visible: panel.rows.length === 0
      text: !panel.dock.ready
        ? "这个岛自己不认识 docker，读的是 omarchy-docker 插件里的脚本。装一下就有列表：\n"
          + panel.dock.installHint
        : panel.dock.listError !== "" ? ""
          : panel.dock.showStopped ? "docker 里一个容器都没有。"
            : "都停着：" + panel.dock.stoppedCount + " 个没在跑（设置 → Addons → 容器）。"
      color: panel.inkMuted
      font.family: panel.theme.textFontFamily
      font.pixelSize: panel.theme.px(13)
      wrapMode: Text.WordWrap
      lineHeight: 1.35
    }

    Text {
      width: parent.width
      elide: Text.ElideRight
      text: "↑↓ 选择 · 回车 启/停 · 空格 展开 · l 日志 · r 刷新 · Esc 关闭"
      color: panel.inkFaint
      font.family: panel.theme.textFontFamily
      font.pixelSize: panel.theme.px(11)
      opacity: 0.8
      visible: panel.rows.length > 0
    }
  }
}
