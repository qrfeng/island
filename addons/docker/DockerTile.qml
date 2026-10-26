import QtQuick
import "../../views/control-center"

// The control center tile: how many containers are up, what they cost, and
// whether one of them is unhealthy. Opens the container list. `dock` is the
// DockerAddon, which owns the polling the view shares.
CcTile {
  id: tile
  required property var dock

  anchors.fill: parent
  // nf-linux-docker, same glyph the reader plugin puts on its bar icon.
  icon: "\udb82\udc68"
  // The badge goes accent while something needs looking at, which is the one
  // reason to have this tile on the panel at all.
  checked: dock.ready && dock.attentionCount > 0
  available: dock.ready
  title: !dock.ready ? "没装读取脚本"
    : dock.listError !== "" ? "docker 读不到"
      : dock.attentionCount > 0 ? dock.attentionCount + " 个容器不对劲"
        : dock.runningCount > 0 ? dock.runningCount + " 个容器在跑"
          : dock.stoppedCount > 0 ? "容器全停了" : "没有容器"
  subtitle: {
    if (!dock.ready) return "先跑 omarchy plugin add"
    if (dock.listError !== "") return dock.listError
    var bits = []
    if (dock.runningCount > 0) {
      if (dock.nproc > 0) bits.push(dock.percent(dock.cpuTotal) + " / " + dock.nproc + " 核")
      if (dock.memTotalMb > 0) bits.push(dock.size(dock.memTotalMb) + " 内存")
    }
    if (dock.stoppedCount > 0) bits.push(dock.stoppedCount + " 个已停")
    return bits.length ? bits.join(" · ") : "docker ps 是空的"
  }
  onClicked: dock.host.view = "docker"
}
