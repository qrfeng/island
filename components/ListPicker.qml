import QtQuick

// Shared list view for the island: a search field over a scrolling list, with
// the selected row marked by a soft highlight and an accent bar. With
// `columns` above 1 it becomes a grid of cells (the selected one highlighted)
// and ←/→ move across while ↑/↓ move by rows.
// Keyboard: type to search, ↑/↓ (or Tab, PageUp/PageDown) to move, Enter to
// choose, Esc to close. Clicking a row chooses it.
//
// The owner filters: bind `items` to a list computed from `query`. Rows are
// drawn by `row`, a component whose root declares `property var entry` and
// `property bool selected` (and optionally `property bool fillSelection`,
// for the views that fill the selected row with the accent). An optional
// `side` component (same `entry` property, bound to the selected item) is
// shown in a pane to the right of
// the list, `sideWidth` wide.
Item {
  id: picker
  required property var host
  property bool active: false
  property var items: []
  property Component row
  property Component side
  property int sideWidth: 300
  // Lets a view show the pane only for some items (e.g. just images).
  property bool sideVisible: true
  readonly property bool showSide: !!side && sideVisible
  property string placeholder: "搜索"
  property string emptyText: "无匹配结果"
  // One dim line in the search row's right edge, for the keys this view also
  // answers (Delete, Shift+Enter, ...). Empty by default, so every other
  // picker looks exactly as it did.
  property string hint: ""
  // Spotlight-style selection: the selected row fills with the theme accent
  // (rows should switch their text to host.theme.accentText when selected).
  property bool fillSelection: false
  // How dim a `disabled:` row looks. The default suits a menu entry you cannot
  // pick right now; a view that lists a whole read-only layer (the keybinding
  // list's terminal layers) raises it so those rows stay readable.
  property real disabledOpacity: 0.4
  // Optional group tabs above the list: `tabs` is a list of {label, count} and
  // `tabChosen` reports the clicked one (or Ctrl+Tab / Ctrl+Shift+Tab). The view
  // owns what a tab means; this widget only draws and cycles it. A view that
  // leaves `tabs` empty is laid out exactly as before - the strip has no height.
  property var tabs: []
  property int tabIndex: 0
  readonly property bool tabsShown: (tabs ? tabs.length : 0) > 1
  signal tabChosen(int index)
  function cycleTab(delta) {
    if (!tabsShown) return
    tabChosen((tabIndex + delta + tabs.length) % tabs.length)
  }
  property int rowHeight: 50
  // The list fits its contents, from `minRows` up to `visibleRows` rows, so
  // the island morphs as you type or change menus instead of leaving space.
  property int visibleRows: 7
  property int minRows: 1
  readonly property int contentRows: grid ? Math.ceil(items.length / columns) : items.length
  readonly property int shownRows: Math.max(minRows, Math.min(visibleRows, contentRows))
  property int columns: 1
  readonly property bool grid: columns > 1
  readonly property string query: search.text
  readonly property var selected: items[list.currentIndex] || null
  signal chosen(var entry)
  // Offered every key first; a view sets event.accepted to handle one itself
  // (e.g. Delete to remove an entry, Shift+Enter for a second action).
  signal keyFilter(var event)

  implicitHeight: search.height + (tabsShown ? 8 + tabsStrip.height + 10 : 0) + 10 + list.height

  onActiveChanged: {
    if (!active) return
    search.clear()
    reset()
    Qt.callLater(function() { search.focusInput() })
  }
  onQueryChanged: reset()
  // The list re-forms under the cursor (results, clipboard, the live app
  // list), so keep the selection on a row that exists and can be picked.
  onItemsChanged: {
    if (!list) return
    if (!items.length) { list.currentIndex = 0; return }
    if (list.currentIndex >= items.length || isDisabled(items[list.currentIndex]))
      list.currentIndex = firstSelectable()
  }

  function clearSearch() { search.clear() }
  // Rows whose `disabled:` guard answered true stay listed but dimmed, and
  // the cursor steps over them, the way Omarchy's menu treats them.
  function isDisabled(item) { return !!(item && item.disabled) }
  function firstSelectable() {
    for (var i = 0; i < items.length; i++) if (!isDisabled(items[i])) return i
    return 0
  }
  function reset() {
    list.currentIndex = firstSelectable()
    if (items.length) list.positionViewAtIndex(list.currentIndex, GridView.Contain)
  }
  function move(delta) {
    if (!items.length) return
    var next = list.currentIndex
    for (var step = 0; step < items.length; step++) {
      next = Math.max(0, Math.min(items.length - 1, next + delta))
      if (!isDisabled(items[next])) { list.currentIndex = next; return }
    }
  }

  SearchField {
    id: search
    host: picker.host
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    placeholder: picker.placeholder
    onKeyPressed: function(event) {
      picker.keyFilter(event)
      if (event.accepted) return
      if (picker.grid && event.key === Qt.Key_Right) {
        picker.move(1); event.accepted = true
      } else if (picker.grid && event.key === Qt.Key_Left) {
        picker.move(-1); event.accepted = true
      } else if (event.key === Qt.Key_Down) {
        picker.move(picker.columns); event.accepted = true
      } else if (event.key === Qt.Key_Up) {
        picker.move(-picker.columns); event.accepted = true
      } else if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
        picker.cycleTab(event.modifiers & Qt.ShiftModifier ? -1 : 1); event.accepted = true
      } else if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)) {
        picker.move(1); event.accepted = true
      } else if (event.key === Qt.Key_Backtab) {
        picker.move(-1); event.accepted = true
      } else if (event.key === Qt.Key_PageDown) {
        picker.move(picker.visibleRows * picker.columns); event.accepted = true
      } else if (event.key === Qt.Key_PageUp) {
        picker.move(-picker.visibleRows * picker.columns); event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        if (picker.selected && !picker.isDisabled(picker.selected)) picker.chosen(picker.selected)
        event.accepted = true
      } else if (event.key === Qt.Key_Escape) {
        picker.host.view = "rest"; event.accepted = true
      }
    }
  }

  // Inside the field, not beside it, so it draws over the input rather than
  // under it: the keys this list answers besides the obvious one. It hides
  // itself the moment he starts typing, so it never fights a long query.
  Text {
    visible: picker.hint !== "" && picker.query === ""
    text: picker.hint
    anchors.right: search.right
    anchors.rightMargin: 14
    anchors.verticalCenter: search.verticalCenter
    font.family: picker.host.theme.textFontFamily
    font.pixelSize: 12
    color: Qt.rgba(1, 1, 1, 0.34)
  }

  Item {
    id: tabsStrip
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: search.bottom
    anchors.topMargin: picker.tabsShown ? 8 : 0
    height: picker.tabsShown ? tabsFlow.implicitHeight : 0
    visible: picker.tabsShown

    Flow {
      id: tabsFlow
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      spacing: 6

      Repeater {
        model: picker.tabs
        delegate: Rectangle {
          id: tabChip
          required property var modelData
          required property int index
          readonly property bool on: picker.tabIndex === tabChip.index
          width: tabLabel.implicitWidth + 18
          height: 24
          radius: 12
          color: tabChip.on
            ? picker.host.theme.withAlpha(picker.host.theme.accent, 0.2)
            : picker.host.theme.withAlpha(picker.host.theme.text, 0.05)
          border.width: 1
          border.color: tabChip.on
            ? picker.host.theme.withAlpha(picker.host.theme.accent, 0.55)
            : picker.host.theme.withAlpha(picker.host.theme.text, 0.1)

          Text {
            id: tabLabel
            anchors.centerIn: parent
            text: String(tabChip.modelData.label) + " " + tabChip.modelData.count
            textFormat: Text.PlainText
            color: tabChip.on ? picker.host.theme.text : picker.host.theme.muted
            font.family: picker.host.theme.textFontFamily
            font.pixelSize: picker.host.theme.px(12)
            font.weight: tabChip.on ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: picker.tabChosen(tabChip.index)
          }
        }
      }
    }
  }

  // A GridView with one full-width column doubles as the list.
  GridView {
    id: list
    OverlayScrollbar { flickable: list; parent: list; theme: picker.host.theme }
    anchors.left: parent.left
    anchors.right: picker.showSide ? sidePane.left : parent.right
    anchors.rightMargin: picker.showSide ? 12 : 0
    anchors.top: tabsStrip.visible ? tabsStrip.bottom : search.bottom
    anchors.topMargin: 10
    height: picker.rowHeight * picker.shownRows
    cellWidth: Math.floor(width / picker.columns)
    cellHeight: picker.rowHeight
    clip: true
    model: picker.items
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

    // One highlight for the whole list that glides to the selected row,
    // rather than each row lighting up on its own.
    highlightFollowsCurrentItem: false
    highlight: Rectangle {
      id: highlight
      readonly property Item at: list.currentItem
      readonly property bool atDisabled: !!at && at.itemDisabled
      // Only glide from one row to another: when rows come back (say after a
      // search with no results) it appears on its row instead of sliding in
      // from the corner. Re-armed a tick later, once it has jumped there (if
      // the list hasn't been torn down meanwhile).
      property bool glides: false
      onAtChanged: {
        if (!at) glides = false
        else if (!glides) Qt.callLater(function() { if (highlight && highlight.at) highlight.glides = true })
      }
      visible: !!at && list.count > 0
      x: at ? at.x + (picker.grid ? 3 : 0) : 0
      y: at ? at.y + (picker.grid ? 3 : 0) : 0
      width: list.cellWidth - (picker.grid ? 6 : 0)
      height: list.cellHeight - (picker.grid ? 6 : 0)
      radius: 12
      color: picker.fillSelection ? picker.host.theme.accent
        : picker.grid ? picker.host.theme.accentFill("medium")
          : picker.host.theme.fill("raised")
      opacity: atDisabled ? 0.4 : 1
      Behavior on x { enabled: highlight.glides; MotionAnimation { theme: picker.host.theme; pace: "quick" } }
      Behavior on y { enabled: highlight.glides; MotionAnimation { theme: picker.host.theme; pace: "quick" } }
    }

    delegate: Item {
      id: slot
      required property var modelData
      required property int index
      readonly property bool isSelected: GridView.isCurrentItem
      readonly property bool itemDisabled: picker.isDisabled(slot.modelData)
      width: list.cellWidth
      height: list.cellHeight
      opacity: slot.itemDisabled ? picker.disabledOpacity : 1

      Loader {
        id: rowLoader
        anchors.fill: parent
        scale: picker.grid && slotMouse.pressed && !slot.itemDisabled ? 0.96 : 1
        Behavior on scale { MotionAnimation { theme: picker.host.theme; pace: slotMouse.pressed ? "press" : "standard" } }
        anchors.leftMargin: picker.grid ? 0 : 10
        anchors.rightMargin: picker.grid ? 0 : 12
        sourceComponent: picker.row
        onLoaded: {
          item.entry = Qt.binding(function() { return slot.modelData || ({}) })
          item.selected = Qt.binding(function() { return slot.isSelected })
          // Rows that opt in (`property bool fillSelection`) get told when the
          // accent sits under them; the highlight rectangle paints it anyway.
          if (item.fillSelection !== undefined)
            item.fillSelection = Qt.binding(function() { return picker.fillSelection && (picker.grid || slot.isSelected) })
        }
      }
      MouseArea {
        id: slotMouse
        anchors.fill: parent
        cursorShape: slot.itemDisabled ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: function(mouse) {
          if (slot.itemDisabled) return
          // A row can take a click on a part of itself (clickAt, true when it did).
          var row = rowLoader.item
          var at = row && row.clickAt ? mapToItem(row, mouse.x, mouse.y) : null
          if (!at || !row.clickAt(at.x, at.y)) picker.chosen(slot.modelData)
        }
      }
    }

    // Soft edges where the list runs on above or below, as in Settings.
    // A fixed model, so scrolling only changes the opacity (and the fade runs)
    // instead of rebuilding the edges.
    Repeater {
      model: 2
      delegate: Rectangle {
        required property int index
        readonly property bool upper: index === 0
        readonly property real scrolled: list.contentY - list.originY
        parent: list
        z: 2
        anchors.left: parent.left
        anchors.right: parent.right
        y: upper ? 0 : list.height - height
        height: 24
        opacity: (upper ? scrolled > 1 : scrolled < list.contentHeight - list.height - 1) ? 1 : 0
        Behavior on opacity { MotionAnimation { theme: picker.host.theme; pace: "fade"; curve: "fade" } }
        gradient: Gradient {
          GradientStop { position: 0; color: upper ? picker.host.theme.background : "transparent" }
          GradientStop { position: 1; color: upper ? "transparent" : picker.host.theme.background }
        }
      }
    }

    Text {
      anchors.centerIn: parent
      visible: picker.items.length === 0
      text: picker.emptyText
      color: picker.host.theme.muted
      font.family: picker.host.theme.textFontFamily
      font.letterSpacing: picker.host.theme.tracking(picker.host.theme.textFontFamily, picker.host.theme.px(13))
      font.pixelSize: picker.host.theme.px(13)
    }
  }

  // Details for the selected item (e.g. a clipboard image preview).
  Rectangle {
    id: sidePane
    visible: picker.showSide
    anchors.right: parent.right
    anchors.top: list.top
    anchors.bottom: list.bottom
    width: picker.showSide ? picker.sideWidth : 0
    color: "transparent"
    Loader {
      anchors.fill: parent
      anchors.margins: 4
      sourceComponent: picker.side
      onLoaded: item.entry = Qt.binding(function() { return picker.selected || ({}) })
    }
  }
}
