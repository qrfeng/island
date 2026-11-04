import QtQuick
import "../../views/control-center"

// The control center tile for the session board. Its whole job is the one
// question the board answers: is an agent sitting on a prompt waiting for me.
// `usage` is the AgentsAddon.
CcTile {
  id: tile
  required property var usage

  anchors.fill: parent
  // A prompt character: what every one of those sessions is sitting in. The
  // nerd font here has no session glyph whose shape I could confirm, so this
  // stays plain text like the calculator tile's "=".
  icon: ">"
  available: usage.hc !== ""
  checked: usage.boardWaiting > 0
  title: usage.hc === "" ? "Agent 会话"
    : usage.boardWaiting > 0 ? String(usage.boardWaiting) + " 个 agent 等你" : "Agent 会话"
  // 盘上装了新 herdr-core 而 server 还旧 = 新代码全在盘上睡觉，值得在磁贴上一眼看见；
  // 具体版本差到看板里看（那里空间大）。
  subtitle: usage.hc === "" ? "未安装 herdr-core"
    : usage.herdrStale !== "" ? "herdr-core 需重启"
      : usage.focusNote !== "" ? usage.focusNote
        : usage.boardSummary !== "" ? usage.boardSummary : "没有会话"
  onClicked: usage.host.view = "sessions"
}
