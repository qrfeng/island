import QtQuick
<<<<<<< HEAD
=======
import Quickshell
>>>>>>> origin/main
import Quickshell.Io
import ".."
import "google/tones.js" as Tones

<<<<<<< HEAD
// Ask AI: text typed in the launcher can be sent to Pi (the Ask row, see
// launcherRow), answered Siri-style in the island (see AnswerView) through the
// command-line tool you're signed in to.
//
// A question opens a conversation: under its answer, a field to keep asking,
// and a follow-up goes through the same session, so the tool knows what it
// just answered. Asking from the launcher starts a fresh conversation.
//
// The island makes a copy of the view for every screen, but this root is made
// once while the addon is on, so the conversation, the prompt and the
// command-line run live here: one question is one run, whatever the number of
// screens showing its answer.
=======
// Ask: text typed in the launcher is searched on Google, and the search's AI
// Overview shown in the island (the default; see search/overview.py), or sent
// to Claude, Codex, or Gemini through the command-line tool you're signed in
// to (the Ask row, see launcherRow), answered Siri-style (see AnswerView).
>>>>>>> origin/main
Addon {
  id: askAddon
  // The width/padding/radius here are the shape the island uses before the
  // view exists (its Loader is only made when the view first opens), so they
  // match AnswerView's first frame: `compact` while it thinks, before any turn.
  views: [{ name: "answer", width: 280, padding: 14, radius: 44, component: answerView }]
  launcherHint: "问 AI"

  Component {
    id: answerView
    AnswerView { host: askAddon.host; ask: askAddon; active: askAddon.host.view === "answer" }
  }

  // Only Pi. This install has neither Claude Code nor Codex, and offering a
  // tool that isn't installed ends in "command not found" anyway. To bring one
  // back: add it here, add its branch back to runCommand, and put its choice
  // into the Ask With option again (see addons/Addons.qml).
  readonly property var providers: ({
<<<<<<< HEAD
    pi: { name: "Pi", cli: "pi", glyph: "\u03c0", tile: "#3b3a44", ink: "#ffffff" }
  })
  readonly property var provider: providers[addon.option("with")] || providers.pi

  // ---------- reaching the internet ----------

  // Search the web (Settings > Addons > Ask AI): with it on, Pi keeps its own
  // tools off and takes along only the two that look things up, so an answer
  // can read the internet and still can't touch the desktop. Pi's installed
  // packages stay unloaded and the one that provides those tools is named,
  // which keeps a launcher question from reaching any other extension.
  readonly property bool web: addon.option("web") !== false
  readonly property var webTools: ({ web_search: "正在搜索网络…", fetch_content: "正在读取网页…", source_check: "正在核对来源…" })
  // What the pill says while it is out fetching.
  property string working: ""

  // ---------- the conversation ----------

  // The turns answered before the one on screen, each { q, a, failed }.
  property var turns: []
  // The turn on screen: its question, and the answer as it streams in.
  property string question: ""
  property string text: ""
  property string error: ""
  property bool busy: false
  // The session these turns run in, which is what lets a follow-up ask about
  // an answer above it: an id of ours, so every turn of one conversation lands
  // in the same session file.
  property string sessionId: ""

  // ---------- whose answer is on screen ----------

  // One number per question. A run carries the number it was started under,
  // and `stopRun` moves the number past it before tearing that run down, so a
  // superseded run — stopped by Esc, or replaced by a question asked mid-answer
  // — can no longer speak for the turn on screen. Without this, the exit of a
  // run killed mid-answer landed as "没有返回回答" on the fresh question
  // that took its place.
  property int generation: 0
  // The run of the question on screen, or null. One Process object per question
  // rather than one reused Process: an object that's gone has no handlers left
  // to fire.
  property var run: null

  // Pi lists the sessions it's told to reuse among your own work, where a
  // desktop question would turn up in its resume picker; give it a folder of
  // the island's instead.
  readonly property string sessionFolder: host.home + "/.local/state/omarchy/island-ask"

  function newSessionId() {
    var hex = "0123456789abcdef", id = ""
    for (var i = 0; i < 36; i++)
      id += (i === 8 || i === 13 || i === 18 || i === 23) ? "-"
        : (i === 14 ? "4" : hex.charAt(Math.floor(Math.random() * 16)))
    return id
  }

  // The launcher's Ask row and `omarchy-shell ... ask`: always a new
  // conversation.
  function ask(what) { submit(what, true) }
  // AnswerView's field: the same session, so it remembers the answers above.
  // Nothing to continue while a turn is still out: its view of the
  // conversation would be missing the answer being written, so a second
  // question here would be dropped mid-answer.
  function followUp(what) { if (!busy) submit(what, false) }

  function submit(what, fresh) {
    what = String(what || "").trim()
    if (!what) return
    stopRun()
    // Fold the answer that was on screen into the turns above the new one.
    if (question !== "")
      turns = turns.concat([{ q: question, a: error !== "" ? error : text, failed: error !== "" }])
    if (fresh) {
      turns = []
      sessionId = newSessionId()
    }
    question = what
    text = ""
    error = ""
    working = ""
    busy = true
=======
    // The coloured G, on no tile.
    google: { name: "Google", cli: "google", glyph: "", icon: Qt.resolvedUrl("../../assets/google-g.svg"), tile: "transparent", ink: "#4285f4" },
    claude: { name: "Claude", cli: "claude", glyph: "", tile: "#d97757", ink: "#ffffff" },
    codex: { name: "Codex", cli: "codex", glyph: "", tile: "#f2f2f2", ink: "#000000" },
    gemini: { name: "Gemini", cli: "agy", glyph: "✦", tile: "#1a73e8", ink: "#ffffff" }
  })
  // Google's answers are read in WebKitGTK (see search/overview.py). Without
  // it, Ask switches to Claude for good (kept even if WebKit turns up later:
  // only installing it from the settings switches back), and the settings
  // offer to install it (see installWebkit).
  property bool webkitReady: true
  Process {
    id: webkitCheck
    running: true
    command: ["python3", "-c", "import gi; gi.require_version('WebKit2', '4.1'); from gi.repository import WebKit2"]
    onExited: function(code) {
      askAddon.webkitReady = code === 0
      if (!askAddon.webkitReady && askAddon.chosen === askAddon.providers.google)
        askAddon.host.addons.setOption("ask", "with", "claude")
      // Installed from the settings: back to Google.
      if (askAddon.webkitReady && askAddon.installing) {
        askAddon.installing = false
        askAddon.host.addons.setOption("ask", "with", "google")
      }
    }
  }
  // "Install WebKit": its packages installed in a terminal the user sees
  // (sudo asks for the password there; see the host's runInTerminal), the
  // island closed out of its way; checked for every few seconds meanwhile,
  // for 15 minutes at most.
  property bool installing: false
  // Looked for again (an answer found it gone: see AnswerView's needsWebkit).
  function recheckWebkit() { if (!webkitCheck.running) webkitCheck.running = true }
  function installWebkit() {
    if (installing) return
    installing = true
    installStarted = Date.now()
    host.runInTerminal("if command -v omarchy-pkg-add >/dev/null; then omarchy-pkg-add webkit2gtk-4.1 python-gobject; "
      + "else sudo pacman -S --needed webkit2gtk-4.1 python-gobject; fi")
    host.view = "rest"
  }
  property real installStarted: 0
  Timer {
    running: askAddon.installing
    interval: 3000
    repeat: true
    onTriggered: {
      if (Date.now() - askAddon.installStarted > 15 * 60000) askAddon.installing = false
      else askAddon.recheckWebkit()
    }
  }
  readonly property var chosen: providers[addon.option("with")] || providers.google
  readonly property var provider: chosen === providers.google && !webkitReady ? providers.claude : chosen
  // Reads a search's AI Overview off Google in a hidden web view.
  readonly property string overviewScript: String(Qt.resolvedUrl("search/overview.py")).replace(/^file:\/\//, "")
  // Opens a link in the default browser: its open window, or the first empty workspace.
  readonly property string openScript: String(Qt.resolvedUrl("search/open.py")).replace(/^file:\/\//, "")
  readonly property string geminiModel: addon.option("geminiModel") || "gemini-3.8-flash-low"
  readonly property string claudeModel: addon.option("claudeModel") || "haiku"
  readonly property string codexModel: addon.option("codexModel") || "gpt-5.6-terra"

  // Google accounts signed in to the island's search profile (see
  // search/overview.py --accounts): [{ index, name, email, photo }], read
  // from the accounts.json the script keeps. The one searches go as is
  // picked in the answer's account menu (its index, Google's authuser).
  readonly property string profileDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/island/search-webkit"
  property var accounts: []
  // Accounts with a session (Google also lists ones it remembers whose
  // session ended: shown to sign in again).
  readonly property var signedInAccounts: accounts.filter(function(a) { return a.signedIn !== false })
  readonly property bool signedIn: signedInAccounts.length > 0
  // Kept by its email (Google renumbers its accounts as they sign in and
  // out: an index would come to mean another one); a number, as earlier
  // versions kept it, still read as its index.
  readonly property var account: {
    var picked = String(addon.option("googleAccount") || "")
    var byEmail = signedInAccounts.filter(function(a) { return a.email === picked })[0]
    var byIndex = /^\d+$/.test(picked) ? signedInAccounts.filter(function(a) { return a.index === Number(picked) })[0] : null
    return byEmail || byIndex || signedInAccounts[0] || null
  }
  FileView {
    path: askAddon.profileDir + "/accounts.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { askAddon.accounts = JSON.parse(text()).accounts || [] } catch (e) { askAddon.accounts = [] }
    }
    onLoadFailed: askAddon.accounts = []
  }
  // Signing in (the first account, or one more), out (all), or refreshing the
  // list: one at a time; each rewrites accounts.json.
  Process {
    id: accountJob
    stdout: StdioCollector { id: accountOutput; waitForEnd: true }
    // Its callback gets what the script printed.
    onExited: if (askAddon.afterAccountJob) { var then = askAddon.afterAccountJob; askAddon.afterAccountJob = null; then(String(accountOutput.text || "")) }
  }
  property var afterAccountJob: null
  readonly property bool accountBusy: accountJob.running
  function runAccountJob(args, then) {
    if (accountJob.running) return
    afterAccountJob = then || null
    accountJob.command = ["python3", overviewScript].concat(args)
    accountJob.running = true
  }
  // Google's window opens on its own workspace, so the island steps out of
  // the way; once signed in, the answer comes back, searched again.
  function signIn() {
    host.view = "rest"
    runAccountJob(signedIn ? ["--add-account"] : ["--signin", question || "google"], reopenSignedIn)
  }
  // A remembered account whose session ended: its sign-in, its email in.
  function signInAs(email) {
    host.view = "rest"
    runAccountJob(["--add-account", email], reopenSignedIn)
  }
  // The answer to the last question, searched anew.
  function reopen() { if (question) search() }
  // A sign-in's end: signed in (not just a window closed), the answer
  // searched again.
  function reopenSignedIn(out) { if (/"signed-in"/.test(out)) reopen() }
  // Google signs out only all accounts at once.
  function signOut() { host.addons.setOption("ask", "googleAccount", ""); runAccountJob(["--signout"]) }
  function switchAccount(email) { host.addons.setOption("ask", "googleAccount", email) }
  // One account off the island, at once (several in a row are taken in
  // turn); signing in to it again brings it back. See overview.py --remove.
  function removeAccount(email) {
    accounts = accounts.filter(function(a) { return a.email !== email })
    removals = removals.concat([email])
    if (!removeJob.running) removeNext()
  }
  property var removals: []
  function removeNext() {
    if (!removals.length) return
    removeJob.command = ["python3", overviewScript, "--remove", removals[0]]
    removals = removals.slice(1)
    removeJob.running = true
  }
  Process { id: removeJob; onExited: askAddon.removeNext() }

  // The settings: "Install WebKit", without it (the accounts are the
  // answer's: see google/AccountButton).
  function optionShown(key) { return key === "webkit" ? !webkitReady : true }
  function buttonLabel(key) { return key === "webkit" ? (installing ? "Installing…" : "Install WebKit") : "" }
  function buttonPressed(key) { if (key === "webkit") installWebkit() }
  // Google picked in "Ask with": applied only once WebKit's there.
  function optionBlocked(key, value) { return key === "with" && value === "google" && !webkitReady ? "Install WebKit first" : "" }

  property string question: ""
  // The pictures asked about with it (pasted into the search; Google only).
  property var questionImages: []
  function ask(text) {
    text = String(text || "").trim()
    // (Pictures alone are a question too.)
    if (!text && !(host.searchImages || []).length) return
    question = text
    questionImages = (host.searchImages || []).slice()
    host.searchImages = []
    search()
  }

  // The answer opens as it's asked, the dots up while it comes (see
  // AnswerView). Closed while it's coming (Esc, a click outside), it goes
  // to the background: the island back at rest, ringed in Google's colours
  // (see Addon's `halo`, IslandHalo), the answer waiting there, coming or
  // in, to be opened (a click on the clock, or the island's `answer`
  // keybinding), for `keptFor` at most. Closed once it's in, it goes; sent
  // there by the keybinding, it stays, in or not.
  signal searchRequested()
  // The `answer` keybinding, the answer open: to the background (see
  // Island.qml).
  signal backgroundRequested()
  // Google's hub (see AnswerView's hub): the `answer` keybinding with
  // nothing under way.
  signal hubRequested()
  // Asking Google (the hub, pictures, conversations are its own).
  readonly property bool google: provider && provider.cli === "google"
  // Pictures pasted into the launcher's search go with the question: only
  // to Google (see SearchField's takesImages).
  readonly property bool takesPictures: google
  function openHub() {
    hubRequested()
    host.view = "answer"
  }
  // The `answer` keybinding (see Island.qml): the answer shown, to the
  // background (never closed by it: the hub, empty, just closes); one in
  // the background, shown; none, Google's hub (a conversation to start).
  function toggleAnswer() {
    if (host.view === "answer") backgroundRequested()
    else if (answerState) host.view = "answer"
    else if (google) openHub()
  }
  // The answer's state (set by AnswerView): "working", "done", or "" (none).
  property string answerState: ""
  halo: host.view === "answer" ? "" : answerState
  haloTones: Tones.google
  function haloClicked() { host.view = "answer" }
  readonly property int keptFor: 30 * 60 * 1000
  function search() {
    searchRequested()
>>>>>>> origin/main
    host.view = "answer"
    startRun(what)
  }

  function startRun(what) {
    generation += 1
    var run = runComponent.createObject(askAddon, { gen: generation })
    askAddon.run = run
    run.command = runCommand(what)
    run.running = true
  }

  // Stop the run on screen: Esc, the view closing, or a new question taking its
  // place. Its object goes with it, so nothing it still has queued reaches the
  // conversation, and `busy` comes down here instead of waiting for an exit that
  // belongs to nobody.
  function stopRun() {
    busy = false
    working = ""
    var run = askAddon.run
    if (!run) return
    generation += 1
    askAddon.run = null
    run.running = false
    run.destroy()
  }

  // The command line for this turn. Pi streams its events as JSON with
  // `--mode json`; skills, prompt templates, themes, MCP and context files are
  // all off so asking a question stays cheap, and it gets an empty stdin: Pi
  // treats anything piped to it as part of the prompt and waits for the pipe to
  // close, and the Process keeps that pipe open, so without `< /dev/null` the
  // answer never arrives. With Search the web on, its own tools give way to the
  // two that look things up (see `web`).
  function runCommand(what) {
    var toolFlags = web
      ? '-e npm:pi-web-access --no-builtin-tools --tools web_search,fetch_content '
      : '--no-tools '
    return ["sh", "-c",
      'mkdir -p "$1"; exec pi -p --mode json --no-extensions --no-skills --no-prompt-templates '
      + '--no-themes --no-mcp --no-context-files --thinking off ' + toolFlags
      + '--session-dir "$1" --session-id "$2" --system-prompt "$3" "$4" < /dev/null',
      "sh", sessionFolder, sessionId, systemPrompt, what]
  }

  // What the model is told, plus facts about this install so answers about
  // the desktop are concrete instead of guesses: where things are
  // configured, the Omarchy commands for common jobs, and the live list of
  // key bindings (loaded once, like the Keybindings view does).
  readonly property string systemPrompt: "You answer questions typed into the search bar of Omarchy, "
    + "Answer in the same language the question is written in. "
    + "Be brief: give the direct answer first, then at most a few short sentences or a short list. "
    + "Reply in plain text like Siri: no Markdown, no bold, no headings, no code formatting; "
    + "write key combinations as Super+Alt+Space. For questions about this "
    + "desktop, prefer Omarchy's own tools and the facts below. Only name commands, menu entries, or "
    + "key bindings that appear below or that you are sure exist; if you are unsure, say so.\n\n"
    + "Facts about this install:\n"
    + "- Hyprland is configured in Lua in ~/.config/hypr/ (bindings.lua, hyprland.lua, input.lua, "
    + "monitors.lua, looknfeel.lua, autostart.lua). There is no hyprland.conf.\n"
    + "- Omarchy's own settings are in ~/.config/omarchy/.\n"
    + "- The Omarchy menu (Super+Alt+Space) has Style, Setup, Install, Remove, Update, and System sections.\n"
    + "- Theme: Omarchy menu > Style > Theme, or `omarchy-theme-set <name>` (`omarchy-theme-list` lists them).\n"
    + "- Wallpaper: Omarchy menu > Style > Background, `omarchy-theme-bg-next` for the next one, or "
    + "`omarchy-theme-bg-set <file>`. Extra wallpapers go in ~/.config/omarchy/backgrounds/<theme>/.\n"
    + "- Font: Omarchy menu > Style > Font, or `omarchy-font-set <name>`.\n"
    + "- Update everything: `omarchy-update` (Omarchy menu > Update).\n"
    + "- Packages: `omarchy-pkg-install` / `omarchy-pkg-remove`, or the Install and Remove menus. Web apps: `omarchy-webapp-install`.\n"
    + "- Restart the desktop shell: `omarchy-restart-shell`.\n"
    + (bindings ? "\nKey bindings (keys \u2192 action):\n" + bindings : "")
    + (web ? "\nYou can reach the internet with web_search and fetch_content. Use them only when the "
      + "answer needs something current or online; for anything you already know, answer at once "
      + "without them. When you do use them, make one short search query, or fetch one address that "
      + "returns little (a small JSON endpoint beats a web page). Never repeat page source: say the "
      + "answer in your own words, in plain text.\n" : "")

  property string bindings: ""
  Process {
    running: true
    command: ["bash", "-c", 'set -- --print; source "$(command -v omarchy-menu-keybindings)" >/dev/null; output_binding_records | cut -f1']
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: askAddon.bindings = String(text || "").split("\n")
        .map(function(line) { return line.replace(/\s{2,}/g, " ").trim() })
        .filter(function(line) { return line.indexOf("\u2192") > 0 })
        .join("\n")
    }
  }

  // Pi's own JSON events, from the run of the question on screen. Anything a
  // superseded run has still queued is dropped.
  function handle(gen, line) {
    if (gen !== generation) return
    var event
    try { event = JSON.parse(line) } catch (e) { return }
    if (event.type === "tool_execution_start") {
      // Out on the web: say so in the pill, which otherwise looks idle.
      working = String(webTools[String(event.toolName || "")] || "思考中…")
    } else if (event.type === "message_update" && event.assistantMessageEvent
        && event.assistantMessageEvent.type === "text_delta") {
      // Assistant text arrives in deltas and opens with a blank line.
      error = ""
      var chunk = String(event.assistantMessageEvent.delta || "")
      if (!text) chunk = chunk.replace(/^\s+/, "")
      text += chunk
    } else if (event.type === "turn_end") {
      // Pi closes a turn every time it stops to call a tool, so that is not
      // the answer arriving; `agent_end` is. (AnswerView counts on `busy` to
      // know when to hand the field back.)
    } else if (event.type === "agent_end" || event.type === "agent_settled") {
      settled()
    } else if (event.type === "error" || event.type === "turn.failed") {
      error = String((event.error && event.error.message) || event.message || "没能拿到回答")
      working = ""
      busy = false
    }
  }
  function settled() {
    working = ""
    busy = false
  }

  // One question's run of the command-line tool. `gen` is the question it was
  // started for (see `generation`); a run whose number is no longer the newest
  // answers to nobody.
  Component {
    id: runComponent
    Process {
      property int gen: 0
      workingDirectory: "/tmp"
      stdout: SplitParser {
        onRead: function(line) { askAddon.handle(gen, line) }
      }
      stderr: StdioCollector { id: runErr; waitForEnd: true }
      onExited: function(code) {
        askAddon.finishRun(gen, code, String(runErr.text || ""))
      }
    }
  }

  // The run ended. Only the newest one gets to say anything, and only while its
  // turn is still the one on screen: an answer you stopped, or that a newer
  // question replaced, leaves nothing behind.
  function finishRun(gen, code, notes) {
    if (gen !== generation || !busy) return
    working = ""
    busy = false
    if (text !== "" || error !== "") return
    // Pi says "Warning: No project session found ...; creating a new
    // session" on every first turn, so that is not what went wrong when
    // nothing came back.
    var lines = String(notes || "").trim().split("\n")
      .filter(function(line) { return !/^Warning: /.test(line.trim()) })
    error = code === 0 || !lines.length ? "没有返回回答" : lines[lines.length - 1]
  }

  // The Ask row: first when the text reads like a question.
  function launcherRow(text) {
    var pictures = (host.searchImages || []).length
    if (!text && !pictures) return null
    return {
<<<<<<< HEAD
      glyph: provider.glyph, tile: provider.tile, ink: provider.ink,
      label: "问 " + provider.name, detail: "“" + text + "”",
      first: looksLikeQuestion(text),
=======
      glyph: provider.glyph, icon: provider.icon || "", tile: provider.tile, ink: provider.ink,
      label: "Ask " + provider.name,
      detail: [text ? "“" + text + "”" : "", pictures ? pictures + (pictures > 1 ? " pictures" : " picture") : ""]
        .filter(function(part) { return part }).join("  ·  "),
      // First when it reads as a question, or with pictures pasted in.
      first: looksLikeQuestion(text) || pictures > 0,
>>>>>>> origin/main
      run: function() { askAddon.ask(text) }
    }
  }
  function looksLikeQuestion(text) {
    if (/\?$/.test(text)) return true
    var words = text.split(/\s+/)
    return words.length >= 3
      && /^(who|what|when|where|why|how|which|whose|can|could|should|would|is|are|was|were|do|does|did|will|explain|write|tell|give|summari[sz]e|translate|define|compare|help)$/i.test(words[0])
  }
}
