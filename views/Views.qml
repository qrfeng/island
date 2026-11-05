import QtQuick
import "../components"
import "control-center"
import "bluetooth"
import "wifi"
import "power"
import "launcher"
import "themes"
import "wallpapers"
import "emoji"
import "keybinds"
import "clipboard"
import "menu"
import "player"
import "settings"
import "../addons/tray"

// Every view the island can open. Each is a Surface: its name (also its IPC
// route: `omarchy-shell guilhermerisu.island show <name>`), how wide the
// island gets, its padding, and the view itself. Adding a view means adding
// its folder under views/ and one Surface here. Enabled addons' views are
// added at the end (see addons/Addon.qml).
Item {
  id: views
  required property var host

  readonly property var surfaces: [controlsSurface, wifiSurface, bluetoothSurface, themesSurface, wallpapersSurface, appsSurface, powerSurface, emojiSurface, keybindsSurface, clipboardSurface, menuSurface, playerSurface, settingsSurface]
  function surfaceFor(name) {
    for (var i = 0; i < surfaces.length; i++) if (surfaces[i].viewName === name) return surfaces[i]
    for (var j = 0; j < addonSurfaces.count; j++) {
      var surface = addonSurfaces.itemAt(j)
      if (surface && surface.viewName === name) return surface
    }
    return null
  }

  // Building a view is cheap and the open animation hides it: measured on this
  // machine (min of 5, main-thread CPU) a first open that has to build its view
  // beats the same open a second later by only 10-20ms, while the open itself
  // costs 70-130ms of animation. So views are made at their first open and
  // kept, and this idle pass only gets ahead of the views that open within a
  // keystroke of the island appearing — one per tick, so no frame pays for two.
  // Building all twenty of them up front instead cost roughly 150MB of resident
  // memory (650MB idle against 500MB) and a second of CPU right after launch,
  // for a saving nobody could see.
  readonly property var hot: ["controls", "apps", "player", "clipboard", "menu"]
  property bool prewarmDone: false
  function prewarmStep() {
    if (host.view !== "rest") return true  // Island busy: wait, still pending.
    for (var i = 0; i < hot.length; i++) {
      var surface = surfaceFor(hot[i])
      if (surface && !surface.built) { surface.built = true; return true }
    }
    return false
  }
  Timer {
    id: prewarm
    interval: 150
    running: !views.prewarmDone
    repeat: true
    onTriggered: views.prewarmDone = !views.prewarmStep()
  }

  Surface {
    id: controlsSurface
    host: views.host
    viewName: "controls"
    fixedWidth: 540
    maxHeight: 780
    // Taller than the island allows (many controls added): scrolls, so the
    // notifications under them stay in reach.
    Loader {
      anchors.fill: parent
      active: controlsSurface.buildNow
      sourceComponent: Component {
      Flickable {
        id: controlsScroll
        // Wider than the view by the island's padding, so what pokes out of the
        // control center (a notification's × sits on its corner) isn't cut.
        readonly property real bleed: 12
        anchors.fill: parent
        anchors.leftMargin: -bleed
        anchors.rightMargin: -bleed
        implicitWidth: controlCenter.implicitWidth
        implicitHeight: controlCenter.implicitHeight
        contentWidth: width
        contentHeight: controlCenter.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        // Not while editing: dragging a control would flick the page instead.
        interactive: contentHeight > height && !controlCenter.editMode
        OverlayScrollbar { flickable: controlsScroll; parent: controlsScroll; theme: views.host.theme }
        ControlCenter { id: controlCenter; host: views.host; active: controlsSurface.active; x: controlsScroll.bleed; width: controlsScroll.width - 2 * controlsScroll.bleed
          // From the top each time it opens, and in edit mode, which doesn't scroll.
          onActiveChanged: if (active) controlsScroll.contentY = 0
          onEditModeChanged: controlsScroll.contentY = 0
        }
      }
      }
    }
  }

  Surface {
    id: wifiSurface
    host: views.host
    viewName: "wifi"
    fixedWidth: 480
    Loader {
      anchors.fill: parent
      active: wifiSurface.buildNow
      sourceComponent: Component {
      WifiView { host: views.host; active: wifiSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: bluetoothSurface
    host: views.host
    viewName: "bluetooth"
    fixedWidth: 480
    Loader {
      anchors.fill: parent
      active: bluetoothSurface.buildNow
      sourceComponent: Component {
      BluetoothView { host: views.host; active: bluetoothSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: themesSurface
    host: views.host
    viewName: "themes"
    fixedWidth: 820
    padding: 20
    Loader {
      anchors.fill: parent
      active: themesSurface.buildNow
      sourceComponent: Component {
      ThemeSwitcher { host: views.host; active: themesSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: wallpapersSurface
    host: views.host
    viewName: "wallpapers"
    fixedWidth: 820
    padding: 20
    Loader {
      anchors.fill: parent
      active: wallpapersSurface.buildNow
      sourceComponent: Component {
      WallpaperSwitcher { host: views.host; active: wallpapersSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: appsSurface
    host: views.host
    viewName: "apps"
    fixedWidth: 600
    Loader {
      id: appsLoader
      anchors.fill: parent
      active: appsSurface.buildNow
      sourceComponent: Component {
      AppLauncher { id: appLauncher; host: views.host; active: appsSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: emojiSurface
    host: views.host
    viewName: "emoji"
    fixedWidth: 600
    Loader {
      anchors.fill: parent
      active: emojiSurface.buildNow
      sourceComponent: Component {
      EmojiPicker { host: views.host; active: emojiSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: keybindsSurface
    host: views.host
    viewName: "keybinds"
    fixedWidth: 700
    Loader {
      anchors.fill: parent
      active: keybindsSurface.buildNow
      sourceComponent: Component {
      KeybindList { host: views.host; active: keybindsSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: clipboardSurface
    host: views.host
    viewName: "clipboard"
    fixedWidth: 780
    Loader {
      anchors.fill: parent
      active: clipboardSurface.buildNow
      sourceComponent: Component {
      ClipboardList { host: views.host; active: clipboardSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: menuSurface
    host: views.host
    viewName: "menu"
    fixedWidth: 520
    Loader {
      anchors.fill: parent
      active: menuSurface.buildNow
      // The menu's app-search rows read the launcher; with lazy surfaces the
      // apps view may not exist yet, so opening the menu builds it now (one
      // Loader, ~10ms, hidden by the open animation) and OmarchyMenu keeps
      // working without it (its `!!launcher` guards).
      onActiveChanged: if (active) appsSurface.built = true
      sourceComponent: Component {
      OmarchyMenu { host: views.host; launcher: appsLoader.item; active: menuSurface.active; anchors.fill: parent }
      }
    }
  }

  // A tray app's menu, opened from the hover capsules (see HoverCapsules)
  // whether or not the tray addon is on.
  Surface {
    id: trayMenuSurface
    host: views.host
    viewName: "trayMenu"
    fixedWidth: 440
    Loader {
      anchors.fill: parent
      active: trayMenuSurface.buildNow
      sourceComponent: Component {
      TrayList { host: views.host; active: trayMenuSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: playerSurface
    host: views.host
    viewName: "player"
    fixedWidth: 440
    padding: 24
    Loader {
      anchors.fill: parent
      active: playerSurface.buildNow
      sourceComponent: Component {
      PlayerView { host: views.host; active: playerSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: settingsSurface
    host: views.host
    viewName: "settings"
    fixedWidth: 780
    // SettingsView pads itself, so its sidebar can run to the island's edge.
    padding: 0
    Loader {
      anchors.fill: parent
      active: settingsSurface.buildNow
      sourceComponent: Component {
      SettingsView { host: views.host; active: settingsSurface.active; anchors.fill: parent }
      }
    }
  }

  Surface {
    id: powerSurface
    host: views.host
    viewName: "power"
    padding: 18
    Loader {
      anchors.fill: parent
      active: powerSurface.buildNow
      sourceComponent: Component {
      PowerMenu { host: views.host; active: powerSurface.active; anchors.fill: parent }
      }
    }
  }

  Repeater {
    id: addonSurfaces
    model: views.host.addons.views
    delegate: Surface {
      required property var modelData
      // Its item's own size, if it has one, over its entry's.
      readonly property var own: view && view.item
      host: views.host
      viewName: modelData.name
      fixedWidth: own && own.surfaceWidth !== undefined ? own.surfaceWidth : modelData.width || 0
      padding: own && own.surfacePadding !== undefined ? own.surfacePadding
        : modelData.padding === undefined ? 16 : modelData.padding
      cornerRadius: own && own.surfaceRadius !== undefined ? own.surfaceRadius : 0
      Loader { anchors.fill: parent; sourceComponent: modelData.component }
    }
  }
}
