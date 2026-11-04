// node board.test.mjs — exercises board.js without a running shell.
//
// board.js is a plain QML script (no module wrapper), so it is read and
// evaluated into an object here. Keep this file next to it: the reducer is the
// part of the board that can be wrong without anyone seeing it.
import fs from "node:fs"
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"

const src = fs.readFileSync(new URL("./board.js", import.meta.url), "utf8")
const board = new Function(`${src}
; return { parseList, parses, live, agentKind, rows, counts, summary, cwdTail, statusLabel,
    statusTone, rowOf, annotate, items, flagsFor, sessionId, parseStatus }`)()

// A herdr-core terminal record, shaped like one line of `hc events --json`
// (the snapshot) or `hc get <t> --json`. Keep these fields honest: the board
// reads exactly these, and there is no adapter in between to forgive a typo.
const term = (over = {}) => ({
  address: "t9", state: "live", cwd: "/home/q/me/work/api", turn: 0, status_ms: 0,
  labels: { where: "api / 1", "herdr.seen": "0" },
  status: { app: "pi", state: "idle" },
  foreground: { name: "pi", argv: ["/bin/pi"] },
  ...over
})

// ---------- parseList / parses ----------
assert.deepEqual(board.parseList(""), [])
assert.deepEqual(board.parseList("not json"), [])
assert.deepEqual(board.parseList(JSON.stringify({ hi: 1 })), [])
assert.equal(board.parseList(JSON.stringify([term()])).length, 1)
// The snapshot envelope (`hc events --json`, first line).
assert.equal(board.parseList(JSON.stringify({ channel: null, seq: 7, terminals: [term(), term({ address: "t8" })] })).length, 2)
// One record (`hc get <t> --json`).
assert.equal(board.parseList(JSON.stringify(term())).length, 1)
// A half-read snapshot is not the same as "no agents": parses() tells them apart.
assert.equal(board.parses('{"terminals":['), false)
assert.equal(board.parses('{"terminals":[]}'), true)
assert.equal(board.parses(""), false)
// 事件流的变化行长得也像 JSON，但它不是一份清单：拿它当快照会把板子擦空。
assert.equal(board.parses(JSON.stringify({
  jsonrpc: "2.0", method: "event", params: { terminal: "t2d", type: "foreground", data: { address: "t2d" } }
})), false)

// ---------- live: what earns a row ----------
assert.deepEqual(board.live([term({ address: "a" }), term({ address: "b", state: "finished" })]).map(t => t.address), ["a"])
// A shell with a foreground program is not an agent session.
assert.equal(board.agentKind({ foreground: { name: "zsh" } }), "")
assert.equal(board.agentKind({ foreground: { name: "bash" } }), "")
assert.equal(board.agentKind({ foreground: { name: "watch-fleet.sh" } }), "")
// An agent that reports status is, even with an unknown foreground name; one that
// has not reported yet still counts by program name.
assert.equal(board.agentKind({ status: { app: "pi" }, foreground: { name: "node" } }), "pi")
assert.equal(board.agentKind({ foreground: { name: "claude" } }), "claude")
assert.equal(board.live([term({ foreground: { name: "zsh", argv: ["/usr/bin/zsh"] }, status: null })]).length, 0)

// ---------- cwdTail ----------
assert.equal(board.cwdTail("/home/q/me/work/api"), "api")
assert.equal(board.cwdTail("/home/q/me/work/api/"), "api")
assert.equal(board.cwdTail("/"), "")
assert.equal(board.cwdTail(""), "")
assert.equal(board.cwdTail("/home/q", "/home/q"), "~")
assert.equal(board.cwdTail("/home/q/", "/home/q"), "~")
assert.equal(board.cwdTail("/home/q/me", "/home/q"), "me")
assert.equal(board.cwdTail("/home/q/me"), "me") // no home given -> plain tail

// ---------- sessionId ----------
assert.equal(board.sessionId(["/bin/pi", "--session", "01a19f2c-9f66-725d-b48e-88d3e309af24"]),
  "01a19f2c-9f66-725d-b48e-88d3e309af24")
assert.equal(board.sessionId(["/bin/pi", "/tmp/x_01a19f2c-9f66-725d-b48e-88d3e309af24.jsonl"]),
  "01a19f2c-9f66-725d-b48e-88d3e309af24")
assert.equal(board.sessionId(["/usr/bin/zsh"]), "")

// ---------- rows: order, tie-breaks ----------
const mixed = [
  term({ address: "p-idle", status: { app: "pi", state: "idle" }, labels: { task: "z" } }),
  term({ address: "p-work", status: { app: "pi", state: "working" }, labels: { task: "b" } }),
  term({ address: "p-block", status: { app: "pi", state: "blocked" }, labels: { task: "a" } }),
  term({ address: "p-what", status: { app: "pi", state: "weird" }, labels: { task: "c" } }),
  term({ address: "p-err", status: { app: "pi", state: "error" }, labels: { task: "e" } }),
  term({ address: "p-done", status: { app: "pi", state: "done" }, labels: { task: "d" } })
]
assert.deepEqual(board.rows(mixed).map(r => r.pane),
  ["p-block", "p-err", "p-work", "p-done", "p-idle", "p-what"])
// Same rank: the focused one first, then the most recent status change.
const same = [
  term({ address: "x1", status: { app: "pi", state: "working" }, status_ms: 5 }),
  term({ address: "x2", status: { app: "pi", state: "working" }, status_ms: 9 }),
  term({ address: "x3", status: { app: "pi", state: "working" }, status_ms: 7 })
]
assert.deepEqual(board.rows(same, "", "", "x2").map(r => r.pane), ["x2", "x3", "x1"])
// Alphabetical only when nothing else separates them.
const tie = [term({ address: "t2", labels: { task: "beta" } }), term({ address: "t1", labels: { task: "alpha" } })]
assert.deepEqual(board.rows(tie).map(r => r.pane), ["t1", "t2"])

// ---------- rowOf: what a row is made of ----------
const one = board.rows([term({
  address: "t2d", turn: 30, status_ms: 1234, cwd: "/home/q",
  labels: { task: "T·场景17", where: "测试 / 1", "herdr.seen": "30" },
  foreground: { name: "pi", argv: ["/bin/pi", "--session", "01a19f2c-9f66-725d-b48e-88d3e309af24"] }
})], "", "/home/q")[0]
assert.equal(one.key, "t2d")
assert.equal(one.pane, "t2d") // the address is the handle for focus and read
assert.equal(one.title, "T·场景17")
assert.equal(one.where, "测试 / 1")
assert.equal(one.folder, "~")
assert.equal(one.turn, 30)
assert.equal(one.unseen, false) // seen is level with turn -> 看过了
assert.equal(one.session, "01a19f2c-9f66-725d-b48e-88d3e309af24")
assert.equal(one.kind, "pi")
assert.equal(one.focused, false)
assert.equal(board.rows([term({ address: "t2d" })], "", "", "t2d")[0].focused, true)
// 名字的来源一级级退：任务名 > herdr 的名字 > 空间/页签 > 地址。
assert.equal(board.rows([term({ labels: { where: "w / 1" }, name: "mon" })])[0].title, "mon")
assert.equal(board.rows([term({ labels: { where: "w / 1" } })])[0].title, "w / 1")
assert.equal(board.rows([term({ labels: {} })])[0].title, "t9")
// 跑完没看 = turn 走在 herdr 记的水位前面。
assert.equal(board.rows([term({ turn: 84, labels: { "herdr.seen": "83" } })])[0].unseen, true)
assert.equal(board.rows([term({ turn: 84, labels: {} })])[0].unseen, true)
assert.equal(board.rows([term({ turn: 0, labels: { "herdr.seen": "0" } })])[0].unseen, false)

// ---------- rows: query ----------
const found = board.rows([term({ address: "a", cwd: "/home/q/me/work/api" })], "api")
assert.equal(found.length, 1)
assert.equal(board.rows([term({ address: "a" })], "nomatch").length, 0)
// The folder tail is searchable even though the full path is not shown.
assert.equal(board.rows([term({ address: "a" })], "api").length, 1)
// 空间/页签和会话 id 也搜得到。
assert.equal(board.rows([term({ address: "a", labels: { where: "wms / 四工位" } })], "四工位").length, 1)
assert.equal(board.rows([term({ address: "a", foreground: { name: "pi", argv: ["--session", "01a19f2c-9f66-725d-b48e-88d3e309af24"] } })],
  "01a19f2c").length, 1)

// ---------- counts / summary ----------
const crowd = [
  term({ address: "a", status: { app: "pi", state: "blocked" } }),
  term({ address: "b", status: { app: "pi", state: "working" } }),
  term({ address: "c", status: { app: "pi", state: "done" }, turn: 3, labels: { "herdr.seen": "2" } }),
  term({ address: "d", status: { app: "pi", state: "error" } })
]
const annotated = board.annotate(crowd, { home: "/home/q", focus: "" })
assert.deepEqual(board.counts(board.live(crowd)),
  { blocked: 1, error: 1, working: 1, done: 1, idle: 0, unknown: 0, total: 4 })
// 等你 > 等你看 > 出错 > 在跑；"完成" 不再单列（它一定同时是「等你看」）。
assert.equal(board.summary(board.live(crowd), annotated.flags), "1 等你 · 1 等你看 · 1 出错 · 1 在跑")
assert.equal(board.summary([term({ address: "z" })], {}), "1 个空闲")
assert.equal(board.summary([], {}), "")

// ---------- labels and tones ----------
assert.equal(board.statusLabel("blocked"), "等你")
assert.equal(board.statusLabel("error"), "出错")
assert.equal(board.statusLabel("working"), "在跑")
assert.equal(board.statusLabel("nope"), "未知")
assert.equal(board.statusTone("blocked"), "urgent")
assert.equal(board.statusTone("error"), "urgent")
assert.equal(board.statusTone("working"), "accent")
assert.equal(board.statusTone("done"), "done")
assert.equal(board.statusTone("idle"), "muted")

// ---------- 「等你看」标记（水位由 herdr 记，岛不自己采样） ----------
const flag = (over, focus) => board.flagsFor(board.rows([term(over)], "", "", focus))[String(
  board.rows([term(over)], "", "", focus)[0].key)]
// 跑完了、水位没跟上 = 等你看
assert.equal(flag({ status: { app: "pi", state: "done" }, turn: 5, labels: { "herdr.seen": "4" } }), "unseen")
// 跳过去看过（herdr-app 把水位推平，或者这一帧你就站着）=> 松手
assert.equal(flag({ status: { app: "pi", state: "done" }, turn: 5, labels: { "herdr.seen": "5" } }), "")
assert.equal(flag({ status: { app: "pi", state: "done" }, turn: 5, labels: { "herdr.seen": "4" } }, "t9"), "")
// 在跑的不标：turn 就是这一轮的号，标了等于"你永远欠它一眼"
assert.equal(flag({ status: { app: "pi", state: "working" }, turn: 5, labels: { "herdr.seen": "4" } }), "")
// 从没动过的不该凭空长记号
assert.equal(flag({ status: { app: "pi", state: "idle" }, turn: 0, labels: { "herdr.seen": "0" } }), "")
// blocked 永远算等你；批准完继续跑，红色当场退掉
assert.equal(flag({ status: { app: "pi", state: "blocked" } }), "waiting")
assert.equal(flag({ status: { app: "pi", state: "working" }, turn: 6, labels: { "herdr.seen": "5" } }), "")

// ---------- annotate：全量 + 标记 + 顺序 ----------
const many = [
  term({ address: "w1", cwd: "/home/q/api", status: { app: "pi", state: "idle" }, labels: { task: "idle" } }),
  term({ address: "w2", cwd: "/home/q/api", status: { app: "pi", state: "done" }, turn: 9, labels: { task: "done", "herdr.seen": "8" } }),
  term({ address: "w3", cwd: "/home/q/api", status: { app: "pi", state: "blocked" }, labels: { task: "wait" } })
]
const an = board.annotate(many, { home: "/home/q", focus: "" })
// 顺序：等你处理(blocked) > 等你看(跑完没回来看) > 空闲
assert.deepEqual(an.rows.map(r => r.pane), ["w3", "w2", "w1"])
assert.deepEqual(an.rows.map(r => r.attentionLabel), ["等你", "等你看", ""])

// ---------- items：分组标题 ----------
// 同目录的多条会话要有标题，不同目录要分组。
const grouped = board.annotate([
  term({ address: "g1", cwd: "/home/q/api", labels: { task: "alpha" } }),
  term({ address: "g2", cwd: "/home/q/api", labels: { task: "beta" } }),
  term({ address: "g3", cwd: "/home/q/other", labels: { task: "gamma" } })
], { home: "/home/q" })
const g = board.items(grouped.rows, "")
assert.equal(g.filter(r => r.header === true).length, 2)
assert.deepEqual(g.filter(r => r.header === true).map(r => r.label), ["api", "other"])
// 搜索搜到只剩一个项目时，标题也跟着消失（规则只有一条：多于一个项目才分组长）
assert.equal(board.items(grouped.rows, "alpha").length, 1)
// 只剩一个项目时不该有标题
const single = board.annotate([term({ address: "g1", cwd: "/home/q/api" })], { home: "/home/q" })
assert.equal(board.items(single.rows, "").filter(r => r.header === true).length, 0)

// ---------- parseStatus：盘上的 herdr-core 比在跑的 server 新 ----------
// AgentsAddon 把两问拼成一行喂进来：`hc -V` + TAB + `hc server status --json`。
const statusLine = (client, server) => `${client}\t${JSON.stringify(server)}`
assert.deepEqual(board.parseStatus(statusLine("hc 0.1.18", { version: "0.1.17", pid: 9 })),
  { stale: true, client: "0.1.18", server: "0.1.17" })
assert.equal(board.parseStatus(statusLine("hc 0.1.17", { version: "0.1.17" })).stale, false)
// server 没在跑（后半截空）⇒ 没有旧进程卡着，不该说「需重启」，但版本要报得出来
assert.deepEqual(board.parseStatus(statusLine("hc 0.1.18", "")), { stale: false, client: "0.1.18", server: "" })
// 字段缺了也不抛
assert.deepEqual(board.parseStatus(""), { stale: false, client: "", server: "" })
assert.deepEqual(board.parseStatus("hc 0.1.18\t{"), { stale: false, client: "0.1.18", server: "" })
assert.deepEqual(board.parseStatus("hc\t{}"), { stale: false, client: "", server: "" })

// ---------- against the machine, when herdr-core is here ----------
let snap = null
try {
  snap = execFileSync("sh", ["-c", "command -v hc >/dev/null 2>&1 && timeout 0.6 hc events --json 2>/dev/null | head -1 || true"],
    { encoding: "utf8" })
} catch (e) { snap = null }
if (snap && snap.trim()) {
  const recs = board.live(board.parseList(snap))
  assert.equal(board.parses(snap), true)
  recs.forEach(r => {
    const row = board.rowOf(r, "/home", "")
    assert.ok(row.key !== "", "every live agent has an address")
    assert.ok(row.title !== "", "every row has something to show")
    assert.ok(["blocked", "error", "working", "done", "idle", "unknown"].includes(row.status))
    assert.equal(r.state, "live")
  })
  console.log(`live machine: ${recs.length} agent session(s), ${board.summary(recs, board.flagsFor(board.rows(recs)))}`)
} else {
  console.log("live machine: hc not here or no server -> skipped")
}

console.log("board.js: all assertions passed")
