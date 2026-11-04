import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "board.js" as Board

// Agent usage: how many tokens the coding agents on this machine have spent.
//
// Pi keeps its figures nowhere but its session files, and Omarchy's own usage
// collectors only count a Pi session that ran on an Anthropic provider (they
// answer "did this spend my Claude subscription"), so a Pi session on any
// other endpoint counted as nothing. The collector beside this file reads the
// sessions themselves - Pi's and Claude Code's, both of which write their turn
// usage to disk - and writes an Omarchy usage record for Pi alongside the
// ones `omarchy agent usage update` writes, which is what feeds this addon and
// Omarchy's own Agents panel alike; here it also prints what the view draws.
//
// One root for every screen, so the reading is shared: the view is only a
// picture of `list`.
Addon {
  id: agentUsage
  // width/padding/radius here are the shape the island uses before the view
  // exists (its Loader is only made when the view first opens), so they match
  // AgentsView's own surfaceWidth / surfacePadding / surfaceRadius.
  views: [
    { name: "agents", width: 620, padding: 22, radius: 36, component: agentsView },
    // The board is the same shape on purpose: crossing between two screens of
    // the same subject should not resize the island.
    { name: "sessions", width: 620, padding: 22, radius: 36, component: sessionsView }
  ]
  tiles: [{ key: "usage", title: "Agent 用量", component: agentsTile },
    { key: "sessions", title: "Agent 会话", component: sessionsTile }]

  Component {
    id: agentsView
    AgentsView { host: agentUsage.host; usage: agentUsage; active: agentUsage.host.view === "agents" }
  }
  Component {
    id: agentsTile
    AgentsTile { usage: agentUsage; center: parent.center }
  }
  Component {
    id: sessionsView
    SessionsView { host: agentUsage.host; usage: agentUsage; active: agentUsage.host.view === "sessions" }
  }
  Component {
    id: sessionsTile
    SessionsTile { usage: agentUsage; center: parent.center }
  }

  // How often to re-read while the view is on screen (Settings > Addons >
  // Agent usage); "5 minutes" and friends, so take the number off the front.
  readonly property int refreshMs: {
    var text = String(addon.option("refresh") || "15 minutes")
    var mins = parseInt(text, 10)
    return Math.max(1, isNaN(mins) ? 15 : mins) * 60 * 1000
  }
  // Whether to run Omarchy's collectors too, which ask Codex and Fireworks for
  // their rate limits over the network. Off: their records then only move when
  // something else refreshes them, which is fine when neither is signed in.
  readonly property bool withOthers: addon.option("others") === true
  // Dollars to yuan, for the money the panel shows: the endpoints bill in
  // dollars, so one figure carries the whole panel.
  readonly property real rate: {
    var value = Number(addon.option("rate"))
    return value > 0 ? value : 6.69
  }

  // Every agent with a record, heaviest first (see collector.py), and which
  // one the view shows.
  property var list: []
  property int selected: 0
  property bool loading: false
  property string error: ""
  property real fetchedAt: 0

  readonly property bool hasData: list.length > 0
  readonly property var current: list.length ? (list[selected] || list[0]) : null
  // Tokens today across every agent, for the control center tile.
  readonly property int todayTokens: list.reduce(function(sum, own) {
    return sum + (Number(own.todayTotalTokens) || 0)
  }, 0)

  function pick(index) {
    if (!list.length) return
    selected = (index + list.length) % list.length
  }
  function timeText(iso) {
    var date = new Date(String(iso || ""))
    return isNaN(date.getTime()) ? "" : Qt.formatDateTime(date, "HH:mm")
  }

  // Read the records. `force` ignores how recent the current reading is;
  // without it a view that opens again within the refresh interval keeps what
  // it already has. Python reads only what the agents already wrote, so a scan
  // is a fraction of a second; the timeout only covers --others, which waits
  // on two network round trips.
  function refresh(force) {
    if (reader.running) return
    if (!force && fetchedAt > 0 && Date.now() - fetchedAt < refreshMs) return
    loading = true
    error = ""
    reader.command = ["timeout", "-k", "5", "45", "python3", scriptPath, "--print",
      "--rate", String(rate || 6.69)].concat(withOthers ? ["--others"] : [])
    reader.running = true
  }

  function take(line) {
    var data
    try { data = JSON.parse(line) } catch (e) { return }
    list = (data && Array.isArray(data.agents)) ? data.agents : []
    if (selected >= list.length) selected = 0
    fetchedAt = Date.now()
    loading = false
  }

  readonly property string scriptPath:
    host.addons.path(Qt.resolvedUrl("collector.py"))

  Process {
    id: reader
    stdout: SplitParser { onRead: function(line) { agentUsage.take(line) } }
    stderr: StdioCollector { id: readerErr; waitForEnd: true }
    onExited: function(code) {
      agentUsage.loading = false
      if (code === 0) return
      agentUsage.error = code === 124 ? "读取 agent 用量超时"
        : String(readerErr.text || "").trim().split("\n").filter(function(l) { return l !== "" })
          .slice(-1)[0] || "读不到 agent 用量"
    }
  }

  // Once the island is up: the tile has figures before the view is ever open.
  // A one-shot Timer rather than Qt.callLater, which cannot call back into a
  // QML object's own methods ("attempted to evaluate a function in an invalid
  // context").
  Timer {
    running: true
    interval: 400
    onTriggered: agentUsage.refresh(false)
  }

  // And again while its view is on screen, so a long session's count climbs
  // without asking.
  Timer {
    interval: agentUsage.refreshMs
    repeat: true
    running: agentUsage.host.view === "agents" && !agentUsage.loading
    triggeredOnStart: false
    onTriggered: agentUsage.refresh(true)
  }
  // ---------- 会话：what herdr is watching ----------
  //
  // Which agent sessions are live, and which of them are waiting for a person.
  // 数据源只有 herdr-core（`hc`）：`hc events --json` 的第一行就是全量快照（实测
  // 4ms 到），所以可以常问；board.js 把那份快照约成行（字段名就是 herdr-core 自己的
  // 字段名，中间没有适配层），board.test.mjs 不带图形界面测那个约的过程。
  property var boardList: []
  property var boardRows: []
  // 视图直接画这个：分组标题行也在里面（多于一个项目时才有标题）。
  property var boardItems: []
  property string boardError: ""
  property bool boardLoading: false
  property real boardFetchedAt: 0
  // The tail of one session's terminal, for the view's side pane.
  property string readFor: ""
  property string readText: ""
  property bool readRunning: false
  // Filled in once by `command -v`: an island on a machine without herdr says
  // so instead of showing an empty board. Probed by shell because this Qt has
  // no Qt.file (same reason as InputMethodAddon). 两个二进制各管一事：`hc`（就是
  // herdr-core 的软链）管清单和读屏，`herdr-app` 管把焦点挪到那个窗格上。
  property string hc: ""
  property string herdrApp: ""
  // herdr-app 报的「你正站在哪个终端」，只用来抹掉那一行的「等你看」。
  property string focusAddr: ""
  // 盘上的 herdr-core 比在跑的 server 新时的一句话（空串 = 没事）：老进程还占着
  // socket，新东西全在盘上睡觉，而升级本身不发一声。见 board.js 的 parseStatus。
  property string herdrStale: ""
  // 跳过去没跳成的一句话（herdr-app 没开窗时 agent.focus 无从下手）。
  property string focusNote: ""
  readonly property bool boardReady: hc !== "" && boardFetchedAt > 0
  readonly property string boardSummary: Board.summary(boardList, boardFlags)
  // 磁贴上的红点：等你处理的（blocked）、跑崩了的，和跑完了你还没回去看的。
  readonly property int boardWaiting: {
    var at = Board.counts(agentUsage.boardList)
    var n = at.blocked + at.error
    for (var k in agentUsage.boardFlags) if (agentUsage.boardFlags[k] === "unseen") n += 1
    return n
  }
  // 每个项目目录当前在哪个分支（`git -C <目录> branch --show-current`）。
  // 一次批量问完、只在板子开着时问、结果整块换新，所以它不会变成每秒的子进程雨。
  property var branches: ({})
  property string branchKey: ""
  // 「等你看」的标记（{ 终端地址: "waiting"|"unseen"|"" }）。水位由 herdr 自己记
  // （labels["herdr.seen"]：你上次看它时它是第几轮），岛不再存历史，所以这里
  // 只剩当前这一帧算出来的标记。
  property var boardFlags: ({})

  // board.js tags a row "urgent" / "accent" / "muted"; only the theme owns
  // colours, so the board cannot invent a palette of its own.
  function toneColor(tone) {
    var theme = agentUsage.host ? agentUsage.host.theme : null
    if (!theme) return "#ffffff"
    if (tone === "urgent") return theme.urgent
    if (tone === "accent") return theme.accent
    return theme.muted
  }

  // Where herdr lives, resolved once by the shell: this Qt has no Qt.file, so
  // `command -v` is how the island learns a binary exists at all.
  Process {
    id: binFinder
    command: ["sh", "-c", 'printf "%s\\t%s\\n" "$(command -v hc 2>/dev/null)" "$(command -v herdr-app 2>/dev/null)"']
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parts = String(text).trim().split("\t")
        var core = String(parts[0] || "")
        var app = String(parts[1] || "")
        agentUsage.hc = core.indexOf("/") === 0 ? core : ""
        agentUsage.herdrApp = app.indexOf("/") === 0 ? app : ""
      }
    }
    Component.onCompleted: running = true
  }

  // 给 shell 拼命令用的引号：路径里有空格或单引号也不至于变成别人的参数。
  function shellQuote(path) { return "'" + String(path).replace(/'/g, "'\\''") + "'" }

  // 一次板子的读取 = 全量快照的一行。`hc events` 是个订阅，不会因为读够一行就自己走
  // （实测拖到 15 秒才死），所以拿 timeout 掐它：快照 4ms 就到，那 0.4 秒只是等它断气。
  // 焦点不拼在这一行里（printf + "$()" 那种引号泥坑正是 qmllint 报 [syntax] 把整个
  // 插件带倒的地方），herdr-app 另有一个 10ms 的进程去问。
  function boardCommand() {
    if (agentUsage.hc === "") return ""
    return "timeout 0.4 " + agentUsage.shellQuote(agentUsage.hc) + " events --json 2>/dev/null | head -1"
  }

  // 常驻事件订阅的命令体（写成函数，不拼进绑定里）。
  function eventCommand() {
    if (agentUsage.hc === "") return ""
    return agentUsage.shellQuote(agentUsage.hc) + " events --json 2>/dev/null"
  }

  // Its answer is one JSON line, so a line parser is enough; `command` binds to
  // `hc` and re-evaluates as soon as the finder above has named it.
  Process {
    id: boardRead
    command: ["sh", "-c", agentUsage.boardCommand()]
    stdout: SplitParser { onRead: function(line) { agentUsage.takeBoard(line) } }
    onExited: agentUsage.boardLoading = false
  }

  function refreshBoard(force) {
    if (agentUsage.hc === "" || boardRead.running) return
    // While the board is on screen it tracks herdr; every other time a five
    // second glance is plenty for a socket read.
    var every = agentUsage.host && agentUsage.host.view === "sessions" ? 1500 : 5000
    if (!force && agentUsage.boardFetchedAt > 0
      && Date.now() - agentUsage.boardFetchedAt < every) return
    agentUsage.boardError = ""
    agentUsage.boardLoading = true
    if (agentUsage.herdrApp !== "" && !focusRead.running) focusRead.running = true
    boardRead.running = true
  }

  // 你正站在哪个终端：herdr-app 报（实测 10ms），只用来抹掉那一行的「等你看」。
  // 没开窗时它 0ms 就退（rc=2，stderr 一句 no Herdr window），不会顺手把 GUI 拉起来。
  Process {
    id: focusRead
    command: [agentUsage.herdrApp, "status"]
    stdout: StdioCollector { id: focusOut; waitForEnd: true }
    onExited: function(code) {
      var addr = ""
      if (code === 0) {
        try { addr = String(JSON.parse(String(focusOut.text || "")).agent || "") } catch (e) { addr = "" }
      }
      if (addr === agentUsage.focusAddr) return
      agentUsage.focusAddr = addr
      agentUsage.recompute()
    }
  }

  function takeBoard(line) {
    var text = String(line || "")
    // 半截 JSON（被 timeout 掐断的）和事件流的变化行都不算答案：留着上一帧。
    // 「server 在跑但一个 agent 都没有」才是真答案，所以这里只判形不判空。
    if (!Board.parses(text)) return
    agentUsage.boardList = Board.live(Board.parseList(text))
    agentUsage.boardFetchedAt = Date.now()
    agentUsage.recompute()
    agentUsage.refreshBranches()
  }

  // 行与标记的唯一计算点：快照到了算一次，焦点到了也算一次（焦点只 10ms，不能让
  // 「你正看着它」等到下一个 1.5 秒）。
  function recompute() {
    var out = Board.annotate(agentUsage.boardList, { home: String(Quickshell.env("HOME") || ""), focus: agentUsage.focusAddr })
    agentUsage.boardFlags = out.flags
    agentUsage.boardRows = out.rows
    agentUsage.boardItems = Board.items(out.rows, "")
  }

  // 视图的搜索走这里：过滤发生在已经带标记的行上，所以搜一下不会把
  // 没显示出来的那些窗格的记号弄丢。
  function itemsFor(query) { return Board.items(agentUsage.boardRows, String(query || "")) }

  // Jump to that pane and get out of the way: the point is the agent, not the
  // island. 只有 herdr-app 能干这事 —— 清单和读屏走 herdr-core 的 socket，但把焦点
  // 挪过去是窗口的活，所以没开窗时只能说一句（没开窗 = 1ms 就退，不会顺手把 GUI 拉起来）。
  function focusRow(row) {
    var key = row ? String(row.pane || "") : ""
    if (key === "") return
    if (agentUsage.herdrApp === "") { agentUsage.focusNote = "跳不过去：没有 herdr-app"; return }
    agentUsage.host.view = "rest"
    agentUsage.focusNote = ""
    focusProc.command = [agentUsage.herdrApp, "do", "agent.focus", "--terminal", key]
    focusProc.running = true
  }
  Process {
    id: focusProc
    stderr: StdioCollector { id: focusErr; waitForEnd: true }
    onExited: function(code) {
      if (code === 0) { agentUsage.focusNote = ""; return }
      var why = String(focusErr.text || "").trim().split("\n").filter(function(l) { return l !== "" }).slice(-1)[0]
      if (/no Herdr window/.test(why)) why = "herdr-app 没在跑"
      agentUsage.focusNote = "跳不过去" + (why !== "" ? "：" + why : "")
    }
  }

  // What one session is sitting on, read off herdr-core's own picture of its
  // pane: that works for any harness and needs no session-file parsing. `hc read`
  // answers while the agent is working too (the old TUI replied
  // `{"error":{"code":"agent_not_idle"}}` to a scrollback read, because it could
  // only scroll an alternate screen once the agent stopped). The current screen
  // is also the useful one on a board: it shows the prompt waiting.
  function readRow(row) {
    var key = row ? String(row.pane || "") : ""
    if (key === "" || agentUsage.hc === "" || readProc.running) return
    agentUsage.readFor = String(row.key)
    agentUsage.readText = ""
    agentUsage.readRunning = true
    readProc.command = [agentUsage.hc, "read", key]
    readProc.running = true
  }

  Process {
    id: readProc
    stdout: StdioCollector { id: readOut; waitForEnd: true }
    onExited: function(code) {
      agentUsage.readRunning = false
      var text = String(readOut.text || "").replace(/\s+$/, "")
      agentUsage.readText = code === 0 ? text : "读不到那个窗格的输出"
    }
  }

  // 事件驱动：订阅 `hc events`。它的第一行就是全量快照（直接当第一帧，岛一上来就有
  // 东西），之后每行是一次变化 —— 收到就重新取一次全量（900ms 内合并，agent 刷屏时
  // 不会变成进程雨）。这替掉了原先挂在 herdr 插件上写戳文件的把戏：herdr-app 只有
  // mods，没有插件系统，而核心自己就推事件。底下两个 Timer 只是保险。
  Process {
    id: eventStream
    command: ["sh", "-c", "timeout 3600 " + agentUsage.eventCommand()]
    running: agentUsage.hc !== ""
    stdout: SplitParser { onRead: function(line) { agentUsage.onEvent(line) } }
    // server 没起、或者 `timeout 3600` 到期，都会走到这里；退避着重试，别每秒一个进程。
    onExited: function() { if (agentUsage.hc !== "") streamRetry.restart() }
  }

  function onEvent(line) {
    if (Board.parses(line)) agentUsage.takeBoard(line) // 第一行就是全量
    else wakeTimer.restart()
  }

  property int streamFails: 0
  Timer {
    id: wakeTimer
    interval: 900
    onTriggered: agentUsage.refreshBoard(true)
  }
  Timer {
    id: streamRetry
    interval: Math.min(60000, 3000 * (1 << Math.min(4, agentUsage.streamFails)))
    onTriggered: { agentUsage.streamFails += 1; eventStream.running = true }
  }

  // 两件事两个进程：server 在跑什么版本、盘上装的是什么版本（`hc` 就是 herdr-core
  // 的软链，所以 `hc -V` 是盘上版）。不拼成一条带引号的 shell —— 那正是上面栽过的地方。
  property string coreVer: ""
  property string serverJson: ""

  function refreshStatus() {
    if (agentUsage.hc === "" || statusProc.running || verRead.running) return
    verRead.running = true
    statusProc.running = true
  }
  // 两条回答拼成 Board.parseStatus 认的那一行（它按 TAB 分两半）。
  function applyStatus() {
    var s = Board.parseStatus(agentUsage.coreVer + "\t" + agentUsage.serverJson)
    agentUsage.herdrStale = s.stale
      ? "herdr-core 需重启：server " + s.server + " → 盘上 " + s.client : ""
  }
  Process {
    id: verRead
    command: [agentUsage.hc, "-V"]
    stdout: StdioCollector { id: verOut; waitForEnd: true }
    onExited: function(code) {
      agentUsage.coreVer = code === 0 ? String(verOut.text || "").trim() : ""
      agentUsage.applyStatus()
    }
  }
  Process {
    id: statusProc
    command: [agentUsage.hc, "server", "status", "--json"]
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    // 问不成就算没事：看板上不该多出一条说不清的错。
    onExited: function(code) {
      agentUsage.serverJson = code === 0 ? String(statusOut.text || "") : ""
      agentUsage.applyStatus()
    }
  }

  // 分支：把板子上出现的目录一次性交给一个 shell 循环问完（不是每个目录起一个进程），
  // 并且只在目录集合真的变了那天再问一次——所以板子开着还是关着都无所谓。
  function refreshBranches() {
    if (agentUsage.boardRows.length === 0) return
    var dirs = [], i, cwd
    for (i = 0; i < agentUsage.boardRows.length && dirs.length < 8; i++) {
      cwd = String(agentUsage.boardRows[i].cwd || "")
      if (cwd !== "" && dirs.indexOf(cwd) === -1) dirs.push(cwd)
    }
    dirs.sort() // 顺序会随行排序抖，key 只该认「集合变没变」
    var key = dirs.join("\u0001")
    if (key === "" || key === agentUsage.branchKey || branchProc.running) return
    agentUsage.branchKey = key
    var body = ""
    for (i = 0; i < dirs.length; i++) {
      body += 'printf "%s\\t%s\\n" ' + JSON.stringify(dirs[i])
        + ' "$(git -C ' + JSON.stringify(dirs[i]) + ' branch --show-current 2>/dev/null)"\n'
    }
    branchProc.command = ["sh", "-c", body]
    branchProc.running = true
  }
  Process {
    id: branchProc
    stdout: StdioCollector { id: branchOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      var next = {}
      var lines = String(branchOut.text || "").split("\n")
      for (var i = 0; i < lines.length; i++) {
        var tab = lines[i].indexOf("\t")
        if (tab <= 0) continue
        var name = lines[i].slice(tab + 1)
        if (name !== "") next[lines[i].slice(0, tab)] = name
      }
      agentUsage.branches = next
    }
  }

  // 保险：20 秒一次（事件流断了、或者 server 重启时看板不至于冻住）。
  Timer {
    interval: 20000
    repeat: true
    running: agentUsage.hc !== ""
    triggeredOnStart: true
    onTriggered: agentUsage.refreshBoard(false)
  }
  // 看板在眼前时勤一点：跳来跳去的时候延迟最难受，3 秒够跟手了。
  Timer {
    interval: 3000
    repeat: true
    running: agentUsage.hc !== "" && agentUsage.host.view === "sessions"
    triggeredOnStart: false
    onTriggered: agentUsage.refreshBoard(true)
  }
  // herdr-core 自身的版本差：一分钟一次，启动时立刻问一次（`hc` 路径到位就开始了）。
  Timer {
    interval: 60000
    repeat: true
    running: agentUsage.hc !== ""
    triggeredOnStart: true
    onTriggered: agentUsage.refreshStatus()
  }
}
