import QtQuick
import QtQuick.Layouts
import "../controls"

// Settings → General: the clock, when the island hides or makes room, and
// the Omarchy menu. How it looks is Settings → Appearance.
ColumnLayout {
  id: page
  required property var view
  readonly property string settingsPageName: "General"
  readonly property var system: view.host.theme.system
  readonly property var settings: view.settings
  visible: view.currentPage === settingsPageName
  Layout.fillWidth: true
  spacing: page.view.groupSpacing

  SettingsGroup {
    view: page.view
<<<<<<< HEAD
    title: "胶囊"
=======
    title: "Clock"
>>>>>>> origin/main
    SettingsRow {
      view: page.view
      icon: "󰅐"
      iconTint: page.system.orange
<<<<<<< HEAD
      label: "时间格式"
      detail: "岛空闲时显示"
=======
      label: "Time format"
      detail: "For the clock on the idle island"
>>>>>>> origin/main
      SettingsSegmented {
        view: page.view
        options: [{ label: "24-hour", value: true }, { label: "12-hour", value: false }]
        value: page.settings.clock24h
        onPicked: function(v) { page.settings.clock24h = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰖙"
      iconTint: page.system.yellow
<<<<<<< HEAD
      label: "显示上午/下午"
      detail: "显示在时间后，如 4:22 PM"
      visible: !page.view.settings.clock24h
=======
      label: "Show AM/PM"
      detail: "Adds AM or PM after the time, as in 4:22 PM"
      visible: !page.settings.clock24h
      searchable: !page.settings.clock24h
>>>>>>> origin/main
      SettingsSwitch {
        view: page.view
        checked: page.settings.clockAmPm
        onToggled: function(on) { page.settings.clockAmPm = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰃰"
<<<<<<< HEAD
      iconTint: "#30b0c7"
      label: "时钟样式"
      detail: "只显示时间，或附带星期/日期"
=======
      iconTint: page.system.cyan
      label: "Clock style"
      detail: "Adds the day or date next to the time, or stacks them"
      keywords: "date day weekday year numeric stacked"
      last: true
>>>>>>> origin/main
      // The button names the style; the menu adds how each one looks now.
      SettingsPopUp {
        readonly property var names: ({
          time: "Time only",
          stackedDay: "Stacked: Time & Day",
          stackedDate: "Stacked: Time & Date",
          stackedFull: "Stacked: Time & Full Date",
          day: "Day and time",
          date: "Date and time",
          short: "Day, date and time",
          weekday: "Full weekday and time",
          full: "Full date & year",
          numeric: "Numeric date"
        })
        view: page.view
        options: page.view.host.clockFormats.map(function(format) {
          var name = names[format] || format
          var preview = page.view.host.isStackedClock(format)
            ? page.view.host.formatClockTime(page.view.host.clockDate) + " / " + page.view.host.formatClockSub(page.view.host.clockDate, format)
            : page.view.host.formatClock(page.view.host.clockDate, format)
          return { label: name + " · " + preview, short: name, value: format }
        })
<<<<<<< HEAD
        value: page.view.settings.clockFormat
        onPicked: function(v) { page.view.settings.clockFormat = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰌢"
      iconTint: page.system.indigo
      label: "刘海样式"
      detail: "贴住顶部边缘，形似 MacBook 刘海"
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.notch
        onToggled: function(on) { page.view.settings.notch = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰁌"
      iconTint: page.system.blue
      label: "悬停样式"
      detail: "鼠标悬停在空闲岛上时的行为"
      last: true
      SettingsPopUp {
        view: page.view
        options: [
          { label: "󰁌  Expand island (Glance)", short: "Expand", value: "expand" },
          { label: "󰂚  Flanking capsules", short: "Capsules", value: "capsules" },
          { label: "󰅖  Disabled", short: "Disabled", value: "none" }
        ]
        value: page.view.settings.hoverStyle || (page.view.settings.hoverCapsules ? "capsules" : page.view.settings.hoverExpand ? "expand" : "none")
        onPicked: function(v) {
          page.view.settings.hoverStyle = v
          page.view.settings.hoverExpand = (v === "expand")
          page.view.settings.hoverCapsules = (v === "capsules")
        }
      }
    }
  }

  SettingsGroup {
    id: glanceGroup
    view: page.view
    title: "悬速览"
    visible: (page.view.settings.hoverStyle || (page.view.settings.hoverCapsules ? "capsules" : page.view.settings.hoverExpand ? "expand" : "none")) === "expand"

    function iconFor(kind) {
      switch (kind) {
      case "workspace": return "󱂬"
      case "battery": return "󰁹"
      case "network": return "󰤨"
      case "weather": return "󰖐"
      case "media": return "󰝚"
      case "volume": return "󰕾"
      case "none": return "󰅖"
      default: return "󰜔"
      }
    }

    function tintFor(kind) {
      switch (kind) {
      case "workspace": return page.system.blue
      case "battery": return page.system.green
      case "network": return page.system.cyan
      case "weather": return page.system.yellow
      case "media": return page.system.purple
      case "volume": return page.system.orange
      case "none": return page.system.gray
      default: return page.system.blue
      }
    }

    readonly property var moduleChoices: [
      { label: "󱂬  Workspace", short: "Workspace", value: "workspace" },
      { label: "󰁹  Battery", short: "Battery", value: "battery" },
      { label: "󰤨  Network", short: "Network", value: "network" },
      { label: "󰖐  天气", short: "天气", value: "weather" },
      { label: "󰝚  Now Playing", short: "Now Playing", value: "media" },
      { label: "󰕾  Volume", short: "Volume", value: "volume" },
      { label: "󰅖  None", short: "None", value: "none" }
    ]

    SettingsRow {
      view: page.view
      icon: glanceGroup.iconFor(page.view.settings.glanceLeft1 || "workspace")
      iconTint: glanceGroup.tintFor(page.view.settings.glanceLeft1 || "workspace")
      label: "左侧位 1"
      detail: "左侧第一项"
      SettingsPopUp {
        view: page.view
        options: glanceGroup.moduleChoices
        value: page.view.settings.glanceLeft1 || "workspace"
        onPicked: function(v) { page.view.settings.glanceLeft1 = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: glanceGroup.iconFor(page.view.settings.glanceLeft2 || "battery")
      iconTint: glanceGroup.tintFor(page.view.settings.glanceLeft2 || "battery")
      label: "左侧位 2"
      detail: "左侧第二项"
      SettingsPopUp {
        view: page.view
        options: glanceGroup.moduleChoices
        value: page.view.settings.glanceLeft2 || "battery"
        onPicked: function(v) { page.view.settings.glanceLeft2 = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: glanceGroup.iconFor(page.view.settings.glanceRight1 || "weather")
      iconTint: glanceGroup.tintFor(page.view.settings.glanceRight1 || "weather")
      label: "右侧位 1"
      detail: "右侧第一项"
      SettingsPopUp {
        view: page.view
        options: glanceGroup.moduleChoices
        value: page.view.settings.glanceRight1 || "weather"
        onPicked: function(v) { page.view.settings.glanceRight1 = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: glanceGroup.iconFor(page.view.settings.glanceRight2 || "volume")
      iconTint: glanceGroup.tintFor(page.view.settings.glanceRight2 || "volume")
      label: "右侧位 2"
      detail: "右侧第二项"
      SettingsPopUp {
        view: page.view
        options: glanceGroup.moduleChoices
        value: page.view.settings.glanceRight2 || "volume"
        onPicked: function(v) { page.view.settings.glanceRight2 = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰝚"
      iconTint: page.system.purple
      label: "悬浮音乐胶囊"
      detail: "播放音乐时在岛下方显示悬浮播放胶囊"
      last: page.view.settings.glanceMediaSatellite === false
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.glanceMediaSatellite !== false
        onToggled: function(on) { page.view.settings.glanceMediaSatellite = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.view.settings.glanceMediaSatellite !== false
      icon: "󰃚"
      iconTint: page.system.purple
      label: "音乐胶囊描边"
      detail: "给悬浮音乐胶囊描一圈细边框"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.glanceMediaSatelliteBorder !== false
        onToggled: function(on) { page.view.settings.glanceMediaSatelliteBorder = on }
=======
        value: page.settings.clockFormat
        onPicked: function(v) { page.settings.clockFormat = v }
>>>>>>> origin/main
      }
    }
  }

  SettingsGroup {
    view: page.view
<<<<<<< HEAD
    title: "悬停胶囊"
    visible: (page.view.settings.hoverStyle || (page.view.settings.hoverCapsules ? "capsules" : page.view.settings.hoverExpand ? "expand" : "none")) === "capsules"
    SettingsRow {
      view: page.view
      icon: "󰀻"
      iconTint: page.system.purple
      label: "托盘应用"
      detail: "托盘图标与 Omarchy 更新"
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.capsuleTray !== false
        onToggled: function(on) { page.view.settings.capsuleTray = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰂚"
      iconTint: page.system.orange
      label: "Notifications"
      detail: "显示历史条数"
=======
    title: "Windows"
    SettingsRow {
      view: page.view
      icon: "󰍽"
      iconTint: page.system.orange
      label: "Right-click to hide"
      detail: "Hide the island; the top edge of the screen brings it back"
>>>>>>> origin/main
      SettingsSwitch {
        view: page.view
        checked: page.settings.hideOnRightClick
        onToggled: function(on) { page.settings.hideOnRightClick = on }
      }
    }
    SettingsRow {
      view: page.view
<<<<<<< HEAD
      icon: "󰒓"
      iconTint: page.system.gray
      label: "系统"
      detail: "蓝牙、网络、音量和电池"
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.capsuleSystem !== false
        onToggled: function(on) { page.view.settings.capsuleSystem = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󱂬"
      iconTint: page.system.blue
      label: "工作区"
      detail: "可切换工作区的方块"
      SettingsSwitch {
        view: page.view
        checked: !!page.view.settings.capsuleWorkspaces
        onToggled: function(on) { page.view.settings.capsuleWorkspaces = on }
      }
    }
    SettingsRow {
      view: page.view
      last: !page.view.host.addons.isEnabled("calendar") && !page.view.host.addons.isEnabled("weather")
      icon: "󰝚"
      iconTint: page.system.cyan
      label: "正在播放"
      detail: "曲目，可播放/暂停"
      SettingsSwitch {
        view: page.view
        checked: !!page.view.settings.capsuleMedia
        onToggled: function(on) { page.view.settings.capsuleMedia = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.view.host.addons.isEnabled("calendar")
      last: !page.view.host.addons.isEnabled("weather")
      icon: "󰃭"
      iconTint: page.system.red
      label: "下一个日程"
      detail: "一小时内有日程开始时"
      SettingsSwitch {
        view: page.view
        checked: !!page.view.settings.capsuleEvent
        onToggled: function(on) { page.view.settings.capsuleEvent = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.view.host.addons.isEnabled("weather")
      last: true
      icon: "󰖐"
      iconTint: page.system.yellow
      label: "天气"
      detail: "当前天气与温度"
      SettingsSwitch {
        view: page.view
        checked: !!page.view.settings.capsuleWeather
        onToggled: function(on) { page.view.settings.capsuleWeather = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "自动隐藏"
    SettingsRow {
      view: page.view
      icon: "󰊓"
      iconTint: page.system.blue
      label: "有窗口全屏时"
      detail: "全屏应用和视频时滑走"
=======
      icon: "󰊓"
      iconTint: page.system.blue
      label: "Hide during fullscreen"
      detail: "Slides away while a fullscreen app or video is showing"
      keywords: "autohide auto-hide"
>>>>>>> origin/main
      SettingsSwitch {
        view: page.view
        checked: page.settings.autoHideFullscreen
        onToggled: function(on) { page.settings.autoHideFullscreen = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󱇙"
      iconTint: page.system.green
<<<<<<< HEAD
      label: "窗口铺满时"
      detail: "窗口铺满工作区时隐藏岛"
=======
      label: "Hide when windows are tiled"
      detail: "Slides away while tiled windows fill the workspace"
      keywords: "autohide auto-hide tiling"
      SettingsSwitch {
        view: page.view
        checked: page.settings.autoHideTiling
        onToggled: function(on) { page.settings.autoHideTiling = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰖯"
      iconTint: page.system.indigo
      label: "Hide when more than one window is open"
      detail: "Slides away while the workspace has two or more windows"
      keywords: "autohide auto-hide multiple windows"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.autoHideMultipleWindows
        onToggled: function(on) { page.settings.autoHideMultipleWindows = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰹑"
      iconTint: page.system.cyan
      label: "Keep windows below the island"
      detail: "Tiled windows leave room for the island"
      keywords: "gap margin overlap"
>>>>>>> origin/main
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.settings.reserveSpace
        onToggled: function(on) { page.settings.reserveSpace = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
<<<<<<< HEAD
    title: "Omarchy 菜单"
=======
    title: "Sound"
    SettingsRow {
      view: page.view
      icon: "󰕾"
      iconTint: page.system.red
      label: "Allow volume above 100%"
      detail: "The slider, scroll wheel and volume keys reach 150%"
      keywords: "volume boost overdrive loud louder 150 percent audio"
      last: true
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.volumeBoost
        onToggled: function(on) { page.settings.volumeBoost = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "Omarchy menu"
>>>>>>> origin/main
    SettingsRow {
      view: page.view
      icon: "󰀻"
      iconTint: page.system.blue
<<<<<<< HEAD
      label: "搜索应用"
      detail: "在菜单里搜索时列出匹配的应用"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.menuApps
        onToggled: function(on) { page.view.settings.menuApps = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "外观"
    SettingsRow {
      view: page.view
      icon: "󰢷"
      iconTint: "#5ac8fa"
      label: "玻璃外壳"
      detail: Math.round(page.view.settings.glassOpacity * 100) + "% opaque · lower shows the blurred desktop more"
    }
    Item {
      Layout.fillWidth: true
      Layout.preferredHeight: 28
      Layout.leftMargin: 14
      Layout.rightMargin: 14
      Layout.bottomMargin: 12
      SettingsSlider {
        anchors.fill: parent
        view: page.view
        value: page.view.settings.glassOpacity
        onMoved: function(v) { page.view.settings.glassOpacity = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰸌"
      iconTint: "#ff375f"
      label: "彩色实时活动"
      detail: "每个活动使用自己的强调色"
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.colorfulLiveActivities
        onToggled: function(on) { page.view.settings.colorfulLiveActivities = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󱂫"
      iconTint: "#2f6fed"
      label: "彩色侧栏图标"
      detail: "设置各处使用 macOS 风格彩色图标"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.view.settings.colorfulSettingsIcons
        onToggled: function(on) { page.view.settings.colorfulSettingsIcons = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "文字"
    SettingsRow {
      view: page.view
      icon: "󰛖"
      iconTint: page.system.purple
      label: "字体"
      detail: "内置、Omarchy 菜单字体或自选"
      SettingsPopUp {
        view: page.view
        options: [
          { label: "内置默认", value: "island" },
          { label: "Omarchy 默认", value: "omarchy" },
          { label: "自定义", value: "custom" }
        ]
        value: page.view.settings.textFontMode
        onPicked: function(v) { page.view.settings.textFontMode = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰬈"
      iconTint: page.system.purple
      label: "自定义字体"
      detail: "搜索已安装字体"
      visible: page.view.settings.textFontMode === "custom"
      SettingsFontPicker {
        view: page.view
        value: page.view.settings.customFont
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰊄"
      iconTint: page.system.gray
      label: "文字大小"
      detail: "缩放胶囊与展开视图里的文字"
      last: true
      SettingsSegmented {
        view: page.view
        options: [{ label: "S", value: 0.9 }, { label: "M", value: 1 }, { label: "L", value: 1.15 }, { label: "XL", value: 1.3 }]
        value: page.view.settings.textScale
        onPicked: function(v) { page.view.settings.textScale = v }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "动效"
    SettingsRow {
      view: page.view
      icon: "󰓅"
      iconTint: page.system.green
      label: "动画速度"
      detail: "岛形变与回位速度"
      last: true
      SettingsSegmented {
        view: page.view
        options: [{ label: "较快", value: 1 }, { label: "标准", value: 1.5 }, { label: "舒缓", value: 2 }]
        value: page.view.settings.motionScale
        onPicked: function(v) { page.view.settings.motionScale = v }
=======
      label: "Include apps in search"
      detail: "Searching the menu also lists matching apps"
      keywords: "applications launcher"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.settings.menuApps
        onToggled: function(on) { page.settings.menuApps = on }
>>>>>>> origin/main
      }
    }
  }
}
