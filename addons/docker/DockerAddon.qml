import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Docker: what this machine's docker daemon is running, on the island.
//
// One data source on purpose: `omarchy-docker-ctl` from the
// `io.github.majkelll.omarchy-docker` bar-widget plugin (`omarchy plugin add
// https://github.com/Majkelll/omarchy-docker.git`). This addon deliberately
// does not talk to `docker` itself, for three reasons that script already paid
// for: its `list` prints one field per `\x1f` read from `.State/.Config/.HostConfig`,
// so a container name containing tabs cannot shift the columns; its `stats`
// prints a `#meta` line with the core count and total memory, which is the only
// way to turn docker's per-core percentage into a share of the machine; and its
// `remove` only accepts created/exited/dead and never passes `-f` or `-v`.
// Re-implementing any of that here would be a second contract to keep honest.
//
// That plugin is a bar widget, and this island replaces the bar, so its widget
// is never instantiated (see Addons.qml: an addon is what a replacement bar can
// actually show). Its CLI stays useful on its own:
// `omarchy-docker-ctl list | stats | start | stop | ...`.
//
// Costs are kept where they belong: `docker stats -a --no-stream` blocks about
// two seconds, so it only runs while this view is on screen; the list, which is
// cheap, runs slowly in the background so the tile is roughly live.
Addon {
  id: docker
  views: [{ name: "docker", width: 460, padding: 20, component: dockerView }]
  // The registry prefixes the id, so the panel knows this tile as docker.containers.
  tiles: [{ key: "containers", title: "容器", component: dockerTile }]

  Component {
    id: dockerView
    DockerView {
      host: docker.host
      dock: docker
      active: host.view === "docker"
    }
  }
  Component {
    id: dockerTile
    DockerTile { dock: docker; center: parent.center }
  }

  // ---------- where the reader lives ----------

  readonly property string pluginId: "io.github.majkelll.omarchy-docker"
  readonly property string installHint: "omarchy plugin add https://github.com/Majkelll/omarchy-docker.git"
  // Settings → Addons → 容器 can point at a checkout instead; otherwise the
  // usual two install locations are tried, user plugin first.
  readonly property string override: String(addon.option("ctl") || "").trim()
  readonly property string ctl: {
    if (docker.override !== "") return docker.override.indexOf("~") === 0
      ? String(Quickshell.env("HOME") || "") + docker.override.substring(1) : docker.override
    return docker.found
  }
  property string found: ""
  readonly property bool ready: ctl !== ""

  // List stopped containers too. The daemon keeps them, and a build that died
  // at 3am is usually the reason something is missing.
  readonly property bool showStopped: addon.option("stopped") !== false

  Process {
    id: finder
    property var candidates: []
    stdout: StdioCollector { waitForEnd: true }
    onExited: docker.found = String(finder.stdout.text || "").trim()
    function look(paths) {
      if (running) return
      candidates = paths
      // -n caps it: the first executable candidate wins.
      command = ["sh", "-c", "for p in \"$@\"; do [ -x \"$p\" ] && { printf '%s' \"$p\"; exit 0; }; done", "find"]
        .concat(paths)
      running = true
    }
  }
  function locate() {
    var home = String(Quickshell.env("HOME") || "")
    finder.look([
      home + "/.config/omarchy/plugins/" + docker.pluginId + "/bin/omarchy-docker-ctl",
      "/usr/share/omarchy/plugins/" + docker.pluginId + "/bin/omarchy-docker-ctl"
    ])
  }
  Component.onCompleted: locate()

  // ---------- the list ----------

  property var rows: []
  property string listError: ""
  property bool loading: true

  // name, image, state, status, project, health, restarts, ports
  function parseLine(line) {
    var f = line.split("\x1f")
    if (f.length < 8) return null
    return {
      name: f[0], image: f[1], state: f[2].toLowerCase(), status: f[3],
      project: f[4], health: f[5].toLowerCase(), restarts: parseInt(f[6], 10) || 0,
      ports: f[7].replace(/\s+$/, "").split(/\s+/).filter(function (p) { return p !== "" })
    }
  }

  function applyList(code, out, err) {
    docker.loading = false
    if (code !== 0) {
      // The reader reports failures on stderr (`die` writes there), so stdout
      // alone would leave "读取失败" with no reason at all.
      docker.listError = firstLine(err || out) || ("读取失败（退出码 " + code + "）")
      return
    }
    var rows = []
    String(out).split("\n").forEach(function (line) {
      if (line === "") return
      var row = docker.parseLine(line)
      if (row) rows.push(row)
    })
    docker.listError = ""
    docker.rows = rows
  }

  // Every failure the reader can print is a short code, plus the first line of
  // docker's own stderr when the daemon itself said no. Codes are translated,
  // docker's sentence is passed through: paraphrasing it would hide the reason.
  function firstLine(text) {
    var line = String(text || "").trim().split("\n")[0] || ""
    if (line.indexOf("docker-missing") === 0) return "没装 docker"
    if (line.indexOf("docker-permission") === 0) return "读不了 /var/run/docker.sock（不在 docker 组）"
    if (line.indexOf("daemon-unreachable") === 0) return "docker daemon 没在跑"
    if (line.indexOf("no-such-container") === 0) return "这个容器已经不在了"
    if (line.indexOf("no-container") === 0) return "没给出容器名"
    if (line.indexOf("container-not-running") === 0) return "容器没在跑"
    if (line.indexOf("terminal-missing") === 0) return "找不到 omarchy-launch-terminal"
    if (line.indexOf("browser-missing") === 0) return "没有默认浏览器"
    if (line.indexOf("unknown-command") === 0 || line.indexOf("unknown-action") === 0) return "读取脚本不认识这个动作"
    // not-removable:<state> is the reader refusing, not docker failing: it only
    // deletes created/exited/dead and never passes -f, so a running container
    // has to be stopped first.
    if (line.indexOf("not-removable:") === 0) {
      var st = line.substring(13)
      return "删不了，现在的状态是 " + st + "（先停止；它从不带 -f 强删）"
    }
    return line
  }

  Process {
    id: listProc
    stdout: StdioCollector { waitForEnd: false }
    stderr: StdioCollector { waitForEnd: false }
    onExited: function (code) {
      docker.applyList(code, String(listProc.stdout.text || ""), String(listProc.stderr.text || ""))
    }
  }
  function readList() {
    if (!docker.ready || listProc.running) return
    listProc.command = [docker.ctl, "list"]
    listProc.running = true
  }

  // ---------- the live numbers ----------

  property var stats: ({})
  property int nproc: 0
  property real hostMemMb: 0

  function applyStatsLine(line) {
    var f = line.split("\x1f")
    if (f[0] === "#meta") {
      if (f.length >= 3) {
        docker.nproc = parseInt(f[1], 10) || 0
        docker.hostMemMb = Math.round((parseInt(f[2], 10) || 0) / 1024)
      }
      return
    }
    if (f.length < 4) return
    var next = Object.assign({}, docker.stats)
    next[f[0]] = { cpu: parseFloat(f[1]) || 0, mem: f[2], memPerc: parseFloat(f[3]) || 0 }
    docker.stats = next
  }

  function applyStatsText(text) {
    String(text).split("\n").forEach(function (line) { if (line !== "") docker.applyStatsLine(line) })
  }

  Process {
    id: statsProc
    // Collected whole rather than streamed: the reader prints one record per line
    // with \x1f between fields, and `stats -a` ends after one window, so there is
    // nothing to gain from parsing it mid-flight.
    stdout: StdioCollector { waitForEnd: false }
    onExited: function (code) {
      if (code === 0) docker.applyStatsText(String(statsProc.stdout.text || ""))
    }
  }
  function readStats() {
    if (!docker.ready || statsProc.running || docker.runningCount === 0) return
    docker.stats = ({})
    statsProc.command = [docker.ctl, "stats"]
    statsProc.running = true
  }

  // ---------- what the list means ----------

  readonly property var running: rows.filter(function (r) { return r.state === "running" })
  readonly property int runningCount: running.length
  readonly property int stoppedCount: rows.length - running.length
  // Something is wrong, as opposed to merely stopped: a failing healthcheck, a
  // container the daemon is restarting, or one left paused by someone.
  readonly property var attention: rows.filter(function (r) {
    return r.health === "unhealthy" || r.state === "restarting" || r.state === "paused"
  })
  readonly property int attentionCount: attention.length
  readonly property real cpuTotal: {
    var sum = 0
    for (var i = 0; i < docker.running.length; ++i) {
      var s = docker.stats[docker.running[i].name]
      if (s) sum += s.cpu
    }
    // docker's own percentages are per core, so a 400% reading is four cores.
    sum /= docker.nproc > 0 ? docker.nproc : 1
    return Math.round(sum * 10) / 10
  }
  // What the containers add up to, not what the machine has (that is hostMemMb,
  // which is only interesting next to a container's own limit).
  readonly property int memTotalMb: {
    var sum = 0
    for (var i = 0; i < docker.running.length; ++i) {
      var s = docker.stats[docker.running[i].name]
      if (s) sum += docker.memMb(s.mem)
    }
    return sum
  }

  // "288MiB / 1GiB", "1.2GiB / 16GiB", "512KiB / …" - docker's own units.
  function memMb(text) {
    var m = /([0-9.]+)\s*([a-zA-Z]+)/.exec(String(text || ""))
    if (!m) return 0
    var n = parseFloat(m[1]) || 0
    var unit = m[2].toLowerCase()
    if (unit.charAt(0) === "k") return n / 1024
    if (unit.charAt(0) === "g") return n * 1024
    if (unit.charAt(0) === "b") return n / 1048576
    return n
  }

  function statOf(row) { return docker.stats[row.name] || null }
  function isAttention(row) {
    return row.health === "unhealthy" || row.state === "restarting" || row.state === "paused"
  }

  // Stopped containers are listed under the running ones, or not at all.
  readonly property var shown: {
    var up = [], down = []
    for (var i = 0; i < rows.length; ++i) (rows[i].state === "running" ? up : down).push(rows[i])
    // Whatever needs looking at comes first, unhealthy before merely stopped.
    up.sort(function (a, b) { return (isAttention(b) ? 1 : 0) - (isAttention(a) ? 1 : 0) })
    down.sort(function (a, b) { return String(a.name).localeCompare(String(b.name)) })
    return docker.showStopped ? up.concat(down) : up
  }
  // A container that is not removable says why rather than offering a dead button:
  // the reader refuses anything but created/exited/dead.
  function removable(row) {
    return row.state === "created" || row.state === "exited" || row.state === "dead"
  }
  function shortImage(image) {
    var text = String(image || "")
    return text.indexOf("sha256:") === 0 ? text.substring(7, 19) : text
  }
  // The first host port, which is what a row's "打开端口" goes to.
  function firstPort(row) {
    var ports = row.ports || []
    return ports.length > 0 ? String(ports[0]).split(">")[0] : ""
  }

  // ---------- what a row offers ----------

  // Nerd Font glyphs, as escapes: these are private-use codepoints that editors
  // and tools mangle, which is why the rest of the island writes them the same way.
  readonly property var glyph: ({
    start: "\udb81\udc0a", stop: "\udb81\udcdb", restart: "\udb81\udc53",
    pause: "\udb80\udfe4", kill: "\udb80\udf3c", logs: "\udb82\uddaa",
    shell: "\udb80\udd8d", web: "\udb81\udd9f", remove: "\udb82\ude7a"
  })

  // What docker itself would accept right now, so a row never offers a no-op:
  // see the reader's own state rules. Only the three everyday ones live on the
  // closed row.
  function rowActions(row) {
    var out = []
    if (row.state === "running" || row.state === "restarting") {
      out.push({ key: "restart", glyph: glyph.restart, urgent: false })
      out.push({ key: "stop", glyph: glyph.stop, urgent: true })
    } else if (row.state === "paused") {
      out.push({ key: "unpause", glyph: glyph.start, urgent: false })
    } else {
      out.push({ key: "start", glyph: glyph.start, urgent: false })
    }
    return out
  }

  // The rest, in the opened row. `kill` is here and not on the row: it is what
  // you reach for when `stop` did not work, and it never leaves a clean state.
  function rowMenu(row, hasPort) {
    var out = [{ key: "logs", label: "日志", glyph: glyph.logs, urgent: false }]
    if (row.state === "running") {
      out.push({ key: "shell", label: "终端", glyph: glyph.shell, urgent: false })
      out.push({ key: "pause", label: "暂停", glyph: glyph.pause, urgent: false })
      if (hasPort) out.push({ key: "open", label: "端口", glyph: glyph.web, urgent: false })
      out.push({ key: "kill", label: "强杀", glyph: glyph.kill, urgent: true })
    }
    if (row.state === "paused") out.push({ key: "unpause", label: "恢复", glyph: glyph.start, urgent: false })
    if (removable(row)) out.push({ key: "remove", label: pendingRemove === row.name ? "确认删除" : "删除", glyph: glyph.remove, urgent: true })
    return out
  }

  // ---------- numbers as words ----------

  function percent(n) { return (Math.round((Number(n) || 0) * 10) / 10).toFixed(1) }
  function size(mb) {
    var n = Number(mb) || 0
    return n >= 1024 ? (n / 1024).toFixed(n >= 10240 ? 0 : 1) + " G" : Math.round(n) + " M"
  }
  // docker's own "288MiB / 1GiB", shortened for a row. The total is what the
  // reader prints, so it is kept: the percentage alone hides a 1 GiB limit.
  function short(text) {
    var own = String(text || "").replace(/\s*\/\s*/g, "/").replace(/i?B/g, "")
    return own
  }

  // ---------- actions ----------

  // One runner, one action at a time: docker takes its time stopping things, and
  // two in flight would only make the buttons lie about what already happened.
  property string busyAction: ""
  property string busyName: ""
  property string note: ""
  property string pendingRemove: ""

  function act(action, name, extra) {
    if (!docker.ready || docker.busyAction !== "") return
    var args = [docker.ctl, action]
    if (name !== "") args.push(name)
    if (extra !== undefined && extra !== "") args.push(String(extra))
    docker.busyAction = action
    docker.busyName = name
    actionProc.command = args
    actionProc.running = true
  }

  Process {
    id: actionProc
    stdout: StdioCollector { waitForEnd: false }
    stderr: StdioCollector { waitForEnd: false }
    onExited: function (code) {
      docker.actionDone(code, String(actionProc.stderr.text || ""), String(actionProc.stdout.text || ""))
    }
  }

  function actionDone(code, err, out) {
    var action = docker.busyAction, name = docker.busyName
    docker.busyAction = ""
    docker.busyName = ""
    docker.pendingRemove = ""
    if (code !== 0) {
      docker.note = (name !== "" ? name + "：" : "") + (firstLine(err || out) || "操作失败")
      noteFade.restart()
      docker.readList()
      return
    }
    var said = {
      start: "已启动", stop: "已停止", restart: "已重启", pause: "已暂停",
      unpause: "已恢复", kill: "已强制结束", remove: "已删除",
      logs: "日志已开在终端里", shell: "终端已开在容器里", open: "已在浏览器打开"
    }
    docker.note = name + " " + (said[action] || "完成")
    noteFade.restart()
    // `logs`/`shell`/`open` launch something else and change nothing here.
    if (action !== "logs" && action !== "shell" && action !== "open") docker.readList()
    if (action === "remove") docker.stats = ({})
  }

  Timer {
    id: noteFade
    interval: 4000
    onTriggered: docker.note = ""
  }

  // Delete is the one thing that cannot be undone, so it is a two-tap gesture:
  // the chip changes to "确认删除" and expires. The reader has its own guard -
  // it only accepts created/exited/dead and never passes -f or -v.
  function askRemove(row) {
    if (docker.pendingRemove === row.name) { docker.act("remove", row.name); return }
    docker.pendingRemove = row.name
    removeFade.restart()
  }
  Timer {
    id: removeFade
    interval: 5000
    onTriggered: docker.pendingRemove = ""
  }

  // A click that leaves the island behind for a terminal or the browser.
  function leaveFor(action, row, extra) {
    docker.host.withAppFocus(function () { docker.act(action, row.name, extra) })
  }

  // ---------- when to read ----------

  readonly property bool viewOpen: host.view === "docker"
  readonly property bool controlsOpen: host.view === "controls"

  // Cheap, and the tile is the only part of this you see most of the time.
  Timer {
    interval: docker.viewOpen ? 5000 : 30000
    repeat: true
    running: docker.ready
    triggeredOnStart: true
    onTriggered: docker.readList()
  }
  // Expensive (the reader waits for one stats window), so only on screen.
  Timer {
    interval: 10000
    repeat: true
    running: docker.ready && docker.viewOpen && docker.runningCount > 0
    triggeredOnStart: true
    onTriggered: docker.readStats()
  }
  // Opening the view, or the control center the tile sits in, should never show
  // last week's number. The interval alone doesn't do it: changing a running
  // timer's interval doesn't restart it.
  onViewOpenChanged: if (docker.viewOpen) docker.readList()
  onControlsOpenChanged: if (docker.controlsOpen) docker.readList()
  onOverrideChanged: locate()
}
