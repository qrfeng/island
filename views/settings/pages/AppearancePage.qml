import QtQuick
import QtQuick.Layouts
import "../controls"

// Settings → Appearance: the island's shape, what hovering it shows,
// colours, text and motion.
ColumnLayout {
  id: page
  required property var view
  readonly property string settingsPageName: "Appearance"
  readonly property var system: view.host.theme.system
  readonly property var settings: view.settings
  readonly property string hoverStyle: settings.hoverStyle || "none"
  visible: view.currentPage === settingsPageName
  Layout.fillWidth: true
  spacing: page.view.groupSpacing

  SettingsGroup {
    view: page.view
    title: "岛"
    SettingsRow {
      view: page.view
      icon: "󰌢"
      iconTint: page.system.indigo
      label: "刘海样式"
      detail: "贴住顶部边缘，形似 MacBook 刘海"
      SettingsSwitch {
        view: page.view
        checked: page.settings.notch
        onToggled: function(on) { page.settings.notch = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰞕"
      iconTint: page.system.indigo
      label: "距顶部距离"
      detail: "屏幕顶部边缘与岛之间的像素"
      keywords: "gap offset margin position"
      // The notch keeps the island flush with the edge.
      visible: !page.settings.notch
      searchable: !page.settings.notch
      SettingsNumberField {
        readonly property var store: page.view.host.settingsStore
        view: page.view
        from: store.topGapMin
        to: store.topGapMax
        suffix: "px"
        value: store.topGap
        onPicked: function(v) { page.settings.topGap = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰄮"
      iconTint: page.system.gray
      label: "描边"
      detail: "给空闲的岛描一圈细亮边"
      keywords: "border"
      SettingsSwitch {
        view: page.view
        checked: page.settings.restingOutline
        onToggled: function(on) { page.settings.restingOutline = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰃟"
      iconTint: page.system.gray
      label: "外观"
      detail: "经典黑、浅色，或使用 Omarchy 主题背景"
      keywords: "theme background dark light mode colour color"
      last: true
      SettingsSegmented {
        view: page.view
        options: [
          { label: "深色", value: "dark" },
          { label: "浅色", value: "light" },
          { label: "主题", value: "theme" }
        ]
        value: page.view.host.theme.appearanceMode
        onPicked: function(v) {
          page.settings.appearance = v
          page.settings.themeBackground = (v === "theme")
        }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "液态玻璃"
    SettingsRow {
      view: page.view
      icon: "󰂵"
      iconTint: page.system.cyan
      label: "液态玻璃"
      detail: "半透明光学玻璃，带实时 Hyprland 模糊，支持深色、浅色和主题"
      keywords: "glass frost blur translucent tahoe liquid"
      last: !page.settings.liquidGlass
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.liquidGlass
        onToggled: function(on) { page.settings.liquidGlass = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: !!page.settings.liquidGlass
      searchable: !!page.settings.liquidGlass
      icon: "󰌶"
      iconTint: page.system.blue
      label: "玻璃效果"
      detail: "动态：随指针移动并带高光边；静态：固定光学光照，GPU 占用更低"
      keywords: "glass dynamic static reactive specular pointer gpu"
      SettingsSegmented {
        view: page.view
        options: [
          { label: "动态", value: "dynamic" },
          { label: "静态", value: "static" }
        ]
        value: page.view.host.settingsStore.glassStyle
        onPicked: function(v) { page.settings.glassStyle = v }
      }
    }
    SettingsRow {
      view: page.view
      visible: !!page.settings.liquidGlass
      searchable: !!page.settings.liquidGlass
      icon: "󰌁"
      iconTint: page.system.cyan
      label: "玻璃通透度"
      detail: "透过玻璃表面能看到多少模糊桌面"
      keywords: "glass opacity transparency clear frost tint"
      SettingsSegmented {
        view: page.view
        options: [
          { label: "通透", value: 0.22 },
          { label: "均衡", value: 0.38 },
          { label: "磨砂", value: 0.58 }
        ]
        value: page.view.host.settingsStore.glassOpacity
        onPicked: function(v) { page.settings.glassOpacity = v }
      }
    }
    SettingsRow {
      view: page.view
      visible: !!page.settings.liquidGlass
      searchable: !!page.settings.liquidGlass
      icon: "󰔎"
      iconTint: page.system.indigo
      label: "折射"
      detail: "曲面边缘高光、内部透镜和色散边的强度"
      keywords: "glass refraction specular highlight intensity bevel prism"
      last: true
      SettingsSegmented {
        view: page.view
        options: [
          { label: "轻微", value: 0.45 },
          { label: "适中", value: 0.75 },
          { label: "鲜明", value: 1.0 }
        ]
        value: page.view.host.settingsStore.glassIntensity
        onPicked: function(v) { page.settings.glassIntensity = v }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "悬停"
    SettingsRow {
      view: page.view
      icon: "󰁌"
      iconTint: page.system.blue
      label: "悬停样式"
      detail: "指针停在空闲岛上时显示什么"
      keywords: "glance capsules expand"
      last: true
      SettingsPopUp {
        view: page.view
        options: [
          { label: "󰁌  展开为速览", short: "速览", value: "expand" },
          { label: "󰂚  两侧胶囊", short: "胶囊", value: "capsules" },
          { label: "󰅖  不显示", short: "无", value: "none" }
        ]
        value: page.hoverStyle
        onPicked: function(v) { page.settings.hoverStyle = v }
      }
    }
  }

  SettingsGroup {
    id: glanceGroup
    view: page.view
    title: "速览"
    visible: page.hoverStyle === "expand"
    searchable: page.hoverStyle === "expand"

    readonly property var kinds: ({
      workspace: { label: "工作区", icon: "󱂬", tint: page.system.blue },
      battery: { label: "电池", icon: "󰁹", tint: page.system.green },
      network: { label: "网络", icon: "󰤨", tint: page.system.cyan },
      weather: { label: "天气", icon: "󰖐", tint: page.system.yellow },
      media: { label: "正在播放", icon: "󰝚", tint: page.system.purple },
      volume: { label: "音量", icon: "󰕾", tint: page.system.orange },
      none: { label: "无", icon: "󰅖", tint: page.system.gray }
    })
    readonly property var order: ["workspace", "battery", "network", "weather", "media", "volume", "none"]
    readonly property var slots: [
      { key: "glanceLeft1", label: "左侧位 1", detail: "左侧第 1 项", fallback: "workspace" },
      { key: "glanceLeft2", label: "左侧位 2", detail: "左侧第 2 项", fallback: "battery" },
      { key: "glanceRight1", label: "右侧位 1", detail: "右侧第 1 项", fallback: "weather" },
      { key: "glanceRight2", label: "右侧位 2", detail: "右侧第 2 项", fallback: "volume" }
    ]
    function valueOf(slot) { return page.settings[slot.key] || slot.fallback }
    // The slot other than `slot` showing `kind`, if any.
    function slotWith(kind, slot) {
      if (kind === "none") return null
      for (var i = 0; i < slots.length; i++)
        if (slots[i].key !== slot.key && valueOf(slots[i]) === kind) return slots[i]
      return null
    }
    // Each slot shows a different item: one already in another slot trades
    // places with this one.
    function pick(slot, kind) {
      var other = slotWith(kind, slot)
      if (other) page.settings[other.key] = valueOf(slot)
      page.settings[slot.key] = kind
    }

    Repeater {
      model: glanceGroup.slots
      delegate: SettingsRow {
        id: slotRow
        required property var modelData
        readonly property string kind: glanceGroup.valueOf(modelData)
        view: page.view
        icon: (glanceGroup.kinds[kind] || glanceGroup.kinds.none).icon
        iconTint: (glanceGroup.kinds[kind] || glanceGroup.kinds.none).tint
        label: modelData.label
        detail: modelData.detail
        keywords: "glance"
        SettingsPopUp {
          view: page.view
          options: glanceGroup.order.map(function(kind) {
            var item = glanceGroup.kinds[kind]
            var other = glanceGroup.slotWith(kind, slotRow.modelData)
            return { label: item.icon + "  " + item.label + (other ? "  · swaps with " + other.label : ""), short: item.label, value: kind }
          })
          value: slotRow.kind
          onPicked: function(v) { glanceGroup.pick(slotRow.modelData, v) }
        }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰝚"
      iconTint: page.system.purple
      label: "悬浮音乐胶囊"
      detail: "播放音乐时在岛下方显示一个小播放器"
      keywords: "glance media satellite"
      last: page.settings.glanceMediaSatellite === false
      SettingsSwitch {
        view: page.view
        checked: page.settings.glanceMediaSatellite !== false
        onToggled: function(on) { page.settings.glanceMediaSatellite = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.settings.glanceMediaSatellite !== false
      searchable: page.settings.glanceMediaSatellite !== false
      icon: "󰃚"
      iconTint: page.system.purple
      label: "音乐胶囊描边"
      detail: "给悬浮音乐胶囊描一圈细边框"
      keywords: "glance media satellite outline"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.settings.glanceMediaSatelliteBorder !== false
        onToggled: function(on) { page.settings.glanceMediaSatelliteBorder = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "悬停胶囊"
    visible: page.hoverStyle === "capsules"
    searchable: page.hoverStyle === "capsules"
    SettingsRow {
      view: page.view
      icon: "󰀻"
      iconTint: page.system.purple
      label: "托盘应用"
      detail: "托盘图标与 Omarchy 更新"
      SettingsSwitch {
        view: page.view
        checked: page.settings.capsuleTray !== false
        onToggled: function(on) { page.settings.capsuleTray = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰂚"
      iconTint: page.system.orange
      label: "通知"
      detail: "历史记录里显示多少条通知"
      SettingsSwitch {
        view: page.view
        checked: page.settings.capsuleNotifications !== false
        onToggled: function(on) { page.settings.capsuleNotifications = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰒓"
      iconTint: page.system.gray
      label: "系统"
      detail: "蓝牙、网络、音量和电池"
      SettingsSwitch {
        view: page.view
        checked: page.settings.capsuleSystem !== false
        onToggled: function(on) { page.settings.capsuleSystem = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󱂬"
      iconTint: page.system.blue
      label: "工作区"
      detail: "切换工作区的按钮"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.capsuleWorkspaces
        onToggled: function(on) { page.settings.capsuleWorkspaces = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰝚"
      iconTint: page.system.cyan
      label: "正在播放"
      detail: "当前曲目，可播放和暂停"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.capsuleMedia
        onToggled: function(on) { page.settings.capsuleMedia = on }
      }
    }
    // It needs the Plugins addon for the list, so turning it on turns that on.
    SettingsRow {
      view: page.view
      last: !page.view.host.addons.isEnabled("calendar") && !page.view.host.addons.isEnabled("weather")
      icon: "󰐱"
      iconTint: page.system.orange
      label: "插件"
      detail: "打开插件的按钮；启用 Plugins 插件"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.capsulePlugins && page.view.host.addons.isEnabled("plugins")
        onToggled: function(on) {
          page.settings.capsulePlugins = on
          if (on) page.view.host.addons.setEnabled("plugins", true)
        }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.view.host.addons.isEnabled("calendar")
      searchable: page.view.host.addons.isEnabled("calendar")
      last: !page.view.host.addons.isEnabled("weather")
      icon: "󰃭"
      iconTint: page.system.red
      label: "下一个日程"
      detail: "一小时内有日程开始时显示下一个日程"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.capsuleEvent
        onToggled: function(on) { page.settings.capsuleEvent = on }
      }
    }
    SettingsRow {
      view: page.view
      visible: page.view.host.addons.isEnabled("weather")
      searchable: page.view.host.addons.isEnabled("weather")
      last: true
      icon: "󰖐"
      iconTint: page.system.yellow
      label: "Weather"
      detail: "当前天气与温度"
      SettingsSwitch {
        view: page.view
        checked: !!page.settings.capsuleWeather
        onToggled: function(on) { page.settings.capsuleWeather = on }
      }
    }
  }

  SettingsGroup {
    view: page.view
    title: "颜色"
    SettingsRow {
      view: page.view
      icon: "󰸌"
      iconTint: page.system.red
      label: "彩色实时活动"
      detail: "每个活动使用自己的颜色而不是强调色"
      keywords: "colour"
      SettingsSwitch {
        view: page.view
        checked: page.settings.colorfulLiveActivities
        onToggled: function(on) { page.settings.colorfulLiveActivities = on }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󱂫"
      iconTint: page.system.blue
      label: "彩色设置图标"
      detail: "设置图标用彩色而不是灰色"
      keywords: "colour sidebar"
      last: true
      SettingsSwitch {
        view: page.view
        checked: page.settings.colorfulSettingsIcons
        onToggled: function(on) { page.settings.colorfulSettingsIcons = on }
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
      detail: "所有岛内文字使用的字体"
      keywords: "typeface"
      SettingsPopUp {
        view: page.view
        options: [
          { label: "内置默认", value: "island" },
          { label: "Omarchy 菜单字体", value: "omarchy" },
          { label: "自定义", value: "custom" }
        ]
        value: page.settings.textFontMode
        onPicked: function(v) { page.settings.textFontMode = v }
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰬈"
      iconTint: page.system.purple
      label: "自定义字体"
      detail: "本机安装的任意字体"
      keywords: "typeface"
      visible: page.settings.textFontMode === "custom"
      searchable: page.settings.textFontMode === "custom"
      SettingsFontPicker {
        view: page.view
        value: page.settings.customFont
      }
    }
    SettingsRow {
      view: page.view
      icon: "󰊄"
      iconTint: page.system.gray
      label: "文字大小"
      detail: "缩放岛上所有文字"
      keywords: "font scale bigger smaller"
      last: true
      SettingsSegmented {
        view: page.view
        options: [{ label: "S", value: 0.9 }, { label: "M", value: 1 }, { label: "L", value: 1.15 }, { label: "XL", value: 1.3 }]
        value: page.settings.textScale
        onPicked: function(v) { page.settings.textScale = v }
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
      detail: "岛形变速度"
      keywords: "animations"
      last: true
      SettingsSegmented {
        view: page.view
        options: [{ label: "较快", value: 1 }, { label: "标准", value: 1.5 }, { label: "舒缓", value: 2 }]
        value: page.settings.motionScale
        onPicked: function(v) { page.settings.motionScale = v }
      }
    }
  }
}
