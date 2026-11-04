import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Missions: pi-subagents' durable records, on the island, read-only.
//
// A mission is the record pi-subagents keeps for delegated work under
// `~/.pi/agent/missions/` - objective, lifecycle status, linked runs and their
// token totals, open decisions, receipts. It survives compaction and restarts,
// which is the whole reason to look at it here: the island is where you notice
// that something is still waiting for you.
//
// Nothing in this addon writes. Starting, pausing and closing missions belongs
// to the agent (`mission.create` / `mission.update` / `mission.close`), and the
// records are that extension's store - the island reads it the same way the Task
// list reads a todo.txt another program also edits. missions.py beside this file
// does the reading; one `watch` process prints the whole list as one line of
// JSON whenever anything under the store changes, so the tile and the view always
// show the same numbers.
//
// Two things the records force on us: a mission auto-created from a prompt keeps
// `[prompt redacted]` as its title (only an explicit `mission: {title: ...}` is
// stored), so rows lead with the project directory; and the index can lag its
// record by a beat, so missions.py reads the record as the source of truth.
Addon {
  id: missionBoard
  views: [{ name: "missions", width: 440, padding: 22, component: missionsView }]
  tiles: [{ key: "missions", title: "任务", component: missionsTile }]

  Component {
    id: missionsView
    MissionsView { host: missionBoard.host; board: missionBoard; active: missionBoard.host.view === "missions" }
  }
  Component {
    id: missionsTile
    MissionsTile { board: missionBoard; center: parent.center }
  }

  // ---------- settings (Settings > Addons > Missions) ----------

  readonly property string defaultDir: "~/.pi/agent/missions"
  readonly property string dir: {
    var own = String(addon.option("path") || "").trim()
    return own !== "" ? own : defaultDir
  }
  // How far back finished (or failed) missions stay listed.
  readonly property var doneChoices: ({ "Hide": 0, "Last 7 days": 7, "Last 30 days": 30,
    "Always": -1 })
  readonly property int doneDays: {
    var own = doneChoices[String(addon.option("done"))]
    return own === undefined ? 7 : own
  }
  readonly property string script:
    host.addons.path(Qt.resolvedUrl("missions.py"))

  // ---------- the list ----------

  readonly property var empty: ({ store: "", generatedAt: 0, missions: [], stale: 0,
    skipped: 0, missing: false })
  property var doc: empty
  // The watcher's list before this addon's own filter. `--done-days` cannot
  // express "hide the finished ones": 0 means "no window" over in missions.py,
  // so the settings option "不显示" is applied here instead.
  readonly property var raw: doc.missions || []
  readonly property var missions: {
    var list = missionBoard.doneDays === 0
      ? raw.filter(function (m) { return m.terminal !== true }) : raw.slice()
    // The index is newest-first, which buries the one mission you owe an answer
    // to under the finished experiments you cannot even read. Owe-you comes first.
    return list.sort(function (a, b) {
      var w = (missionBoard.isWaiting(b) ? 1 : 0) - (missionBoard.isWaiting(a) ? 1 : 0)
      if (w !== 0) return w
      var t = (a.terminal === true ? 1 : 0) - (b.terminal === true ? 1 : 0)
      if (t !== 0) return t
      return String(b.updatedAt || "").localeCompare(String(a.updatedAt || ""))
    })
  }
  // Finished ones this option keeps off the list (the time window's own
  // dropouts are the script's `skipped`).
  readonly property int hidden: raw.length - missions.length
  readonly property bool missing: doc.missing === true
  // Missions the index still lists but whose record is gone (terminal retention).
  readonly property int stale: Number(doc.stale) || 0
  readonly property int skipped: Number(doc.skipped) || 0

  readonly property int running: countWhere(function (m) { return m.status === "active" })
  // An open decision gates the mission even while pi-subagents keeps its
  // lifecycle status (only active/completed ones flip to needs_decision), so the
  // tile and the card both judge by the decision, not by the status label.
  function isWaiting(m) {
    return m.status === "needs_decision" || m.status === "needs-attention"
      || m.status === "budget-exhausted" || (m.openDecisions || []).length > 0
  }
  readonly property int waiting: countWhere(isWaiting)
  readonly property int open: countWhere(function (m) { return m.terminal !== true })
  readonly property int tokens: {
    var sum = 0
    for (var i = 0; i < missions.length; ++i) sum += Number(missions[i].tokens) || 0
    return sum
  }
  readonly property bool loading: doc.generatedAt === 0 && !failed
  readonly property string error: failed ? "读不了 " + script : ""

  property bool failed: false
  property int failures: 0
  property bool reading: true

  function countWhere(test) {
    var n = 0
    for (var i = 0; i < missions.length; ++i) if (test(missions[i])) ++n
    return n
  }

  function apply(line) {
    var text = String(line || "").trim()
    if (text === "" || text.charAt(0) !== "{") return
    var next
    try { next = JSON.parse(text) } catch (e) { return }
    if (!next || !Array.isArray(next.missions)) return
    doc = next
    failures = 0
  }

  // The watcher died three times in a row: stop retrying and say so, rather than
  // spinning against a store we cannot read.
  Timer {
    id: retry
    interval: 2000
    onTriggered: missionBoard.reading = true
  }

  Process {
    id: watcher
    running: missionBoard.reading
    command: ["python3", missionBoard.script, "--dir", missionBoard.dir,
      "--done-days", String(missionBoard.doneDays), "watch", "--interval", "1"]
    stdout: SplitParser { onRead: function (line) { missionBoard.apply(line) } }
    onExited: {
      if (!missionBoard.reading) return
      missionBoard.reading = false
      if (++missionBoard.failures >= 3) { missionBoard.failed = true; return }
      retry.restart()
    }
  }

  // ---------- handing the work back to pi ----------

  // Nothing here edits a record. pi-subagents owns that store, the index that
  // points into it and the retention sweep that prunes both, and it takes writes
  // only through its own tool (`mission.resolve-decision`, `mission.close`,
  // `mission.update`) - there is no CLI for them, `bin` is just the installer. So
  // a click prepares the exact ask and hands it over; the agent is what writes.
  property string note: ""
  function say(text) {
    note = String(text || "")
    noteFade.restart()
  }
  Timer {
    id: noteFade
    interval: 2600
    onTriggered: missionBoard.note = ""
  }

  // A record's title can be `[prompt redacted]`, so the ask quotes ids: those are
  // the only handles that survive every path a mission took to get here.
  function askFor(m) {
    var id = String(m && m.id || "")
    if (id === "") return ""
    var ids = (m && m.openDecisionIds) || []
    if (ids.length > 0) {
      return "用 mission.resolve-decision 回答 mission " + id + " 的 decision "
        + String(ids[0]) + "，并把结论写回那条记录。"
    }
    var title = String(m && m.title || "")
    return "用 mission.close 收口 mission " + id + (title !== "" ? "（" + title + "）" : "")
      + "，收口前先用 mission.show 对一遍 objective。"
  }
  function handoff(m) {
    var ask = missionBoard.askFor(m)
    if (ask === "") return
    Quickshell.clipboardText = ask
    var what = ((m && m.openDecisionIds) || []).length > 0
      ? "回答那条 decision" : "收口这条 mission"
    missionBoard.say("已复制指令 · 粘给 pi 就能" + what)
  }

  // ---------- the pane that owns it ----------

  // `ownerSessionId` 是 pi 的会话文件路径，尾上那个 uuid 就是会话 id，而
  // herdr-core 把 agent 的命令行存进 `foreground.argv`（pi 写的是
  // `--session <uuid>`）—— 所以跳转不需要读会话文件，一次查找就够。只在点击时问：
  // 拿一份全量快照只要 4ms，但 mission 列表不是背地轮询 herdr 的理由。
  property string hc: ""
  property string herdrApp: ""
  Process {
    id: herdrFinder
    command: ["sh", "-c", 'printf "%s\\t%s\\n" "$(command -v hc 2>/dev/null)" "$(command -v herdr-app 2>/dev/null)"']
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parts = String(text).trim().split("\t")
        var core = String(parts[0] || "")
        var app = String(parts[1] || "")
        missionBoard.hc = core.indexOf("/") === 0 ? core : ""
        missionBoard.herdrApp = app.indexOf("/") === 0 ? app : ""
      }
    }
    Component.onCompleted: running = true
  }

  // `hc events` 是个订阅，读够一行不会自己走（实测拖到 15 秒），所以拿 timeout 掐。
  readonly property string snapCmd: missionBoard.hc === "" ? "" : (
    "timeout 0.4 '" + missionBoard.hc + "' events --json 2>/dev/null | head -1")

  property string jumpFor: ""
  Process {
    id: paneLookup
    command: ["sh", "-c", missionBoard.snapCmd]
    stdout: StdioCollector { id: paneOut; waitForEnd: true }
    onExited: missionBoard.paneFound(String(paneOut.text || ""))
  }
  Process {
    id: focusProc
    stderr: StdioCollector { id: focusErr; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) missionBoard.say("跳不过去：" + String(focusErr.text || "").trim().split("\n").slice(-1)[0])
    }
  }

  function jump(m) {
    var session = String(m && m.ownerSessionId || "")
    if (session === "") { missionBoard.say("这条 mission 没记会话"); return }
    if (missionBoard.hc === "") { missionBoard.say("这台机器上没有 herdr-core"); return }
    if (missionBoard.snapCmd === "" || paneLookup.running) return
    missionBoard.jumpFor = session
    paneLookup.running = true
  }

  function paneFound(line) {
    var session = missionBoard.jumpFor
    missionBoard.jumpFor = ""
    var m = String(session).match(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i)
    var want = m ? m[0] : ""
    var pane = ""
    try {
      var data = JSON.parse(String(line || ""))
      var list = (data && Array.isArray(data.terminals)) ? data.terminals : []
      for (var i = 0; i < list.length; ++i) {
        var t = list[i] || {}
        if (String(t.state || "") !== "live") continue
        var argv = (t.foreground || {}).argv || []
        for (var j = 0; j < argv.length; ++j) {
          if (String(argv[j]).indexOf(want) !== -1) { pane = String(t.address || ""); break }
        }
        if (pane !== "") break
      }
    } catch (e) {
      pane = ""
    }
    if (want === "" || pane === "") {
      missionBoard.say("herdr 里没在跑这个会话，多半已经结束了")
      return
    }
    if (missionBoard.herdrApp === "") { missionBoard.say("跳不过去：没有 herdr-app"); return }
    // Out of the way: the point is the agent's pane, not the island. 挪焦点是
    // herdr-app（窗口）的活，herdr-core 只管清单和读屏。
    missionBoard.host.view = "rest"
    focusProc.command = [missionBoard.herdrApp, "do", "agent.focus", "--terminal", pane]
    focusProc.running = true
  }

  // A settings change is a new document, so re-read rather than show the old one.
  function reread() {
    missionBoard.failed = false
    missionBoard.failures = 0
    missionBoard.doc = missionBoard.empty
    if (watcher.running) watcher.restart()
    else missionBoard.reading = true
  }
  onDirChanged: reread()
  onDoneDaysChanged: reread()
}
