import QtQuick
import Quickshell.Io

// The island's own settings, saved to ~/.config/omarchy/island.json and
// changed live from Settings. `values` is the adapter: read and assign its
// properties directly. A missing file is written with the defaults (see
// SettingsData.qml).
Item {
  id: islandSettings
  required property string home
  readonly property QtObject values: settingsData
  readonly property string path: home + "/.config/omarchy/island.json"
  // A copy of an island.json that couldn't be read, made before the next
  // change writes over it.
  readonly property string backupPath: path + ".broken"
  // Why island.json couldn't be read, or "" while it reads fine. Settings
  // shows it; the island runs on the defaults meanwhile.
  property string loadError: ""
  // The gap above the resting island, within the limits Settings offers,
  // since island.json can be hand-edited. Flush with the edge is the notch's.
  readonly property int topGapMin: 1
  readonly property int topGapMax: 32
  readonly property int topGap: Math.max(topGapMin, Math.min(topGapMax, settingsData.topGap))
  // Liquid Glass limits so hand-edited island.json stays above Hyprland's
  // ignore_alpha blur cutoff (0.12) and remains optically readable.
  readonly property string glassStyle: settingsData.glassStyle === "static" ? "static" : "dynamic"
  readonly property real glassOpacity: Math.max(0.16, Math.min(0.80,
    typeof settingsData.glassOpacity === "number" && isFinite(settingsData.glassOpacity) ? settingsData.glassOpacity : 0.38))
  readonly property real glassIntensity: Math.max(0.20, Math.min(1.0,
    typeof settingsData.glassIntensity === "number" && isFinite(settingsData.glassIntensity) ? settingsData.glassIntensity : 0.85))

  function check(raw) {
    var parsed
    try {
      parsed = JSON.parse(raw)
      if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("it isn't a JSON object")
    } catch (e) {
      if (loadError === "") {
        backup.command = ["cp", "-f", path, backupPath]
        backup.running = true
        console.warn("island: couldn't read " + path + " (" + e.message + "); using the defaults, a copy is at " + backupPath)
      }
      loadError = String(e.message || e)
      return
    }
    loadError = ""
    migrate(parsed)
  }
  // Settings saved by older versions.
  function migrate(saved) {
    // The hover style was two switches before it was one choice.
    if (!saved.hoverStyle && (saved.hoverCapsules || saved.hoverExpand))
      settingsData.hoverStyle = saved.hoverCapsules ? "capsules" : "expand"
  }
  Process { id: backup }

  FileView {
    id: file
    path: islandSettings.path
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: islandSettings.check(text())
    onAdapterUpdated: writeAdapter()
    onLoadFailed: function(error) {
      if (error !== FileViewError.FileNotFound) {
        islandSettings.loadError = "it couldn't be opened"
        return
      }
      writeAdapter()
      Qt.callLater(reload)
    }
<<<<<<< HEAD
    JsonAdapter {
      id: settingsData
      property real motionScale: 1.5
      property bool clock24h: true
      property bool clockAmPm: false
      property string clockFormat: "time"
      property string hoverStyle: "none"
      property bool hoverExpand: hoverStyle === "expand"
      property bool hoverCapsules: hoverStyle === "capsules"
      property string glanceLeft1: "workspace"
      property string glanceLeft2: "battery"
      property string glanceRight1: "weather"
      property string glanceRight2: "volume"
      property bool glanceMediaSatellite: true
      property bool glanceMediaSatelliteBorder: true
      property bool capsuleWorkspaces: false
      property bool capsuleTray: true
      property bool capsuleSystem: true
      property bool capsuleEvent: false
      property bool capsuleWeather: false
      property bool capsuleNotifications: true
      property bool capsuleMedia: false
      property bool mediaPill: true
      property bool volumeHud: true
      property bool brightnessHud: true
      property int bannerSeconds: 5
      property bool notch: false
      // Glass shell. 1 = the upstream solid black; lower lets the desktop behind
      // the island show through, blurred by the "island-glass" layer rule
      // (~/.config/hypr/looknfeel.lua). Settings → General → Appearance.
      property real glassOpacity: 1
      // GitHub update check and its one-click update. Off pins the plugin to
      // what is in the folder; update by hand with `omarchy plugin update`.
      property bool autoUpdate: true
      property bool downloads: true
      property bool clipboard: true
      property bool screenRecordingActivity: true
      property bool systemUpdates: true
      property bool batteryActivity: true
      property bool bluetoothActivity: true
      property bool networkActivity: true
      property bool playbackOsd: false
      property bool workspaceHud: false
      property bool colorfulSettingsIcons: true
      property bool colorfulLiveActivities: true
      property string textFontMode: "island"
      property string customFont: ""
      property real textScale: 1
      property string controlCenterOrder: "wifi,bluetooth,focus,night,sound,microphone,display"
      property string controlCenterHidden: "game,power,keyboard"
      // Plugin tiles (addons/plugins) shown in it, as "plugins.<plugin id>"; none until added.
      property string controlCenterPlugins: ""
      property bool microphoneMuteControl: false
      property bool stayAwakeControl: false
      property bool screensaverControl: false
      property bool screenshotControl: false
      property bool screenRecordControl: false
      property bool dictateControl: false
      property bool reminderControl: false
      property bool autoHideFullscreen: false
      property bool autoHideTiling: false
      property bool menuApps: false
      // Before Ask AI was an addon; carried over and cleared (see Addons.qml).
      property string askAi: ""
      // Addon id → enabled, and addon id → its options (see addons/Addons.qml).
      property var addons: ({})
      property var addonOptions: ({})
    }
=======
    SettingsData { id: settingsData }
>>>>>>> origin/main
  }
}
