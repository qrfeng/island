import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../components"

// 耳机档位卡片（贴在蓝牙设备列表下面），按设备名选驱动：
//   FreeBuds / FreeClip  -> ~/.local/bin/fb-anc   (华为 0x5A 私有 SPP/RFCOMM ch16)
//   Air4 / AirPods        -> ~/.local/bin/aap-anc  (仿 Apple AACP，L2CAP PSM 0x1001)
//
// 为什么不能像音量那样直接调：BlueZ 只管连接（A2DP/HFP），压根没有档位 API，
// PipeWire 那边也只有 profile/codec。档位走耳机自己的私有协议，所以这里只负责
// 「读一次 + 写一次」，帧格式/CRC/端口/退避全在两个 CLI 各自头部，island 不复制第二份。
// 分段控件的档位表直接用 CLI JSON 里的 `modes`，两边档位名字不同（普通/降噪/通透 vs
// 关闭/降噪/通透/自适应），卡片不需要知道。
//
// 代价：每刷一次都要新开一条链路（约 0.3～4s；这种私有通道只容一个客户端，手机正占用
// 时会被拒，CLI 自己重试）。所以只在视图打开、换设备、点档位之后读，不做定时轮询。
ColumnLayout {
  id: anc
  required property var host
  // 设备列表由 BluetoothView 只传**地址+名字**的纯值数组：rows 每轮 discovery 都会重建，
  // 传对象会把这张卡刷成轮询，而 AAP 端点连建几次会话就会暂聋。
  property var devices: []
  property bool active: false

  property string mode: ""
  property string error: ""
  property bool busy: false
  property var queued: null
  // 刚点下去、还没回读到的档位：先给视觉反馈，别让人对着 0.9 秒的空等怀疑没点上
  property string pending: ""
  // 当前选中的那副（两副都支持时点设备名切换）
  property string address: ""
  property string name: ""
  property string sig: ""

  readonly property var theme: host.theme
  // 按设备名选 CLI。名字只用来挑驱动，认不出的一律不显这张卡（visible 由 BluetoothView 决定）。
  readonly property string cli: {
    var home = String(Quickshell.env("HOME") || "")
    if (/air ?pods?|air4/i.test(anc.name)) return home + "/.local/bin/aap-anc"
    return home + "/.local/bin/fb-anc"
  }
  // 档位表由 CLI 的 JSON 带回来（首次读到之前为空，不预先摆一排按钟）。
  property var modes: []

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
  visible: devices.length > 0

  function entryFor(addr) {
    for (var i = 0; i < devices.length; i++)
      if (devices[i].address === addr) return devices[i]
    return null
  }
  function select(d) {
    if (!d) {                       // 支持的设备全掉了：清空，别挂个死地址在面板上
      if (anc.address === "") return
      anc.address = ""
      anc.name = ""
      anc.mode = ""
      anc.error = ""
      anc.queued = null
      anc.pending = ""
      return
    }
    if (d.address === anc.address) return
    anc.address = d.address
    anc.name = String(d.name || "")
    anc.mode = ""
    anc.error = ""
    anc.queued = null
    anc.pending = ""
    if (anc.active) anc.refresh()
  }
  function cycleDevice() {
    if (devices.length < 2) return
    var idx = 0
    for (var i = 0; i < devices.length; i++)
      if (devices[i].address === anc.address) idx = (i + 1) % devices.length
    select(devices[idx])
  }

  function run(args) {
    if (address === "" || cli === "") return
    if (proc.running) { queued = args; return }  // 刷新中途点档位：排队，别丢
    anc.busy = true
    anc.error = ""
    proc.command = [anc.cli, "-a", anc.address].concat(args).concat(["--json"])
    proc.running = true
  }
  function refresh() { run(["status"]) }
  function setMode(id) {
    if (id === anc.mode) return
    anc.pending = id          // 乐观反馈：选中先跟手，回读不一致再退回来并报错
    run(["set", id])
  }

  onActiveChanged: if (active && address !== "") refresh()
  // BluetoothView 的 rows 每轮 discovery 都会重建，传进来的数组是个新对象；只看地址签名，
  // 签名没变就什么都不做 —— 不然这张卡会被刷成轮询，而 AAP 端点连建几次会话就会暂聋。
  onDevicesChanged: {
    var parts = []
    for (var i = 0; devices && i < devices.length; i++) parts.push(String(devices[i].address))
    var next = parts.join("|")
    if (next === sig) return
    sig = next
    if (address === "" || !entryFor(address)) select(devices.length ? devices[0] : null)
  }

  Process {
    id: proc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function (code) {
      var text = String(proc.stdout.text || "").trim()
      var payload = null
      anc.pending = ""
      try { payload = JSON.parse(text) } catch (e) { payload = null }
      if (!payload || payload.ok !== true) {
        anc.mode = ""
        anc.error = (payload && (payload.detail || payload.error)) || String(proc.stderr.text || "").trim()
          || (text === "" ? "档位命令没有输出（退出码 " + code + "，看 " + anc.cli + " 在不在）" : "档位命令输出看不懂")
      } else {
        anc.mode = String(payload.mode || "")
        if (Array.isArray(payload.modes) && payload.modes.length) anc.modes = payload.modes
        // 写回读到了不相干的档位：照旧显读到的值，但把 CLI 给的警告显出来
        anc.error = String(payload.warning || "")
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
        visible: anc.name !== ""
        Layout.maximumWidth: theme.px(150)
        Layout.alignment: Qt.AlignVCenter
        text: anc.devices.length > 1 ? anc.name + "  ⟳" : anc.name
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: anc.textMuted
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(12)
        MouseArea {
          anchors.fill: parent
          enabled: anc.devices.length > 1
          hoverEnabled: enabled
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: anc.cycleDevice()
        }
      }
      Item { Layout.fillWidth: true }

      Text {
        visible: anc.busy && (anc.mode === "" || anc.pending !== "")
        text: anc.pending !== "" ? "切换中…" : "读取中…"
        color: anc.textMuted
        font.family: theme.textFontFamily
        font.pixelSize: theme.px(12)
      }

      // 分段控件：档位一眼看全，选中即高亮，点一下写一次并由 CLI 回读。
      Rectangle {
        Layout.alignment: Qt.AlignVCenter
        visible: (!anc.busy || anc.mode !== "") && anc.modes.length > 0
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
              // 已点但未确认：淡一档的选中色，回读不一致会自动退回
              readonly property bool waiting: !selected && anc.pending === modelData.id
              width: chipText.implicitWidth + theme.px(18)
              height: theme.px(22)
              radius: height / 2
              color: selected ? anc.accent
                  : (waiting ? theme.withAlpha(anc.accent, 0.38) : "transparent")
              Behavior on color { MotionColorAnimation { theme: anc.theme } }
              Text {
                id: chipText
                anchors.centerIn: parent
                text: modelData.zh
                textFormat: Text.PlainText
                color: chip.selected ? anc.accentInk
                    : (chip.waiting ? anc.text : anc.textMuted)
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
