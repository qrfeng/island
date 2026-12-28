pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../views/settings/controls"

// Settings pane for Calendar: sync interval & manual refresh; the calendars,
// one row each (its name from the feed, upcoming events or why it failed, a
// switch, and Remove); adding one, with shortcuts to where Google Calendar
// and Outlook give out the link; and what the island shows.
ColumnLayout {
  id: page
  required property var view
  required property var calendar
  property bool shown: false
  spacing: page.view.groupSpacing

  readonly property string icsError: {
    var errs = calendar.fetchErrors || ({})
    var msgs = []
    Object.keys(errs).forEach(function(k) {
      if (k.indexOf("ics:") === 0 && errs[k] && calendar.urls.indexOf(k.slice(4)) >= 0) msgs.push(errs[k])
    })
    return msgs.join(" · ")
  }
  // Green once a sync worked, orange while syncing, red when it failed.
  readonly property color syncDot: calendar.syncing ? view.host.theme.system.orange
    : calendar.status === "offline" || icsError !== "" ? view.host.theme.system.red
    : calendar.status === "ready" ? view.host.theme.system.green
    : "transparent"

  function syncDetailText() {
    if (calendar.syncing) return "正在同步日历…"
    if (calendar.status === "missing") return "未配置日历"
    if (calendar.status === "offline") return "离线 — 无法连接日历"
    var count = calendar.events ? calendar.events.length : 0
    var countText = count + " 个日程"
    if (!calendar.fetchedAt) return "就绪 · " + countText
    var nowMs = calendar.host.clockDate.getTime()
    var mins = Math.floor((nowMs - calendar.fetchedAt) / 60000)
    var when = mins < 1 ? "刚刚更新"
      : mins < 60 ? mins + " 分钟前更新"
      : calendar.timeText(calendar.fetchedAt) + " 更新"
    return when + " · " + countText
  }

  // A calendar's host ("calendar.google.com"), and its name: the feed's own,
  // else its provider's, else that host.
  function hostOf(url) { var m = String(url).match(/^[a-z]+:\/\/([^\/?#]+)/i); return m ? m[1] : url }
  function nameOf(url) {
    var info = (calendar.calendarInfo || {})["ics:" + url] || {}
    // Outlook names every published feed just "Calendar".
    if (info.name && info.name !== "Calendar") return info.name
    var host = hostOf(url)
    if (/google\.com$/i.test(host)) return "Google Calendar"
    if (/outlook\.|office365\.|live\.com$/i.test(host)) return "Outlook"
    return host
  }
  // Its events not over yet.
  function upcomingCount(url) {
    var key = "ics:" + url
    var now = calendar.host.clockDate.getTime()
    return (calendar.rawEvents || []).filter(function(e) { return e.calendar === key && e.end > now }).length
  }
  // Why it failed, without urllib's wording ("HTTP 404", "Couldn't connect").
  function errorOf(url) {
    var err = String((calendar.fetchErrors || {})["ics:" + url] || "")
    return err.replace(/^Network error:\s*/i, "Couldn't connect: ")
  }

  // ---------- Adding a calendar ----------
  property bool adding: false
  property string newUrl: ""
  property string addError: ""
  function addLink(text) {
    var url = calendar.normalizeUrl(text)
    if (url === "") return
    if (!/^https?:\/\/\S+$/i.test(url)) { addError = "That isn't a calendar link"; return }
    if (calendar.allUrls.indexOf(url) >= 0) { addError = "That calendar is already added"; return }
    calendar.addUrl(url)
    newUrl = ""
    addError = ""
    linkField.clear()
    adding = false
  }

  // ---------- Sync ----------
  SettingsGroup {
    view: page.view
    title: "同步"
    SettingsRow {
      view: page.view
      label: "刷新间隔"
      detail: "日历多久同步一次"
      SettingsSegmented {
        view: page.view
        minWidth: 0
        options: [
          { label: "5m", value: 5 },
          { label: "15m", value: 15 },
          { label: "30m", value: 30 },
          { label: "1h", value: 60 }
        ]
        value: page.calendar.refreshMinutes
        onPicked: function(v) { page.calendar.addon.setOption("refreshMinutes", v) }
      }
    }
    SettingsRow {
      view: page.view
      label: "状态"
      detail: page.syncDetailText()
      detailDot: page.syncDot
      last: true
      SettingsButton {
        view: page.view
        label: page.calendar.syncing ? "同步中…" : "立即刷新"
        opacity: page.calendar.syncing ? 0.5 : 1
        onClicked: {
          page.view.forceActiveFocus()
          if (!page.calendar.syncing) page.calendar.refreshNow()
        }
      }
    }
  }

  // ---------- Calendars ----------
  SettingsGroup {
    view: page.view
    title: "日历"
    count: page.calendar.allUrls.length > 0 ? String(page.calendar.allUrls.length) : ""
    Repeater {
      model: page.calendar.allUrls
      delegate: SettingsRow {
        id: calRow
        required property string modelData
        readonly property bool isOn: page.calendar.urls.indexOf(modelData) >= 0
        readonly property string error: isOn ? page.errorOf(modelData) : ""
        readonly property int upcoming: page.upcomingCount(modelData)
        property bool confirming: false
        view: page.view
        icon: "󰃭"
        iconTint: isOn ? page.view.host.theme.system.red : page.view.host.theme.system.gray
        label: page.nameOf(modelData)
        keywords: page.hostOf(modelData)
        detail: confirming ? "链接将被遗忘；要恢复需重新粘贴链接。"
          : !isOn ? "关闭 · " + page.hostOf(modelData)
          : error !== "" ? error
          : page.calendar.syncing && upcoming === 0 ? "同步中…"
          : upcoming + " 个即将到来的日程 · " + page.hostOf(modelData)
        detailDot: confirming || !isOn ? "transparent"
          : error !== "" ? page.view.host.theme.system.red
          : page.view.host.theme.system.green
        Row {
          spacing: 8
          SettingsButton {
            visible: calRow.confirming
            view: page.view
            label: "取消"
            onClicked: calRow.confirming = false
          }
          SettingsButton {
            view: page.view
            primary: calRow.confirming
            label: calRow.confirming ? "移除" : "移除…"
            onClicked: calRow.confirming ? page.calendar.removeUrl(calRow.modelData) : calRow.confirming = true
          }
          SettingsSwitch {
            visible: !calRow.confirming
            anchors.verticalCenter: parent.verticalCenter
            view: page.view
            checked: calRow.isOn
            onToggled: function(c) { page.calendar.setUrlOn(calRow.modelData, c) }
          }
        }
      }
    }
    SettingsRow {
      view: page.view
      label: page.calendar.allUrls.length === 0 ? "还没有日历" : "添加日历"
      detail: "来自 Google 日历、Outlook 或任意 ICS 链接"
      last: true
      SettingsButton {
        view: page.view
        label: page.adding ? "取消" : "添加日历…"
        onClicked: {
          page.addError = ""
          page.adding = !page.adding
        }
      }
    }
  }

  SettingsGroup {
    visible: page.adding
    searchable: page.adding
    view: page.view
    title: "新建日历"
    SettingsRow {
      view: page.view
      icon: "󰊭"
      iconTint: page.view.host.theme.system.blue
      label: "Google 日历"
      detail: "日历 → 集成日历 → iCal 格式的私密地址"
      SettingsButton {
        view: page.view
        label: "打开设置"
        onClicked: page.calendar.openMeeting("https://calendar.google.com/calendar/u/0/r/settings/calendar/")
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰴢"
      iconTint: page.view.host.theme.system.indigo
      label: "Outlook"
      detail: "日历 → 发布 → ICS 链接"
      SettingsButton {
        view: page.view
        label: "打开设置"
        onClicked: page.calendar.openMeeting("https://outlook.live.com/calendar/0/options/calendar/SharedCalendars")
      }
    }
    SettingsRow {
      view: page.view
      label: "日历链接"
      detail: page.addError !== "" ? page.addError : "粘贴你复制的链接"
      detailDot: page.addError !== "" ? page.view.host.theme.system.red : "transparent"
      last: true
      Row {
        spacing: 8
        SettingsTextField {
          id: linkField
          view: page.view
          implicitWidth: 230
          placeholder: "https://…/basic.ics"
          onEdited: function(v) { page.newUrl = v; page.addError = "" }
          onCommitted: function(v) { if (page.adding) page.addLink(v) }
        }
        SettingsButton {
          view: page.view
          primary: page.newUrl !== ""
          label: "添加"
          onClicked: {
            page.view.forceActiveFocus()
            if (page.adding) page.addLink(page.newUrl)
          }
        }
      }
    }
  }

  // ---------- Show ----------
  SettingsGroup {
    view: page.view
    title: "显示"
    SettingsRow {
      view: page.view
      label: "全天日程"
      detail: "生日、节日和其他全天日程"
      SettingsSwitch {
        view: page.view
        checked: page.calendar.showAllDay
        onToggled: function(c) { page.calendar.addon.setOption("showAllDay", c) }
      }
    }
    SettingsRow {
      view: page.view
      label: "已拒绝的日程"
      detail: "你在 Google 日历里拒绝过的日程"
      SettingsSwitch {
        view: page.view
        checked: page.calendar.showDeclined
        onToggled: function(c) { page.calendar.addon.setOption("showDeclined", c) }
      }
    }
    SettingsRow {
      view: page.view
      label: "日程提醒"
      detail: "日程开始前多久显示胶囊"
      last: true
      SettingsSegmented {
        view: page.view
        minWidth: 0
        options: [
          { label: "关闭", value: 0 },
          { label: "5m", value: 5 },
          { label: "10m", value: 10 },
          { label: "15m", value: 15 }
        ]
        value: page.calendar.reminderMinutes
        onPicked: function(v) { page.calendar.addon.setOption("reminderMinutes", v) }
      }
    }
  }
}
