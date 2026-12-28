import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../../components/KeyNames.js" as KeyNames

<<<<<<< HEAD
// Plugins added with `omarchy plugin add` (every third-party plugin but the
// bar in use, and not the island's own notifications companion, which setup
// manages), plus the Omarchy panels worth summoning here (Wi-Fi QR, speed
// test, reminders, image picker — see `wanted`). An island view (PluginList)
// and, per openable plugin, a control center tile (PluginTile); one count
// tile (PluginsTile) opens the list itself.
//
// Enter opens an enabled panel, overlay, or menu plugin through the shell, or
// a bar widget Island hosts (see services/BarWidgetHost). A plugin with no
// panel of its own is opened through the desktop entry that carries its
// command instead (hyprmoncfg's layout editor runs in a floating terminal
// this way). A plugin with neither gets told so, rather than silently
// switched off — Enter used to disable every bar widget it was pressed on.
Addon {
  id: pluginsAddon
  views: [{ name: "plugins", width: 520, component: pluginList }]
  tiles: [{ key: "list", title: "插件", component: pluginsTile }]
    .concat(all.filter(function(p) { return p.openable && p.enabled })
      .map(function(p) { return { key: p.id, title: p.name, component: pluginTile } }))
=======
// Plugins added with `omarchy plugin add`, as an island view (see PluginList),
// as a control center zone of tiles for the plugins the user pinned
// ("pinned", drawn by PluginsZone), and as a control center tile for each
// (see PluginTile), keyed "plugins.<plugin id>": it stays out of the control
// grid until added from the add panel (see Controls.isShown), then sits among
// the controls like any of them. The zone's pins and the grid's tiles are
// kept apart.
Addon {
  id: pluginsAddon
  views: [{ name: "plugins", width: 520, component: pluginList }]
  zones: ({ pinned: pinnedZone })
  tiles: all.map(function(entry) { return { key: entry.id, title: entry.name, component: pluginTile } })
>>>>>>> origin/main
  Component {
    id: pluginList
    PluginList { addon: pluginsAddon; host: pluginsAddon.host; active: pluginsAddon.host.view === "plugins" }
  }
  Component {
    id: pinnedZone
    PluginsZone { addon: pluginsAddon; center: parent.center; zoneSize: parent.zoneSize }
  }
  Component {
    id: pluginTile
    PluginTile {
      center: parent.center
      addon: pluginsAddon
      // A stand-in for the moment a reloaded list drops it.
      entry: pluginsAddon.entryFor(String(parent.controlKey).slice(pluginsAddon.addon.id.length + 1))
        || ({ id: "", name: "", enabled: false, openable: false })
    }
  }
  Component {
    id: pluginsTile
    PluginsTile { plugins: pluginsAddon; center: parent.center }
  }

  readonly property var openKinds: ["panel", "overlay", "menu"]
  // Overlays the island already does better itself, so offering Omarchy's
  // copy of them would only be a second, worse door to the same room.
  readonly property var replaced: ["omarchy.clipboard", "omarchy.emojis", "omarchy.menu", "omarchy.osd"]
  function wanted(p) {
    var kinds = p.kinds || []
    if (p.id === "guilhermerisu.notifications") return false
    if (!p.firstParty) return kinds.indexOf("bar") === -1
    // Omarchy's own panels: only the ones that are switched on, since the
    // disabled ones are off for a reason and this list is not where you
    // decide that about the built-in shell.
    return !!p.enabled && pluginsAddon.replaced.indexOf(p.id) === -1
      && kinds.some(function(k) { return pluginsAddon.openKinds.indexOf(k) !== -1 })
  }
  property var listed: []
  property bool loading: false
  // Every wanted plugin, with whether it opens (a panel, overlay, menu, or a
  // bar widget Island hosts), whether it is Omarchy's own, and the desktop
  // entry that can launch it when nothing else can.
  readonly property var all: listed.map(function(p) {
    return Object.assign({}, p, {
      openable: p.kinds.some(function(k) { return pluginsAddon.openKinds.indexOf(k) !== -1 })
        || pluginsAddon.host.barWidgets.has(p.id),
      launcher: pluginsAddon.launchers[p.id] || ""
    })
  })
<<<<<<< HEAD
  // Tile readings, so the count tile says something before the list is ever
  // opened. -1 until the first read lands.
  readonly property int total: loading || listed.length === 0 ? (listed.length ? all.length : -1) : all.length
  readonly property int enabled: all.filter(function(p) { return p.enabled }).length
=======
  // What a plugin shows as its icon, as { text, family } (an empty family: the
  // island's icon font): what its bar widget draws, else the puzzle. Kept apart
  // from `all`, so an icon that changes doesn't rebuild the tiles.
  function iconOf(id) {
    return host.barWidgets.iconOf(id) || { text: "󰐱", family: "" }
  }
>>>>>>> origin/main
  function entryFor(id) {
    for (var i = 0; i < all.length; i++) if (all[i].id === id) return all[i]
    return null
  }

  // The plugins pinned to the Plugins zone, in order: the settings hold their
  // ids. One that's gone stays saved, not shown.
  readonly property var pinnedIds: String(host.settings.pluginsZonePinned || "").split(",")
    .filter(function(id) { return id !== "" })
  readonly property var pinned: pinnedIds.map(entryFor).filter(function(entry) { return !!entry })
  function savePinned(ids) {
    host.settings.pluginsZonePinned = ids.join(",")
  }
  // Pins `id`, or moves it if pinned already: before the pinned plugin
  // `beforeId`, or at the end without it.
  function pin(id, beforeId) {
    var ids = pinnedIds.filter(function(other) { return other !== id })
    var at = beforeId ? ids.indexOf(beforeId) : -1
    ids.splice(at === -1 ? ids.length : at, 0, id)
    savePinned(ids)
  }
  function unpin(id) {
    savePinned(pinnedIds.filter(function(other) { return other !== id }))
  }

  Component.onCompleted: refresh()
  Connections {
    target: pluginsAddon.host
    function onViewChanged() { if (pluginsAddon.host.view === "controls") pluginsAddon.refresh() }
  }

  Process {
    id: listProc
    command: ["omarchy-plugin-list", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        pluginsAddon.loading = false
        try {
          pluginsAddon.listed = JSON.parse(text).filter(pluginsAddon.wanted).map(function(p) {
            return {
              key: p.id, id: String(p.id), name: String(p.name || p.id), kinds: p.kinds || [],
              enabled: !!p.enabled, canDisable: p.canDisable !== false, system: !!p.firstParty
            }
          })
          pluginsAddon.resolveLaunchers(pluginsAddon.all.filter(function(p) { return !p.openable }))
        } catch (e) {}
      }
    }
  }
  function refresh() {
    if (listProc.running) return
    loading = true
    listProc.running = true
    keysProc.running = true
    // Slower, and these rarely change: not each time the control center opens.
    if (host.view !== "controls") boundProc.running = true
  }

  // Plugins whose kinds the island cannot open (a bar widget, a headless
  // service) usually still ship a desktop entry that runs their command.
  property var launchers: ({})
  Process {
    id: launcherProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var found = {}
        String(text).split("\n").forEach(function(line) {
          var at = line.indexOf("\t")
          if (at > 0 && line.slice(at + 1) !== "") found[line.slice(0, at)] = line.slice(at + 1)
        })
        pluginsAddon.launchers = found
      }
    }
  }
  function resolveLaunchers(closed) {
    if (launcherProc.running || !closed.length) return
    launcherProc.command = ["bash", "-c", pluginsAddon.launcherProbe, "--"].concat(closed.map(function(p) { return p.id }))
    launcherProc.running = true
  }
  // One pass over the plugins with no panel the island can open, asking which
  // desktop entry carries their command. The user's applications dir wins, and
  // a `NoDisplay=true` entry never does: those are aliases kept for
  // `gtk-launch`, not entries meant to be picked.
  readonly property string launcherProbe: [
    "for id in \"$@\"; do",
    "  tok=${id##*.}",
    "  [ ${#tok} -ge 4 ] || continue",
    "  exact=; prefix=",
    "  for d in \"$HOME/.local/share/applications\" /usr/share/applications; do",
    "    [ -d \"$d\" ] || continue",
    "    for f in \"$d/$tok.desktop\" \"$d/$tok-\"*.desktop; do",
    "      [ -e \"$f\" ] || continue",
    "      b=${f##*/}; b=${b%.desktop}",
    "      grep -q '^[[:space:]]*NoDisplay=true' \"$f\" && continue",
    "      if [ \"$b\" = \"$tok\" ]; then { [ -n \"$exact\" ] || exact=$b; }; else { [ -n \"$prefix\" ] || prefix=$b; }; fi",
    "    done",
    "  done",
    "  printf '%s\\t%s\\n' \"$id\" \"${exact:-$prefix}\"",
    "done"
  ].join("\n")

  // Each plugin's shortcut, by plugin id (see companion/bindings.sh): set in
  // Settings, else bound elsewhere (the user's own bindings).
  readonly property var keysById: Object.assign({}, boundKeys, savedKeys)
  property var savedKeys: ({})
  property var boundKeys: ({})
  Process {
    id: boundProc
    command: ["bash", pluginsAddon.host.setup.companionDir + "/bindings.sh", "bound"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var keys = {}
        String(text || "").split("\n").forEach(function(line) {
          var cols = line.split("\t")
          var match = String(cols[2] || "").match(/^omarchy-shell shell toggle (\S+)/)
          if (match && !keys[match[1]]) keys[match[1]] = cols[0]
        })
        pluginsAddon.boundKeys = keys
      }
    }
  }
  Process {
    id: keysProc
    command: ["bash", pluginsAddon.host.setup.companionDir + "/bindings.sh", "list"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var keys = {}
        String(text || "").split("\n").forEach(function(line) {
          var cols = line.split("\t")
          if (cols[0].indexOf("plugin:") === 0) keys[cols[0].slice(7)] = cols[2] || ""
        })
        pluginsAddon.savedKeys = keys
      }
    }
  }
  function keyText(keys) { return KeyNames.shortcut(keys) }

  Process {
    id: toggleProc
    onExited: pluginsAddon.refresh()
  }
  function setEnabled(entry, enabled) {
    if (!entry || toggleProc.running || (!enabled && !entry.canDisable)) return
    toggleProc.command = [enabled ? "omarchy-plugin-enable" : "omarchy-plugin-disable", entry.id]
    toggleProc.running = true
  }

  // What a click on a plugin does (tile, XS pill): opens an enabled one that
  // opens, else flips whether it's enabled.
  function activate(entry) {
    if (entry.openable && entry.enabled) open(entry)
    else setEnabled(entry, !entry.enabled)
  }

  // Close first so the plugin's window, not the island, gets the keyboard.
  // The shell's own API is in-process; the CLI is only the fallback for a host
  // that was handed no shell object.
  Process { id: runner }
  function open(entry) {
    if (!entry) return
    var shell = host.shell
    if (shell && typeof shell.toggle === "function") {
      host.withAppFocus(function() { shell.toggle(entry.id, "{}") })
      return
    }
    host.view = "rest"
    runner.command = ["bash", "-c", 'sleep 0.15; exec omarchy-shell shell toggle "$1" "{}"', "--", entry.id]
    runner.startDetached()
  }

  // Same desktop-entry launcher the island's app launcher uses, so the
  // terminal the command needs is opened by xdg-terminal-exec under the
  // floating TUI window rule like Omarchy does it.
  function launch(entry) {
    host.withAppFocus(function() {
      runner.command = ["bash", "-c", 'exec uwsm-app -- gtk-launch "$1"', "--", entry.launcher]
      runner.startDetached()
    })
  }

  Process { id: hint }
  // Nothing to open here: say which kinds the plugin is, and how to still
  // switch it, instead of changing anything.
  function explain(entry) {
    hint.command = ["notify-send", "-a", "Island Plugins", String(entry.name),
      "There is no panel here this plugin could open (" + (entry.kinds || []).join(" / ") + ") · Shift+Enter still enables or disables it"]
    hint.startDetached()
  }

  // ── The marketplace tab ─────────────────────────────────────────────────
  // Okomart (b.okomart) keeps a local cache of Omarchy's plugin registry;
  // the second tab of the list shows it and Enter installs from it. A plugin
  // is arbitrary code that runs at the next shell start, so installing asks
  // once more (a second Enter on the same row). Every call goes through
  // env(1), because the helper takes its GitHub mirrors only through its
  // environment and this shell may have none — see marketEnv.
  readonly property string marketSrc: pluginsAddon.host.setup.pluginDir + "/../b.okomart"
  readonly property string marketBin: marketSrc + "/bin/okomart"
  // The 14MB registry file is fetched with a hardcoded 30s curl timeout, so a
  // throttled public mirror can miss it. A loopback mirror service
  // (okomart-registry-mirror.service + okomart-registry-update.timer) keeps a
  // full copy hot and answers instantly; the public mirrors stay behind it as
  // fallbacks and the list rotates one step per failed try.
  readonly property var marketRegistryUrls: [
    "https://127.0.0.1:17701/registry.json",
    "https://cdn.jsdelivr.net/gh/HANCORE-linux/omarchy-plugin-marketplace@main/registry.json",
    "https://raw.githubusercontent.com/HANCORE-linux/omarchy-plugin-marketplace/refs/heads/main/registry.json",
    "https://gh-proxy.com/https://raw.githubusercontent.com/HANCORE-linux/omarchy-plugin-marketplace/refs/heads/main/registry.json"
  ]
  property int marketTry: 0
  function marketEnv() {
    return [
      "OKOMART_GITHUB_RAW_BASE=https://gh-proxy.com/https://raw.githubusercontent.com",
      "CURL_CA_BUNDLE=" + host.home + "/.local/share/okomart-mirror/ca-combined.pem",
      // A cold crawl of ~6400 manifests cannot finish inside Okomart's 90s
      // default deadline; give the refresh an hour and more workers.
      "OKOMART_REFRESH_DEADLINE_SECONDS=3600",
      "OKOMART_GITHUB_MANIFEST_WORKERS=24",
      "OKOMART_MARKETPLACE_REGISTRY_URL=" + marketRegistryUrls[marketTry % marketRegistryUrls.length]
    ]
  }
  property var catalog: []        // the active generation, as Okomart merged it
  property string snapshotId: ""  // what `action` confirms against
  property real checkedAt: 0      // when that generation was made
  property bool marketLoading: false
  property int marketTab: 0       // 0 = installed, 1 = marketplace
  property var pending: null      // a first Enter on an install/update row
  property string launchedId: ""  // the action.json record we await

  readonly property var catalogRows: catalog.filter(function(p) { return p.catalog === true }).map(function(p) {
    return {
      key: "m:" + String(p.id), market: true,
      id: String(p.id), name: String(p.name || p.id),
      desc: String(p.description || ""),
      author: String(p.author || ""),
      version: String(p.version || ""),
      kinds: p.kinds || [],
      installed: !!p.installed, enabled: !!p.enabled, safeUpdate: !!p.safeUpdate
    }
  })
  readonly property int marketAvailable: catalog.filter(function(p) { return p.catalog === true && !p.installed }).length
  readonly property string checkedText: {
    if (!checkedAt) return "目录还没同步过"
    var d = new Date(checkedAt * 1000), n = new Date()
    var hm = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2)
    return d.toDateString() === n.toDateString() ? "今天 " + hm
      : (d.getMonth() + 1) + " 月 " + d.getDate() + " 日 " + hm
  }
  readonly property var marketHeader: [{
    key: "__refresh__", market: true, pseudo: true, disabled: pluginsAddon.marketLoading,
    id: pluginsAddon.checkedText, name: pluginsAddon.marketLoading ? "目录更新中…" : "更新目录", desc: ""
  }]

  function okomartCmd(args) {
    return ["/usr/bin/env"].concat(marketEnv()).concat([marketBin]).concat(args)
  }
  Process {
    id: okProc
    property string mode: ""      // cached | refresh | install | update
    property string actionName: ""
    property string streamText: ""
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: okProc.streamText = String(text || "") }
    onExited: function(code) {
      var out = okProc.streamText, d = null
      try { d = JSON.parse(out.slice(Math.max(0, out.indexOf("{")))) } catch (e) {}
      if (okProc.mode === "cached") {
        marketLoading = false
        if (code === 0 && d && d.ok !== false && d.plugins) {
          marketTry = 0
          catalog = d.plugins
          snapshotId = String(d.snapshotId || "")
          checkedAt = Number(d.checkedAt || 0)
        }
      } else if (okProc.mode === "refresh") {
        // The helper fails the whole refresh when its one registry URL misses
        // its 30s timeout; another mirror often succeeds, so rotate one step
        // per failure before giving up. A failed refresh keeps the previous
        // generation on disk, so the local read is worth running either way.
        if (code !== 0 || (d && d.ok === false)) {
          if (marketTry < marketRegistryUrls.length - 1) {
            marketTry++
            marketLoading = true
            okProc.mode = "refresh"
            okProc.streamText = ""
            okProc.command = okomartCmd(["refresh", marketSrc, "--force"])
            okProc.running = true
            return
          }
          marketTry = 0
          marketHint("目录更新失败：镜像都没能在时限内拉回目录，稍后可再试")
        }
        readCached()
      } else if (okProc.mode !== "") {
        // The action runs detached, in Okomart's worker; its terminal record
        // lands in action.json (watched below). This only reports that it began.
        if (code === 0 && d && d.ok !== false) pluginsAddon.launchedId = String(d.actionId || "")
        else readCached()   // preflight may have rejected a stale snapshot; fetch a fresh one
        marketHint(code === 0 && d && d.ok !== false
          ? String(okProc.actionName) + " 已排队，完成后会再提示"
          : String(okProc.actionName) + " 没能开始：" + String((d && (d.error || d.reason)) || "exit " + code))
      }
      okProc.mode = ""
    }
  }
  function readCached() {
    if (okProc.running) return
    okProc.mode = "cached"
    okProc.streamText = ""
    okProc.command = okomartCmd(["cached", marketSrc])
    okProc.running = true
  }
  function refreshMarket() {
    if (okProc.running || marketLoading) return
    marketLoading = true
    marketTry = 0
    okProc.mode = "refresh"
    okProc.streamText = ""
    okProc.command = okomartCmd(["refresh", marketSrc, "--force"])
    okProc.running = true
  }
  function marketAction(entry) {
    if (okProc.running) return
    if (!snapshotId) { readCached(); return }
    var kind = entry.safeUpdate ? "update" : "install"
    if (pending && pending.id === entry.id && pending.kind === kind) {
      pending = null
      okProc.mode = kind
      okProc.actionName = entry.name
      okProc.streamText = ""
      okProc.command = okomartCmd(["action", marketSrc, kind, entry.id, snapshotId])
      okProc.running = true
      return
    }
    pending = { id: entry.id, kind: kind }
    pendingTimer.restart()
  }
  Timer { id: pendingTimer; interval: 6000; onTriggered: pluginsAddon.pending = null }

  // Okomart's detached worker reports here: `running` while it works, then a
  // terminal record (finishedAt + message) carrying the id we launched.
  FileView {
    id: actionState
    path: (Quickshell.env("XDG_STATE_HOME") || pluginsAddon.host.home + "/.local/state") + "/okomart/action.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var d = null
      try { d = JSON.parse(String(text())) } catch (e) {}
      if (!d || pluginsAddon.launchedId === "" || String(d.actionId || "") !== pluginsAddon.launchedId || !!d.running) return
      pluginsAddon.launchedId = ""
      marketHint(String(d.message || "操作结束"))
      readCached()
    }
  }
  Process { id: marketToast }
  function marketHint(body) {
    marketToast.command = ["notify-send", "-a", "Island Plugins", "Island 集市", String(body)]
    marketToast.startDetached()
  }
}
