pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../controls"

// Settings → Live Activities: checkable static previews of the real pill.
ColumnLayout {
  id: page
  required property var view
  visible: view.currentPage === "Live Activities"
  Layout.fillWidth: true
  spacing: 20

  readonly property var activities: [
    { kind: "media", key: "mediaPill", title: "正在播放", description: "显示曲目详情与专辑封面" },
    { kind: "playback", key: "playbackOsd", title: "播放与暂停", description: "暂停、恢复或切歌时显示曲目" },
    { kind: "workspace", key: "workspaceHud", title: "工作区指示", description: "显示当前所在的工作区" },
    { kind: "downloads", key: "downloads", title: "下载", description: "显示进行中的下载进度" },
    { kind: "recording", key: "screenRecordingActivity", title: "录屏", description: "显示已录时长；点击停止" },
    { kind: "updates", key: "systemUpdates", title: "系统更新", description: "显示可用的系统更新" },
    { kind: "bluetooth", key: "bluetoothActivity", title: "蓝牙设备", description: "显示蓝牙连接状态" },
    { kind: "network", key: "networkActivity", title: "网络", description: "显示 Wi-Fi 连接状态" },
    { kind: "battery", key: "batteryActivity", title: "电池", description: "充电与低电量提醒" },
    { kind: "volume", key: "volumeHud", title: "音量", description: "显示当前音量" },
    { kind: "brightness", key: "brightnessHud", title: "亮度", description: "显示当前亮度" },
    { kind: "clipboard", key: "clipboard", title: "剪贴板", description: "预览最近复制的内容" }
  ]

  readonly property int enabledCount: activities.filter(function(activity) { return !!view.settings[activity.key] }).length

  // As a group's title (see SettingsGroup), with how many are on.
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 14
    Layout.rightMargin: 14
    Layout.bottomMargin: -12
    Text {
      Layout.fillWidth: true
      text: "活动"
      color: page.view.textMuted
      font.family: page.view.host.theme.textFontFamily
      font.letterSpacing: page.view.host.theme.tracking(page.view.host.theme.textFontFamily, page.view.detailFontSize)
      font.pixelSize: page.view.detailFontSize
      font.weight: Font.Medium
    }
    Text {
      text: page.enabledCount + " of " + page.activities.length + " on"
      color: page.view.textMuted
      font.family: page.view.host.theme.textFontFamily
      font.features: { "tnum": 1 }
      font.letterSpacing: page.view.host.theme.tracking(page.view.host.theme.textFontFamily, page.view.detailFontSize)
      font.pixelSize: page.view.detailFontSize
    }
  }

  GridLayout {
    Layout.fillWidth: true
    columns: page.width < 420 ? 1 : 2
    columnSpacing: 12
    rowSpacing: 12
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
        checked: page.view.settings[modelData.key]
        onToggled: function(on) { page.view.settings[modelData.key] = on }
      }
    }
  }
}
