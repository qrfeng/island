import QtQuick
import Quickshell.Io
import ".."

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
  Component {
    id: pluginList
    PluginList { addon: pluginsAddon; host: pluginsAddon.host; active: pluginsAddon.host.view === "plugins" }
  }
  Component {
    id: pluginTile
    PluginTile { addon: pluginsAddon; center: parent.center; pluginId: String(parent.controlKey).slice(addon.addon.id.length + 1) }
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
  // Tile readings, so the count tile says something before the list is ever
  // opened. -1 until the first read lands.
  readonly property int total: loading || listed.length === 0 ? (listed.length ? all.length : -1) : all.length
  readonly property int enabled: all.filter(function(p) { return p.enabled }).length
  function entryFor(id) {
    for (var i = 0; i < all.length; i++) if (all[i].id === id) return all[i]
    return null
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
  readonly property var keyNames: ({ SUPER: "Super", SHIFT: "Shift", CTRL: "Ctrl", ALT: "Alt", ESCAPE: "Esc", RETURN: "Enter" })
  function keyText(keys) {
    if (!keys) return "None"
    return keys.split(" + ").map(function(part) {
      return keyNames[part] || (part.length <= 3 ? part : part.charAt(0) + part.slice(1).toLowerCase())
    }).join(" + ")
  }

  Process {
    id: toggleProc
    onExited: pluginsAddon.refresh()
  }
  function setEnabled(entry, enabled) {
    if (!entry || toggleProc.running || (!enabled && !entry.canDisable)) return
    toggleProc.command = [enabled ? "omarchy-plugin-enable" : "omarchy-plugin-disable", entry.id]
    toggleProc.running = true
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
}
