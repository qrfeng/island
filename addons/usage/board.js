// Agent 会话看板的归约逻辑，写成普通 JS 有两个原因：QML 里只留绑定，
// 以及 `node board.test.mjs` 能不带图形界面把规则全测一遍。
//
// 数据来源只有 herdr-core（`hc`）：`hc events --json` 的第一行是全量快照
// `{channel, seq, terminals:[完整记录]}`，`hc get <t> --json` 是其中一条。
// 所以这里的字段名就是 herdr-core 的字段名，中间不再放适配层。

// 快照、裸数组、单条记录都吃。读不到就当没有，别把上一次的好数据擦掉 ——
// 调用方先用 parses() 分清「真的没有」和「没读到」。
function parseList(text) {
  var data = readJson(text)
  if (Array.isArray(data)) return data
  if (data && Array.isArray(data.terminals)) return data.terminals
  if (data && typeof data.address === "string") return [data] // `hc get <t> --json`
  return []
}

// 「这句话是一份终端清单吗」：被 timeout 掐断的半截 JSON、和 `hc events` 变化行
// 那种 `{jsonrpc,method,params}` 都是 false —— 拿一行变化当快照会把整块板子擦空。
// 「server 在跑，但一个 agent 都没有」（`{"terminals":[]}`）才是真答案。
function parses(text) {
  var data = readJson(text)
  if (Array.isArray(data)) return true
  return !!(data && Array.isArray(data.terminals))
}

function readJson(text) {
  var raw = String(text === undefined || text === null ? "" : text).trim()
  if (raw === "") return null
  try { return JSON.parse(raw) } catch (e) { return null }
}

// `hc` 把每个终端的前台程序都报出来，所以「有前台程序」不等于「是 agent」：
//  shell 和一眼是脚本的那些不进板子。
var shells = { zsh: 1, bash: 1, sh: 1, dash: 1, fish: 1, nu: 1, csh: 1, tcsh: 1, ksh: 1, login: 1 }

// 是不是 agent：先认它报过的状态（herdr 的集成只有 agent 会报 status.app），
// 再认前台程序名 —— 刚起来还没来得及报状态的 agent 也得进板子。
function agentKind(t) {
  var rec = t || {}
  var app = String((rec.status || {}).app || "")
  if (app !== "") return app
  var name = String((rec.foreground || {}).name || "")
  if (name === "" || shells[name] === 1) return ""
  if (/\.(sh|bash|zsh|fish|py|rb|pl|ps1)$/i.test(name)) return ""
  return name
}

// 已结束的不该在活看板上当活人（旧 herdr 的 `agent list` 只给活的，这里同口径）。
function live(list) {
  var out = []
  var all = list || []
  for (var i = 0; i < all.length; i++) {
    var t = all[i] || {}
    if (String(t.state || "live") !== "live") continue
    if (agentKind(t) === "") continue
    out.push(t)
  }
  return out
}

// herdr 的状态顺序就是"谁该先打断你"的顺序；blocked 永远在最上面，error 紧跟它。
var order = { blocked: 0, error: 1, working: 2, done: 3, idle: 4 }

function rank(row) {
  var at = order[String((row && row.status) || "")]
  return at === undefined ? 5 : at
}

function statusLabel(status) {
  var s = String(status || "")
  if (s === "blocked") return "等你"
  if (s === "error") return "出错"
  if (s === "working") return "在跑"
  if (s === "done") return "完成"
  if (s === "idle") return "空闲"
  return "未知"
}

// 颜色只出"这一行该不该扎眼"，具体色值由 theme 决定（见 AgentsAddon.toneColor）。
function statusTone(status) {
  var s = String(status || "")
  if (s === "blocked" || s === "error") return "urgent"
  if (s === "working") return "accent"
  if (s === "done") return "done"
  return "muted"
}

// 标题栏只露目录末段：`~/code/api` 比 `/home/qrfeng/code/api` 好认。
function cwdTail(cwd, home) {
  var path = String(cwd || "")
  if (path === "") return ""
  var h = String(home || "")
  while (path.length > 1 && path.charAt(path.length - 1) === "/") path = path.slice(0, -1)
  if (h !== "" && path === h) return "~"
  if (h !== "" && path.indexOf(h + "/") === 0) return path.slice(h.length + 1)
  if (path === "/") return ""
  var parts = path.split("/")
  var last = parts[parts.length - 1]
  return last || path
}

// pi 把自己的会话 id 放在 argv 里（`--session <uuid>`）；mission 存的是会话文件路径，
// 尾上的 uuid 就是它。也认 argv 里任何一处 uuid，参数写法变了也不至于对不上。
function sessionId(argv) {
  var list = argv || []
  for (var i = 0; i + 1 < list.length; i++) {
    if (String(list[i]) === "--session") return String(list[i + 1])
  }
  for (var j = 0; j < list.length; j++) {
    var m = String(list[j]).match(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i)
    if (m) return m[0]
  }
  return ""
}

// 一个终端 -> 一行。key 用终端地址（`t2d`、`server/t2`）：跳过去、读输出都拿它当句柄。
// focus 是 herdr-app 报的"你正站在那个终端"，只有它能把「等你看」的记号抹掉。
function rowOf(t, home, focus) {
  var rec = t || {}
  var addr = String(rec.address || "")
  var st = rec.status || {}
  var labels = rec.labels || {}
  var fg = rec.foreground || {}
  var cwd = String(rec.cwd || fg.cwd || "")
  var where = String(labels.where || "")
  var status = String(st.state || "") || "unknown"
  var turn = Number(rec.turn || 0)
  var seen = Number(labels["herdr.seen"] || 0)
  return {
    key: addr,
    pane: addr,
    status: status,
    statusLabel: statusLabel(status),
    tone: statusTone(status),
    rank: rank({ status: status }),
    // 用户给这条会话起的任务名（labels.task）优先，其次是 herdr 自己的名字，
    // 再退回空间/页签名 —— 板子上认得出"这是哪一路"比认得出"这是个 t2f"重要。
    title: String(labels.task || rec.name || where || addr || "会话"),
    kind: agentKind(rec),
    folder: cwdTail(cwd, home),
    cwd: cwd,
    detail: where !== "" ? where : addr,
    where: where,
    focused: focus !== undefined && focus !== null && String(focus) !== "" && addr === String(focus),
    session: sessionId(fg.argv),
    turn: turn,
    // herdr 自己记的水位：labels["herdr.seen"] 是你上次看到这个终端时它是第几轮。
    // 岛不再自己采样猜这件事（旧版本要靠上一帧 + ttl 钉住），见 annotate。
    unseen: turn > seen,
    seq: Number(rec.status_ms || 0),
    attention: "",
    attentionLabel: ""
  }
}

function match(row, query) {
  var q = String(query || "").trim().toLowerCase()
  if (q === "") return true
  var fields = ["title", "folder", "pane", "kind", "detail", "where", "session", "statusLabel"]
  for (var i = 0; i < fields.length; i++) {
    if (String(row[fields[i]] || "").toLowerCase().indexOf(q) !== -1) return true
  }
  return false
}

function byUrgency(a, b) {
  var ka = a.atKey, kb = b.atKey
  if (ka !== kb) return ka - kb
  if (a.rank !== b.rank) return a.rank - b.rank
  if (a.focused !== b.focused) return a.focused ? -1 : 1
  if (a.seq !== b.seq) return b.seq - a.seq
  return String(a.title).localeCompare(String(b.title))
}

// 过滤 + 排序，不带「等你看」标记（测试和旧调用方用这个）。
function rows(agents, query, home, focus) {
  var list = live(agents)
  var out = []
  for (var i = 0; i < list.length; i++) {
    var row = rowOf(list[i], home, focus)
    if (!match(row, query)) continue
    row.atKey = 9
    out.push(row)
  }
  out.sort(byUrgency)
  return out
}

/* ---------- 「等你看」：herdr 记着水位，岛只负责说出来 ---------- */
// `turn` 每离开一次 working 就 +1，`labels["herdr.seen"]` 是你上次看它时它是第几轮
// （跳过去、或者在那个窗格里，herdr-app 就把水位推平）。所以：
//   blocked                -> waiting（它在等人，跟历史无关）
//   不跑了且 turn > seen    -> unseen（跑完了你没回去看）
//   正在跑                  -> 不标（turn 是这一轮的号，标了就是"你永远欠它一眼"）
//   这一帧就是你站着的窗格  -> 立刻松手
var attentionLabel = { waiting: "等你", unseen: "等你看" }
var attentionRank = { waiting: 0, unseen: 1 }

function flagsFor(rowsIn) {
  var flags = {}
  var list = rowsIn || []
  for (var i = 0; i < list.length; i++) {
    var r = list[i]
    var flag = ""
    if (r.status === "blocked") flag = "waiting"
    else if (r.unseen === true && r.status !== "working") flag = "unseen"
    if (r.focused === true) flag = ""
    flags[String(r.key)] = flag
  }
  return flags
}

// 全量会话 + 「等你看」标记。分组和过滤都不再碰标记的来源，
// 所以搜索时不会把没显示出来的终端的记号弄丢。
function annotate(agents, opts) {
  var o = opts || {}
  var list = rows(agents, "", o.home, o.focus)
  var flags = flagsFor(list)
  for (var i = 0; i < list.length; i++) {
    var r = list[i]
    r.attention = flags[String(r.key)] || ""
    r.attentionLabel = attentionLabel[r.attention] || ""
    r.atKey = attentionLabel[r.attention] === undefined ? 9 : attentionRank[r.attention]
  }
  list.sort(byUrgency)
  return { rows: list, flags: flags }
}

// ListPicker 的行：按 query 过滤，出现两个以上项目时才插分组标题行
// （一个项目时标题纯属噪音）。分组顺序 = 组内最急那一行的顺序。
function items(rowsIn, query) {
  var list = rowsIn || []
  var kept = []
  for (var i = 0; i < list.length; i++) if (match(list[i], query)) kept.push(list[i])
  var order2 = [], groups = {}
  for (i = 0; i < kept.length; i++) {
    var r = kept[i]
    var id = String(r.cwd || "") !== "" ? String(r.cwd) : "其它"
    if (!groups[id]) { groups[id] = []; order2.push({ id: id, label: r.folder !== "" ? r.folder : id, cwd: id }) }
    groups[id].push(r)
  }
  if (order2.length <= 1) return kept
  var out = []
  for (i = 0; i < order2.length; i++) {
    var g = order2[i]
    out.push({ header: true, disabled: true, key: "group:" + g.id, label: g.label, cwd: g.cwd, count: groups[g.id].length })
    out = out.concat(groups[g.id])
  }
  return out
}

// 传进来的应当是 live() 过滤后的记录（板子上数的就是板子上画的）。
function counts(agents) {
  var at = { blocked: 0, error: 0, working: 0, done: 0, idle: 0, unknown: 0, total: 0 }
  var list = agents || []
  for (var i = 0; i < list.length; i++) {
    var status = String(((list[i] || {}).status || {}).state || "") || "unknown"
    if (at[status] === undefined) status = "unknown"
    at[status] += 1
    at.total += 1
  }
  return at
}

// 磁贴和视图顶部那一行字："1 等你 · 2 等你看 · 1 在跑"。
// 什么都没发生就只说有几个空闲，再没有就空串（磁贴副标题不占地方）。
function summary(agents, flags) {
  var at = counts(agents)
  var unseen = 0
  for (var k in (flags || {})) if (flags[k] === "unseen") unseen += 1
  var parts = []
  if (at.blocked) parts.push(at.blocked + " 等你")
  if (unseen) parts.push(unseen + " 等你看")
  if (at.error) parts.push(at.error + " 出错")
  if (at.working) parts.push(at.working + " 在跑")
  if (!parts.length && at.total) parts.push(at.total + " 个空闲")
  return parts.join(" · ")
}

// 盘上的 herdr-core 比在跑的 server 新 = 老进程还占着 socket，新特性全在盘上睡觉
// （旧 herdr 升级就出过这件事，岛的事件插件当时静默瞎掉）。所以升完得有人说一句。
// 输入是 AgentsAddon 拼出来的一行：`hc -V` 的输出 + TAB + `hc server status --json`。
// server 没在跑时后半截是空的 —— 那时没有旧进程卡着，不算「需重启」。
function parseStatus(text) {
  var none = { stale: false, client: "", server: "" }
  var line = String(text === undefined || text === null ? "" : text)
  var tab = line.indexOf("\t")
  if (tab < 0) return none
  // `hc -V` 印的是 `hc 0.1.17`（`hc` 就是 herdr-core 的软链）；只认串里那个版本号，
  // 认不出来就当没读到 —— 拿半句 "hc" 去和 server 的版本比会假报警。
  var client = versionOf(String(line.slice(0, tab)))
  var server = ""
  try {
    var data = JSON.parse(String(line.slice(tab + 1)).trim())
    if (data && data.version) server = String(data.version)
  } catch (e) { return { stale: false, client: client, server: "" } }
  return { stale: client !== "" && server !== "" && client !== server, client: client, server: server }
}

// 从一行版本输出里挑出版本号：`hc 0.1.17` / `0.1.17` / `hc 0.1.17\n` 都算，
// 光一个词（没有数字点）不算。
function versionOf(text) {
  var m = String(text === undefined || text === null ? "" : text).match(/(\d+[.\d][\w.\-+]*)\s*$/)
  return m ? m[1] : ""
}
