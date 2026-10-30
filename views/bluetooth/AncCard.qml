import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../components"

// 华为 FreeBuds 的档位卡片（普通/降噪/通透），贴在蓝牙设备列表下面。
//
// 为什么不能像音量那样直接调：BlueZ 只管连接（A2DP/HFP），压根没有档位 API，
// PipeWire 那边也只有 profile/codec。档位走耳机自己的 SPP(RFCOMM) 私有协议，
// 所以这里只负责「读一次 + 写一次」，协议全在 ~/.local/bin/fb-anc —— 帧格式、
// CRC、为什么端口是 16、撞 EBUSY 怎么退避，都写在那个文件的头部，island 不复制第二份。
//
// 代价：每刷一次都要新开一条 RFCOMM 链路（约 0.3s；耳机那条通道只容一个客户端，
// 手机正占用时会被拒，fb-anc 自己重试）。所以只在视图打开、换设备、点档位之后读，
// 不做定时轮询。
ColumnLayout {
  id: anc
  required property var host
  // 由 BluetoothView 传地址：字符串绑定只在真变了才发 changed，设备列表 discovery
  // 抖动不会把这里刷成轮询。
  property string address: ""
  property string deviceName: ""
  property bool active: false

  property string mode: ""
  property string error: ""
  property bool busy: false
  property var queued: null

  readonly property var theme: host.theme
  readonly property string cli: String(Quickshell.env("HOME") || "") + "/.local/bin/fb-anc"
  readonly property var modes: [
    { id: "normal", zh: "普通" },
    { id: "cancellation", zh: "降噪" },
    { id: "awareness", zh: "通透" }
  ]

  // 配色与 BluetoothView 同源（都从 host.theme 现推），但不跨文件读它的属性：
  // 插件里同一个文件可能同时以 qs: 和 file: 两种 baseUrl 被加载，跨文件依赖更容易出问题。
  readonly property color accent: theme.accent
  readonly property color accentInk: theme.accentText
  readonly property color text: theme.text
  readonly property color textMuted: Qt.tint(theme.background, theme.withAlpha(text, 0.6))
  readonly property color card: Qt.tint(theme.background, theme.withAlpha(text, 0.075))
  readonly property color well: Qt.tint(theme.background, theme.withAlpha(text, 0.16))
  readonly property color edge: theme.withAlpha(text, 0.05)

  spacing: 0
  visible: address !== ""

  function run(args) {
    if (address === "") return
    if (proc.running) { queued = args; return }  // 刷新中途点档位：排队，别丢
    anc.busy = true
    anc.error = ""
    proc.command = [anc.cli, "-a", anc.address].concat(args).concat(["--json"])
    proc.running = true
  }
  function refresh() { run(["status"]) }
  function setMode(id) { if (id !== anc.mode) run(["set", id]) }

  onActiveChanged: if (active && address !== "") refresh()
  // 换设备（或刚连上）时旧档位不作数：先清空再读，免得把上一副的档位显示在这副上。
  onAddressChanged: { mode = ""; error = ""; if (active && address !== "") refresh() }

  Process {
    id: proc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function (code) {
      var text = String(proc.stdout.text || "").trim()
      var payload = null
      try { payload = JSON.parse(text) } catch (e) { payload = null }
      if (!payload || payload.ok !== true) {
        anc.mode = ""
        anc.error = (payload && (payload.detail || payload.error)) || String(proc.stderr.text || "").trim()
          || (text === "" ? "fb-anc 没有输出（退出码 " + code + "，看 " + anc.cli + " 在不在）" : "fb-anc 输出看不懂")
      } else {
        anc.mode = String(payload.mode || "")
        anc.error = ""
      }
      anc.busy = anc.queued !== null
      if (anc.queued) {
        var next = anc.queued
        anc.queued = null
        anc.run(next)
      }
    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.preferredHeight: line.implicitHeight + theme.px(12)
    radius: 16
    color: anc.card
    border.width: 1
    border.color: anc.edge

    RowLayout {
      id: line
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: theme.px(14)
      anchors.rightMargin: theme.px(10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: theme.px(10)

      Text {
        text: "耳机档位"
        color: anc.text
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(14)
        font.weight: Font.DemiBold
      }
      Text {
        visible: anc.deviceName !== ""
        Layout.maximumWidth: theme.px(150)
        Layout.alignment: Qt.AlignVCenter
        text: anc.deviceName
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: anc.textMuted
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(12)
      }
      Item { Layout.fillWidth: true }

      Text {
        visible: anc.busy && anc.mode === ""
        text: "读取中…"
        color: anc.textMuted
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(12)
      }

      // 分段控件：三档一眼看全，选中即高亮，点一下写一次并由 fb-anc 回读确认。
      Rectangle {
        Layout.alignment: Qt.AlignVCenter
        visible: !anc.busy || anc.mode !== ""
        height: theme.px(28)
        width: seg.implicitWidth + theme.px(6)
        radius: height / 2
        color: anc.well
        Row {
          id: seg
          anchors.centerIn: parent
          spacing: theme.px(2)
          Repeater {
            model: anc.modes
            delegate: Rectangle {
              id: chip
              required property var modelData
              readonly property bool selected: anc.mode === modelData.id
              width: chipText.implicitWidth + theme.px(18)
              height: theme.px(22)
              radius: height / 2
              color: selected ? anc.accent : "transparent"
              Behavior on color { MotionColorAnimation { theme: anc.theme } }
              Text {
                id: chipText
                anchors.centerIn: parent
                text: modelData.zh
                textFormat: Text.PlainText
                color: chip.selected ? anc.accentInk : anc.textMuted
                font.family: theme.textFontFamily
                font.pixelSize: theme.px(13)
                font.weight: chip.selected ? Font.DemiBold : Font.Normal
              }
              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                enabled: !anc.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: anc.setMode(modelData.id)
              }
            }
          }
        }
      }
    }
  }

  // 失败要说得出原因：没连上、被手机占用、脚本不在，长得都不一样。
  Text {
    visible: anc.error !== ""
    Layout.fillWidth: true
    Layout.leftMargin: theme.px(14)
    Layout.rightMargin: theme.px(14)
    Layout.topMargin: theme.px(4)
    text: anc.error
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: "#ff453a"
    font.family: theme.textFontFamily
    font.pixelSize: theme.px(12)
  }
}
