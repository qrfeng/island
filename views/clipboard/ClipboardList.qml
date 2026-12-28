import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../components"
// Omarchy's own history helpers, so search and previews match its picker.
import "file:///usr/share/omarchy/shell/plugins/clipboard/ClipboardHistory.js" as ClipboardHistory

// Clipboard history: the shared list view over the history Omarchy's
// clipboard plugin keeps (it stays in charge of capturing copies; this only
// reads and acts on them). Enter pastes into the app you were using,
// Shift+Enter copies without pasting, Alt+Enter opens the entry, and Delete
// removes it — the same keys and commands as Omarchy's picker. On top of
// that: Ctrl+Enter pins an entry (pins live in their own file, so they
// survive even when Omarchy trims the history), Ctrl+Space ticks a row,
// Ctrl+A ticks them all, Ctrl+D deletes the ticked ones (or the selected
// row when none are ticked), and Ctrl+Shift+D clears the history — pressed
// twice; pinned entries stay. Ticks are keyed by the entry's stable key, so
// searching or paging never loses them.
ListPicker {
  id: clipboard
<<<<<<< HEAD
  placeholder: "搜索剪贴板"
  // One line, worded for the current state.
  hint: confirmClear ? "再按一次 Ctrl+Shift+D 真的清空（置顶保留）" :
        markedCount ? markedCount + " 条已选 · Ctrl+D 删除 · Ctrl+A 全选/取消 · Esc 取消勾选" :
        "Enter 粘贴 · Ctrl+Enter 置顶 · Delete 删除 · Ctrl+Space 多选"
  emptyText: query !== "" ? "无匹配内容" : "剪贴板历史为空"
  rowHeight: 44
=======
  placeholder: "Search clipboard"
  emptyText: history.length ? "Nothing matches" : "Clipboard history is empty"
  // 38 px rows, 2 px apart, lit one at a time (the pointer moves the
  // selection).
  rowHeight: 38
  rowGap: 2
  rowRadius: 8
  rowPadding: 10
  hoverSelects: true
>>>>>>> origin/main
  visibleRows: 9
  // Room for the image preview even when only a few entries match.
  minRows: 5
  items: rows
  onChosen: function(entry) { paste(entry, false) }
  onKeyFilter: function(event) {
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (event.modifiers & Qt.ControlModifier) { togglePin(selected); event.accepted = true }
      else if (event.modifiers & Qt.AltModifier) { open(selected); event.accepted = true }
      else if (event.modifiers & Qt.ShiftModifier) { paste(selected, true); event.accepted = true }
    } else if (event.key === Qt.Key_Delete && !(event.modifiers & Qt.ControlModifier)) {
      remove(selected); event.accepted = true
    } else if (event.key === Qt.Key_Space && (event.modifiers & Qt.ControlModifier)) {
      toggleMark(selected); event.accepted = true
    } else if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
      markAll(); event.accepted = true
    } else if (event.key === Qt.Key_D && (event.modifiers & Qt.ControlModifier)) {
      if (event.modifiers & Qt.ShiftModifier) clearAll(); else removeMarked()
      event.accepted = true
    } else if (event.key === Qt.Key_Escape && markedCount > 0) {
      // Ticks first, closing second: Esc must not throw away a selection.
      marked = ({})
      event.accepted = true
    }
  }

  readonly property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  property var history: []
  // A delete re-reads the file first and drops the entry by its stable key, so
  // a copy that landed since the last watch still survives the write.
  property var pendingRemoveKeys: []
  property bool pendingClear: false
  FileView {
    id: historyFile
    path: clipboard.host.home + "/.local/state/omarchy/clipboard-history.json"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: clipboard.historyLoaded(text())
    onLoadFailed: { clipboard.pendingRemoveKeys = []; clipboard.pendingClear = false; clipboard.history = [] }
    onFileChanged: reload()
  }
  function historyLoaded(raw) {
    var fresh = ClipboardHistory.parseHistory(raw).filter(function(entry) { return !clipboard.isSecret(entry) })
    if (pendingClear) {
      pendingClear = false
      history = []
      historyFile.setText("[]\n")
      return
    }
    if (pendingRemoveKeys.length) {
      var drop = {}
      for (var i = 0; i < pendingRemoveKeys.length; i++) drop[String(pendingRemoveKeys[i])] = true
      pendingRemoveKeys = []
      var next = fresh.filter(function(entry) { return drop[String(ClipboardHistory.entryKey(entry))] !== true })
      history = next
      if (next.length !== fresh.length) historyFile.setText(JSON.stringify(next, null, 2) + "\n")
      return
    }
    history = fresh
  }

  // Pinned entries live in their own file (never in island.json: writing that
  // one restarts quickshell), and paste uses the text itself rather than a
  // history index — so a pin keeps working even after Omarchy trims the
  // entry out of the shared history.
  property var pins: []
  FileView {
    id: pinFile
    path: clipboard.host.home + "/.local/state/omarchy/clipboard-pins.json"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: clipboard.pinsLoaded(text())
    onLoadFailed: clipboard.pins = []
    onFileChanged: reload()
  }
  function pinsLoaded(raw) { pins = ClipboardHistory.parseHistory(raw) }
  function keyOf(entry) { return ClipboardHistory.entryKey(entry) }
  readonly property var pinKeys: {
    var set = {}
    for (var i = 0; i < pins.length; i++) set[keyOf(pins[i])] = true
    return set
  }
  function togglePin(row) {
    if (!row) return
    var entry = entryOf(row)
    if (!entry) return
    var key = keyOf(entry)
    var rest = pins.filter(function(pinned) { return keyOf(pinned) !== key })
    var next = row.pinned ? rest : [entry].concat(rest)
    pins = next
    pinFile.setText(JSON.stringify(next, null, 2) + "\n")
  }

  // Multi-select, keyed by the entry's stable key (the same key pinning and
  // deleting use), so ticks survive search, paging and history churn.
  property var marked: ({})
  readonly property int markedCount: {
    var n = 0
    for (var i = 0; i < rows.length; i++) if (marked[String(rows[i].key)] === true) n++
    return n
  }
  function entryOf(row) { return row ? (row.pinned ? pins[row.pinIndex] : history[row.index]) : null }
  function rowKey(row) { var entry = entryOf(row); return entry ? keyOf(entry) : "" }
  function toggleMark(row) {
    var key = rowKey(row)
    if (!key) return
    var next = {}
    for (var k in marked) next[k] = marked[k]
    if (next[key] === true) delete next[key]
    else next[key] = true
    marked = next
  }
  function markAll() {
    if (rows.length && markedCount >= rows.length) { marked = ({}); return }
    var next = {}
    for (var k in marked) next[k] = marked[k]
    for (var i = 0; i < rows.length; i++) { var key = String(rows[i].key); if (key) next[key] = true }
    marked = next
  }
  function historyIndexOf(entry) {
    var key = keyOf(entry)
    for (var i = 0; i < history.length; i++) if (keyOf(history[i]) === key) return i
    return -1
  }
  function isSecret(entry) { return host.clipboard.isSecret(entry) }
  readonly property var rows: {
    var out = []
    for (var i = 0; i < pins.length && out.length < 50; i++) {
      var top = ClipboardHistory.displayRows([pins[i]], query, 1)
      if (!top.length) continue
      top[0].pinned = true
      top[0].key = keyOf(pins[i])
      top[0].pinIndex = i
      top[0].index = historyIndexOf(pins[i])
      out.push(top[0])
    }
    var hidden = pinKeys
    var rest = ClipboardHistory.displayRows(history, query, 50)
    for (var j = 0; j < rest.length && out.length < 50; j++) {
      var entry = history[rest[j].index]
      if (entry && hidden[keyOf(entry)] === true) continue
      rest[j].key = entry ? keyOf(entry) : ""
      out.push(rest[j])
    }
    return out
  }

  // Close first so the keyboard goes back to the previous app (withAppFocus
  // waits a beat for the surface to let go), then let Omarchy's commands
  // paste (or just copy) the entry.
  Process { id: runner }
  function run(argv) {
    // Pasting copies the entry again; that's not news for the Copied pill.
    host.clipboard.quietUntil = Date.now() + 2500
    host.withAppFocus(function() {
      runner.command = ["bash", "-c", 'exec "$@"', "--"].concat(argv)
      runner.startDetached()
    })
  }
  function paste(row, copyOnly) {
    if (!row) return
    var bin = omarchyPath + "/bin/"
    if (row.entryType === "image")
      run([bin + "omarchy-clipboard-paste-file"].concat(copyOnly ? ["--copy-only"] : []).concat([row.mime, row.path]))
    else if (row.index >= 0 && row.fullText)
      run([bin + "omarchy-clipboard-paste-text", copyOnly ? "--copy-only" : "--shift-insert", "--history-index", String(row.index)])
    else if (row.fullText)
      // A pin whose entry was trimmed out of the history: paste the text itself.
      run([bin + "omarchy-clipboard-paste-text", copyOnly ? "--copy-only" : "--shift-insert", row.fullText])
  }
  function open(row) {
    if (!row || row.index < 0) return
    run([omarchyPath + "/bin/omarchy-clipboard-open", "--history-index", String(row.index)])
  }
  // Writing the shared history file; Omarchy's plugin reloads it too.
  function remove(row) {
    if (!row) return
    if (row.pinned) { togglePin(row); return }
    var entry = history[row.index]
    if (!entry) return
    pendingRemoveKeys = [ClipboardHistory.entryKey(entry)]
    historyFile.reload(true)
  }
  // Ctrl+D: delete every ticked row — pinned ones are un-pinned, history rows
  // are dropped by key in one reload pass. With nothing ticked it falls back
  // to deleting the selected row, so the key never does nothing.
  function removeMarked() {
    var keys = []
    var unpins = []
    for (var i = 0; i < rows.length; i++) {
      var key = String(rows[i].key)
      if (!key || marked[key] !== true) continue
      if (rows[i].pinned) unpins.push(key); else keys.push(key)
    }
    if (!keys.length && !unpins.length) { remove(selected); return }
    marked = ({})
    if (unpins.length) {
      var rest = pins.filter(function(pinned) { return unpins.indexOf(String(keyOf(pinned))) === -1 })
      pins = rest
      pinFile.setText(JSON.stringify(rest, null, 2) + "\n")
    }
    if (keys.length) {
      host.clipboard.quietUntil = Date.now() + 1500
      pendingRemoveKeys = keys
      historyFile.reload(true)
    }
  }
  // Ctrl+Shift+D twice: the first press only arms the promise, and the grace
  // timer disarms it again. Pins are never cleared.
  property bool confirmClear: false
  Timer {
    id: clearGrace
    interval: 4000
    onTriggered: clipboard.confirmClear = false
  }
  function clearAll() {
    if (!confirmClear) {
      confirmClear = true
      clearGrace.restart()
      return
    }
    confirmClear = false
    clearGrace.stop()
    marked = ({})
    host.clipboard.quietUntil = Date.now() + 2500
    pendingClear = true
    historyFile.reload(true)
  }

  // A colour from text that is only a hex code (#rgb, #rgba, #rrggbb,
  // #rrggbbaa, alpha last as in CSS), or null.
  function hexColour(text) {
    var m = /^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.exec(text)
    if (!m) return null
    var h = m[1]
    if (h.length <= 4) h = h.replace(/./g, "$&$&")
    var channel = function(i) { return parseInt(h.substr(i * 2, 2), 16) / 255 }
    return Qt.rgba(channel(0), channel(1), channel(2), h.length === 8 ? channel(3) : 1)
  }

  // Preview pane: the selected picture, rounded, at its own proportions.
  sideWidth: 280
  // Only pictures get the pane; text rows already show their content.
  sideVisible: !!(selected && selected.previewImage)
  side: Component {
    Item {
      id: preview
      property var entry: ({})
      readonly property bool isImage: !!entry.previewImage
      readonly property string body: String(entry.fullText || entry.previewText || "").trim()

      Item {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        // The picture in a card at the top of the pane, fitted at its own
        // aspect ratio, with the entry's name under it.
        Rectangle {
          id: previewCard
          readonly property real ratio: previewImage.implicitHeight > 0 ? previewImage.implicitWidth / previewImage.implicitHeight : 1
          readonly property real inner: width - 16
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: Math.min(inner / ratio, parent.height - 50) + 16 + 26
          radius: clipboard.host.theme.radii.card
          color: clipboard.host.theme.card
          border.width: 1
          border.color: clipboard.host.theme.hairline
          visible: preview.isImage && previewImage.status === Image.Ready
          ClippingRectangle {
            anchors.top: parent.top
            anchors.topMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.min(previewCard.inner / previewCard.ratio, previewCard.parent.height - 50)
            width: height * previewCard.ratio
            radius: 10
            color: "transparent"
            Image {
              id: previewImage
              anchors.fill: parent
              source: preview.isImage ? "file://" + preview.entry.previewImage : ""
              sourceSize.width: 640
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              smooth: true
            }
          }
          Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 10
            anchors.bottomMargin: 8
            horizontalAlignment: Text.AlignHCenter
            text: String(preview.entry.previewText || "").trim()
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: clipboard.host.theme.secondary
            font.family: clipboard.host.theme.textFontFamily
            font.letterSpacing: clipboard.host.theme.tracking(clipboard.host.theme.textFontFamily, clipboard.host.theme.size.subheadline)
            font.pixelSize: clipboard.host.theme.size.subheadline
          }
        }
        Text {
          anchors.centerIn: parent
          visible: preview.isImage && previewImage.status === Image.Error
          text: "图片不可用"
          color: clipboard.host.theme.muted
          font.family: clipboard.host.theme.textFontFamily
          font.letterSpacing: clipboard.host.theme.tracking(clipboard.host.theme.textFontFamily, clipboard.host.theme.size.callout)
          font.pixelSize: clipboard.host.theme.size.callout
        }
        Text {
          anchors.fill: parent
          visible: !preview.isImage
          text: preview.body
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          elide: Text.ElideRight
          clip: true
          color: clipboard.host.theme.text
          font.family: clipboard.host.theme.textFontFamily
          font.letterSpacing: clipboard.host.theme.tracking(clipboard.host.theme.textFontFamily, clipboard.host.theme.size.title3)
          font.pixelSize: clipboard.host.theme.size.title3
          lineHeight: 1.3
        }
      }
    }
  }

  row: Component {
    Item {
      id: clipRow
      property var entry: ({})
      property bool selected: false
      readonly property bool hasPreview: !!entry.previewImage
      readonly property string body: String(entry.fullText || "").trim()
      // A copied hex colour shows as its swatch; a link and plain text get
      // their own glyphs, so the list reads by kind at a glance.
      readonly property var swatch: clipboard.hexColour(body)
      readonly property bool isLink: entry.entryType === "text" && /^(https?:\/\/|www\.)\S+$/i.test(body)
      readonly property bool marked: clipboard.marked[String(entry.key)] === true

      // Image thumbnail, colour swatch, or a glyph for the entry's kind.
      Item {
        id: badge
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 24
        ClippingRectangle {
          anchors.fill: parent
          radius: 6
          color: "transparent"
          visible: clipRow.hasPreview && thumb.status === Image.Ready
          Image {
            id: thumb
            anchors.fill: parent
            source: clipRow.hasPreview ? "file://" + clipRow.entry.previewImage : ""
            sourceSize.width: 48
            sourceSize.height: 48
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
          }
        }
        Rectangle {
          anchors.centerIn: parent
          width: 18; height: 18
          radius: clipboard.host.theme.radii.small
          visible: clipRow.swatch !== null
          color: clipRow.swatch || "transparent"
          border.width: 1
          border.color: clipboard.host.theme.fill("strong")
        }
        Text {
          anchors.centerIn: parent
          visible: !(clipRow.hasPreview && thumb.status === Image.Ready) && clipRow.swatch === null
          text: clipRow.entry.entryType === "image" ? "󰋩" : clipRow.entry.entryType === "file" ? "󰈔" : clipRow.isLink ? "󰌷" : "󰦨"
          color: clipboard.host.theme.tertiary
          font.family: clipboard.host.theme.fontFamily
          font.pixelSize: clipboard.host.theme.px(15)
        }
      }
<<<<<<< HEAD
      // Right-hand marks: pinned, ticked. With neither visible the Row is
      // zero-wide and the text still spans the whole row.
      Row {
        id: pinMark
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        visible: clipRow.entry.pinned === true || clipRow.marked
        Text {
          visible: clipRow.marked
          text: "已选"
          textFormat: Text.PlainText
          color: clipRow.selected ? clipboard.host.theme.accentText : clipboard.host.theme.urgent
          font.family: clipboard.host.theme.textFontFamily
          font.pixelSize: clipboard.host.theme.px(11)
        }
        Text {
          visible: clipRow.entry.pinned === true
          // Plain words beat a glyph the icon font might not carry.
          text: "置顶"
          textFormat: Text.PlainText
          color: clipRow.selected ? clipboard.host.theme.accentText : clipboard.host.theme.accent
          font.family: clipboard.host.theme.textFontFamily
          font.pixelSize: clipboard.host.theme.px(11)
        }
      }
      Text {
        anchors.left: badge.right
        anchors.leftMargin: 12
        anchors.right: pinMark.left
        anchors.rightMargin: pinMark.visible ? 8 : 0
=======
      // One line: line breaks and tabs read as spaces, and a long entry ends
      // in an ellipsis.
      Text {
        anchors.left: badge.right
        anchors.leftMargin: 12
        anchors.right: pasteHint.visible ? pasteHint.left : parent.right
        anchors.rightMargin: pasteHint.visible ? 12 : 0
>>>>>>> origin/main
        anchors.verticalCenter: parent.verticalCenter
        text: String(clipRow.entry.previewText || "").replace(/\s+/g, " ").trim()
        textFormat: Text.PlainText
        elide: Text.ElideRight
        maximumLineCount: 1
        color: clipboard.host.theme.text
        font.family: clipboard.host.theme.textFontFamily
        font.letterSpacing: clipboard.host.theme.tracking(clipboard.host.theme.textFontFamily, clipboard.host.theme.px(14))
        font.pixelSize: clipboard.host.theme.px(14)
      }
      // What Enter does, on the selected row only.
      KeyHint {
        id: pasteHint
        visible: clipRow.selected
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        theme: clipboard.host.theme
        label: "Paste"
      }
    }
  }
}
