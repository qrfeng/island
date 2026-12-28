import QtQuick
import "../../components"

// Plugins added with `omarchy plugin add` (every third-party plugin but the
// bar in use, and the island's own notifications companion, which setup
// manages: switching it off here would quietly bring back Omarchy's
// notifications and send the island back to "Click to Setup"). Enter opens
// an enabled panel, overlay, or menu plugin through the shell, or a bar
// widget from the bar layout (see services/BarWidgetHost); on any other
// plugin it flips enabled. Shift+Enter always flips enabled, the same as
// `omarchy plugin enable|disable`. An openable plugin shows its shortcut at
// the right; clicking the keys opens Settings → Keybinds, where it is set.
//
// The second tab is the marketplace: Okomart's cached catalog of every
// plugin the registry lists (see the marketplace section in PluginsAddon).
// Enter installs, and since a plugin is code that will run, it asks once
// more on the same row first; plugins with a safe update say 更新 instead.
// Ctrl+Tab (or clicking a tab chip) switches between the two pages.
ListPicker {
  id: plugins
  placeholder: "搜索插件"
  hint: "Ctrl+Tab 换页 · ⇧⏎ 开关"
  tabs: [{ label: "已装", count: all.length }, { label: "集市", count: addon.marketAvailable }]
  tabIndex: addon.marketTab
  onTabChosen: function(index) {
    addon.marketTab = index
    if (index === 1 && !addon.marketLoading) addon.readCached()
  }
  emptyText: addon.marketTab === 1
    ? (addon.marketLoading ? "目录更新中…" : "无匹配插件")
    : all.length ? "无匹配插件" : loading ? "加载中…" : "还没有添加插件"
  rowHeight: 46
  visibleRows: 9
  items: {
    var q = query.trim().toLowerCase()
    var match = function(p) {
      return !q || p.name.toLowerCase().indexOf(q) !== -1 || p.id.toLowerCase().indexOf(q) !== -1
        || String(p.desc || "").toLowerCase().indexOf(q) !== -1
    }
    if (addon.marketTab === 1) return addon.marketHeader.concat(addon.catalogRows.filter(match))
    return all.filter(function(p) { return match(p) })
  }
  onChosen: function(entry) {
    if (entry.pseudo) {
      if (entry.key === "__refresh__") addon.refreshMarket()
      return
    }
    if (entry.market) {
      // An installed plugin keeps its normal behaviour wherever it is shown.
      var inst = addon.entryFor(entry.id)
      if (inst) {
        if (inst.openable && inst.enabled) open(inst)
        else setEnabled(inst, !inst.enabled)
      } else addon.marketAction(entry)
      return
    }
    if (entry.openable && entry.enabled) open(entry)
    else setEnabled(entry, !entry.enabled)
  }
  onKeyFilter: function(event) {
    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ShiftModifier)) {
      if (selected && !selected.market) setEnabled(selected, !selected.enabled)
      event.accepted = true
    }
  }
  onActiveChanged: {
    if (!active) return
    refresh()
    if (addon.marketTab === 1 && !addon.marketLoading) addon.readCached()
  }

  // The list, shortcuts, and actions live in the addon (see PluginsAddon),
  // which the control center's tiles share.
  required property var addon
  readonly property var all: addon.all
  readonly property bool loading: addon.loading
  readonly property var keysById: addon.keysById
  function keyText(keys) { return addon.keyText(keys) }
  function refresh() { addon.refresh() }
  function setEnabled(entry, enabled) { addon.setEnabled(entry, enabled) }
  function open(entry) { addon.open(entry) }

  row: Component {
    Item {
      id: pluginRow
      property var entry: ({})
      property bool selected: false

      Text {
        id: icon
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        horizontalAlignment: Text.AlignHCenter
<<<<<<< HEAD
        text: pluginRow.entry.pseudo ? "󰑐" : pluginRow.entry.market ? "󰏗" : "󰐱"
=======
        text: plugins.addon.iconOf(pluginRow.entry.id).text
>>>>>>> origin/main
        color: pluginRow.entry.enabled ? plugins.host.theme.accent : plugins.host.theme.muted
        font.family: plugins.addon.iconOf(pluginRow.entry.id).family || plugins.host.theme.fontFamily
        font.pixelSize: plugins.host.theme.px(17)
      }
      Column {
        anchors.left: icon.right
        anchors.leftMargin: 12
        anchors.right: keysChip.visible ? keysChip.left : stateLabel.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Text {
          width: parent.width
          text: String(pluginRow.entry.name || "")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: plugins.host.theme.text
          font.family: plugins.host.theme.textFontFamily
          font.letterSpacing: plugins.host.theme.tracking(plugins.host.theme.textFontFamily, plugins.host.theme.size.body)
          font.pixelSize: plugins.host.theme.size.body
          font.weight: Font.Medium
        }
        Text {
          width: parent.width
          readonly property var entry: pluginRow.entry
          text: entry.market
            ? String(entry.id || "") + (entry.desc ? " · " + entry.desc : "")
            : String(entry.id || "") + " · " + (entry.kinds || []).join(", ")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: plugins.host.theme.muted
          font.family: plugins.host.theme.textFontFamily
          font.letterSpacing: plugins.host.theme.tracking(plugins.host.theme.textFontFamily, plugins.host.theme.size.subheadline)
          font.pixelSize: plugins.host.theme.size.subheadline
        }
      }
      // Taken by the picker before its own click (see ListPicker's clickAt).
      function clickAt(x, y) {
        var at = mapToItem(keysChip, x, y)
        if (!keysChip.visible || at.x < 0 || at.y < 0 || at.x > keysChip.width || at.y > keysChip.height) return false
        plugins.host.openSettings("Keybinds")
        return true
      }
      Rectangle {
        id: keysChip
        visible: pluginRow.entry.market !== true && pluginRow.entry.openable === true && pluginRow.entry.enabled === true
        anchors.right: stateLabel.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: keysText.implicitWidth + 14
        height: 22
        radius: plugins.host.theme.radii.small
        color: plugins.host.theme.solid("raised")
        Text {
          id: keysText
          anchors.centerIn: parent
          readonly property string keys: plugins.keysById[pluginRow.entry.id] || ""
          text: plugins.keyText(keys)
          color: keys === "" ? plugins.host.theme.muted : plugins.host.theme.text
          font.family: plugins.host.theme.textFontFamily
          font.letterSpacing: plugins.host.theme.tracking(plugins.host.theme.textFontFamily, plugins.host.theme.size.subheadline)
          font.pixelSize: plugins.host.theme.size.subheadline
          font.weight: Font.DemiBold
        }
      }
      Text {
        id: stateLabel
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        readonly property var pend: plugins.addon.pending
        readonly property bool confirmed: !!pend && pend.id === pluginRow.entry.id
        text: pluginRow.entry.market
          ? (confirmed ? (pluginRow.entry.safeUpdate ? "再按 Enter 更新" : "再按 Enter 安装")
            : pluginRow.entry.safeUpdate ? "更新" : pluginRow.entry.installed ? "已装" : "安装")
          : pluginRow.entry.enabled ? (pluginRow.entry.openable ? "Open" : "On") : "Off"
        color: pluginRow.entry.market
          ? (confirmed || pluginRow.entry.safeUpdate ? plugins.host.theme.accent : plugins.host.theme.muted)
          : pluginRow.entry.enabled ? plugins.host.theme.text : plugins.host.theme.muted
        font.family: plugins.host.theme.textFontFamily
        font.letterSpacing: plugins.host.theme.tracking(plugins.host.theme.textFontFamily, plugins.host.theme.size.callout)
        font.pixelSize: plugins.host.theme.size.callout
      }
    }
  }
}
