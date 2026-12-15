import QtQuick

// Read aloud (Ctrl+Shift+L, the speaker at the top of a page, Quiz me's R):
// bin/grab-notebook-speak reads it, offline: with Piper's natural voices when
// they're installed, else espeak-ng or speech-dispatcher. One thing at a
// time; again stops it.
Item {
  id: speaker

  // Store.qml (exec).
  property var files: null
  // readVoice ("" the default) and readSpeed (slower, normal, faster).
  property var settings: ({})
  property bool reading: false
  // "piper", "espeak", "spd" or "none", and Piper's voices, the default
  // first, once voices() has asked.
  property string engine: ""
  property var voices: []

  signal problem(string text)

  readonly property string tool: decodeURIComponent(Qt.resolvedUrl("../bin/grab-notebook-speak").toString().replace(/^file:\/\//, ""))
  readonly property bool usable: files !== null && typeof files.exec === "function"

  function loadVoices(done) {
    if (!usable) { if (done) done(); return }
    files.exec(["/usr/bin/bash", tool, "voices"], function(ok, out) {
      var lines = String(out || "").trim().split("\n")
      speaker.engine = ok ? String(lines.shift() || "").replace(/^engine:/, "") : "none"
      speaker.voices = ok ? lines.filter(function(l) { return /^[A-Za-z0-9_.-]+$/.test(l) }) : []
      if (done) done()
    }, { timeoutMs: 5000 })
  }

  // A voice's name as people say it: "en_GB-alba-medium" is "Alba (British)".
  function voiceLabel(name) {
    var m = /^([a-z]{2})_([A-Z]{2})-([^-]+)(?:-.*)?$/.exec(String(name || ""))
    if (!m) return String(name || "")
    var who = m[3].replace(/_/g, " ").replace(/\b\w/g, function(c) { return c.toUpperCase() })
    var where = { GB: "British", US: "American", AU: "Australian", IE: "Irish", IN: "Indian" }[m[2]] || m[2]
    return who + " (" + where + ")"
  }

  function speak(text) {
    var t = String(text || "").replace(/\u2028|\u2029/g, "\n").trim()
    if (!usable) return
    if (!t) { problem("There's nothing here to read"); return }
    files.exec(["/usr/bin/bash", tool, "start", String(settings.readVoice || ""), String(settings.readSpeed || "normal")], function(ok, out) {
      var said = String(out || "").trim().split("\n").pop()
      if (said === "started") { speaker.reading = true; poll.restart() }
      else if (said === "none") speaker.problem("Read aloud needs a voice: Piper (with a voice in ~/.local/share/piper-voices) or espeak-ng")
      else if (!ok) speaker.problem("It couldn't be read aloud")
    }, { input: t, keepChildren: true, timeoutMs: 15000, maxBytes: 4096 })
  }
  function stop() {
    reading = false
    poll.stop()
    if (usable) files.exec(["/usr/bin/bash", tool, "stop"], null, { timeoutMs: 5000 })
  }
  function toggle(text) { if (reading) stop(); else speak(text) }

  // Whether it's still reading (it ends by itself at the end).
  Timer {
    id: poll
    interval: 1200
    repeat: true
    onTriggered: speaker.files.exec(["/usr/bin/bash", speaker.tool, "status"], function(ok, out) {
      if (String(out || "").trim() !== "reading") { speaker.reading = false; poll.stop() }
    }, { timeoutMs: 4000 })
  }
}
