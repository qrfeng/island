import QtQuick
import QtQuick.Layouts
import "../controls"

// Settings → Notifications: how long banners stay, the sound they make,
// whether an app's notifications stack, whether they show the app's
// buttons, and whether their text is cut short.
ColumnLayout {
  id: page
  required property var view
  readonly property string settingsPageName: "Notifications"
  readonly property var system: view.host.theme.system
  readonly property var settings: view.settings
  visible: view.currentPage === settingsPageName
  Layout.fillWidth: true
  spacing: page.view.groupSpacing

  SettingsGroup {
    view: page.view
    title: "横幅"
    SettingsRow {
      view: page.view
      icon: "󰔛"
      iconTint: page.system.orange
      label: "横幅时长"
      detail: "通知在胶囊上停留多久"
      keywords: "time seconds dismissed"
      SettingsPopUp {
        view: page.view
        options: [
          { label: "3秒", value: 3 }, { label: "5秒", value: 5 }, { label: "8秒", value: 8 },
          { label: "15秒", value: 15 }, { label: "30秒", value: 30 }, { label: "直到关闭", value: 0 }
        ]
        value: page.settings.bannerSeconds
        onPicked: function(v) { page.settings.bannerSeconds = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰕾"
      iconTint: page.system.red
      label: "声音"
      detail: "显示横幅时播放"
      keywords: "chime alert audio"
      SettingsPopUp {
        view: page.view
        options: [
          { label: "无", value: "none" },
          { label: "消息", value: "message" },
          { label: "新消息", value: "message-new-instant" },
          { label: "铃声", value: "bell" },
          { label: "完成", value: "complete" },
          { label: "注意", value: "window-attention" }
        ]
        value: page.settings.notificationSound || "none"
        onPicked: function(v) {
          page.settings.notificationSound = v
          page.view.host.playNotificationSound(v)
        }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰈤"
      iconTint: page.system.blue
      label: "堆叠通知"
      detail: "把每个应用的通知合并为一条并显示数量"
      keywords: "group"
      SettingsSwitch {
        view: page.view
        checked: page.settings.stackNotifications
        onToggled: function(on) { page.settings.stackNotifications = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰆿"
      iconTint: page.system.green
      label: "通知按钮"
      detail: "显示应用提供的操作，如回复或打开"
      keywords: "actions"
      SettingsSwitch {
        view: page.view
        checked: page.settings.notificationButtons
        onToggled: function(on) { page.settings.notificationButtons = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰦨"
      iconTint: page.system.gray
      label: "通知全文"
      detail: "显示完整标题和内容，不再截断"
      keywords: "truncate long"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.settings.notificationFullText
        onToggled: function(on) { page.settings.notificationFullText = on }
      }
    }
  }
}
