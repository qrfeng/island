import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// System Stats: Activity Monitor's figures as a pane in Settings (see
// StatsPage), which is also its control center zone (see Addon.qml, without
// the process table). The sampler (sampler.py) runs while Settings is open on
// any screen, or a zone is on screen, printing a reading every five seconds;
// the latest is kept here, on show until the next one arrives.
Addon {
  id: stats
  settingsPages: [{
    title: "资源监控",
    source: Qt.resolvedUrl("StatsPage.qml"), properties: { stats: stats },
    about: "CPU、内存、GPU、磁盘实时用量",
    search: "system stats activity monitor cpu processor load memory ram pressure swap gpu graphics vram disk storage processes quit force kill 系统资源 活动监视器 性能 监控 内存 磁盘 存储 温度 进程 退出 强制退出 负载 交换区"
  }]

  readonly property bool inSettings: host.view === "settings"

  property var latest: null
  function take(line) {
    try { latest = JSON.parse(line) } catch (e) {}
  }

  // Held off for a moment after the sampler dies on its own, so it starts
  // again rather than leaving the pane frozen.
  property bool resting: false
  Timer { id: rest; interval: 2000; onTriggered: stats.resting = false }
<<<<<<< HEAD
  Process {
    id: sampler
    running: stats.sampling && !stats.resting
    onExited: if (stats.sampling && !stats.resting) { stats.resting = true; rest.restart() }
    command: ["python3", host.addons.path(Qt.resolvedUrl("sampler.py"))]
=======
  component Sampler: Process {
    property bool wanted: false
    property var flags: []
    running: wanted && !stats.resting
    onExited: if (wanted && !stats.resting) { stats.resting = true; rest.restart() }
    command: ["python3", decodeURIComponent(String(Qt.resolvedUrl("sampler.py")).replace("file://", ""))].concat(flags)
>>>>>>> origin/main
    stdout: SplitParser { onRead: function(line) { stats.take(line) } }
  }
  Sampler { wanted: stats.inSettings }
  // A zone alone has no process table, the bulk of a reading to send and parse.
  Sampler { wanted: !stats.inSettings && stats.zoneViews > 0; flags: ["--no-processes"] }

  // Quit (SIGTERM) or Force Quit (SIGKILL) a row's processes of the user's,
  // as the latest reading has them: a lone process only if it's still the
  // same one (pid and start time), an app's all those under its window now.
  function quit(row, force) {
    var procs = latest ? latest.processes : []
    var same = function(p) { return p.pid === row.pid && p.start === row.start }
    if (!procs.some(same)) return
    var pids = procs.filter(function(p) {
      return p.uid === latest.uid && (row.pids ? p.app === row.app : same(p))
    }).map(function(p) { return String(p.pid) })
    if (pids.length) Quickshell.execDetached(["kill", force ? "-KILL" : "-TERM"].concat(pids))
  }
}
