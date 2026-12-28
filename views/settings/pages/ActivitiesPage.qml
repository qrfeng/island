pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../controls"

// Settings → Live Activities: checkable static previews of the real pill.
ColumnLayout {
  id: page
  required property var view
  readonly property string settingsPageName: "Live Activities"
  visible: view.currentPage === settingsPageName
  Layout.fillWidth: true
  spacing: page.view.groupSpacing

  readonly property var activities: [
    { kind: "media", key: "mediaPill", title: "正在播放", description: "显示曲目详情与专辑封面", keywords: "music media cover sound wave" },
    { kind: "playback", key: "playbackOsd", title: "播放与暂停", description: "暂停、恢复或切歌时显示曲目", keywords: "music media playback" },
    { kind: "workspace", key: "workspaceHud", title: "工作区指示", description: "显示当前所在的工作区", keywords: "workspaces hud" },
    { kind: "downloads", key: "downloads", title: "下载", description: "显示进行中的下载进度", keywords: "" },
    { kind: "recording", key: "screenRecordingActivity", title: "录屏", description: "显示已录时长；点击停止", keywords: "record" },
    { kind: "updates", key: "systemUpdates", title: "系统更新", description: "显示可用的系统更新", keywords: "packages" },
    { kind: "bluetooth", key: "bluetoothActivity", title: "蓝牙设备", description: "显示蓝牙连接状态", keywords: "headphones" },
    { kind: "network", key: "networkActivity", title: "网络", description: "显示 Wi-Fi 与以太网的变化", keywords: "wifi" },
    { kind: "battery", key: "batteryActivity", title: "电池", description: "充电与低电量提醒", keywords: "power" },
    { kind: "volume", key: "volumeHud", title: "音量", description: "显示当前音量", keywords: "sound hud osd" },
    { kind: "brightness", key: "brightnessHud", title: "亮度", description: "显示当前亮度", keywords: "screen hud osd" },
    { kind: "clipboard", key: "clipboard", title: "剪贴板", description: "预览最近复制的内容", keywords: "copy paste" }
  ]

  // The workspace indicator's card: how many of workspaces 1–10 it shows
  // at once; it slides to reach the rest.
  Component {
    id: workspaceCountOption
    SettingsPopUp {
      view: page.view
      minWidth: 64
      options: [5, 6, 7, 8, 9, 10].map(function(n) { return { label: n + " 个工作区", short: String(n), value: n } })
      value: page.view.settings.workspaceHudCount
      onPicked: function(v) { page.view.settings.workspaceHudCount = v }
    }
  }

  readonly property int enabledCount: activities.filter(function(activity) { return !!view.settings[activity.key] }).length

  // As a group's title (see SettingsGroup), with how many are on.
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 4
    Layout.rightMargin: 4
    // 2 to the cards, as a title to its group.
    Layout.bottomMargin: page.view.titleSpacing - page.spacing
    readonly property int size: page.view.calloutFontSize
    Text {
      Layout.fillWidth: true
      text: "活动"
      color: page.view.textMuted
      font.family: page.view.host.theme.textFontFamily
      font.letterSpacing: page.view.host.theme.tracking(page.view.host.theme.textFontFamily, parent.size)
      font.pixelSize: parent.size
      font.weight: Font.DemiBold
    }
    Text {
      text: page.enabledCount + " of " + page.activities.length + " on"
      color: page.view.textTertiary
      font.family: page.view.host.theme.textFontFamily
      font.features: { "tnum": 1 }
      font.letterSpacing: page.view.host.theme.tracking(page.view.host.theme.textFontFamily, parent.size)
      font.pixelSize: parent.size
    }
  }

  GridLayout {
    Layout.fillWidth: true
    columns: page.width < 420 ? 1 : 2
    columnSpacing: 8
    rowSpacing: 8
    Repeater {
      model: page.activities
      delegate: ActivityCard {
        required property var modelData
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        view: page.view
        kind: modelData.kind
        title: modelData.title
        description: modelData.description
        keywords: modelData.keywords
        checked: page.view.settings[modelData.key]
        onToggled: function(on) { page.view.settings[modelData.key] = on }
        option: modelData.kind === "workspace" ? workspaceCountOption : null
        // At least: the indicator widens to reach the highest workspace with
        // windows (see WorkspacePill).
        optionLabel: modelData.kind === "workspace" ? "至少显示" : ""
      }
    }
  }
}
