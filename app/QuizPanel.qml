import QtQuick
import QtQuick.Controls
import "../Quiz.js" as Quiz
import "../Workspace.js" as Workspace

// Quiz me (the page's ⋯ menu, Ctrl+Shift+Q): the flashcards on a page and the
// pages inside it (Quiz.js), a card at a time. Space shows the answer; 1 (or
// ←) you missed it, 2 (or →) you got it. A card you miss comes back later in
// the round, and first next time; how you did is kept in Pages/quiz.json.
Popup {
  id: panel

  property var theme: null
  property var workspace: null
  // The view (DocView): asking your agent for flashcards.
  property var view: null
  property var speaker: null

  property string pageId: ""
  property string title: ""
  // "loading", "empty", "card", "done".
  property string phase: "loading"
  property var cards: []
  property var stats: ({})
  property var queue: []
  property int at: 0
  property bool revealed: false
  // This round: the cards asked, and those right the first time.
  property int asked: 0
  property int right: 0
  property var missed: []
  property var firstTry: ({})
  // The folder it was opened for (another profile opened since: nothing kept).
  property string folder: ""

  readonly property var card: phase === "card" && at < queue.length ? queue[at] : null
  readonly property var counts: Quiz.summary(cards, stats, new Date())
  readonly property string statsPath: folder ? folder + "/quiz.json" : ""

  anchors.centerIn: Overlay.overlay
  width: Math.min(780, (parent ? parent.width : 780) - 64)
  height: Math.min(600, (parent ? parent.height : 600) - 48)
  modal: true
  focus: true
  padding: 0
  closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
  Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, panel.theme && panel.theme.dark ? 0.5 : 0.3) }
  enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
  exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 90 } }
  onClosed: { if (speaker && speaker.reading) speaker.stop(); saveNow() }

  function openFor(id) {
    if (!workspace || !workspace.index.pages[id]) return
    pageId = id
    title = workspace.index.pages[id].title || "Untitled"
    folder = workspace.folder
    phase = "loading"
    cards = []
    queue = []
    open()
    keys.forceActiveFocus()
    var ids = Quiz.pageIds(workspace.index, id)
    var gen = workspace.generation
    var pending = 2
    var read = []
    function both() {
      if (--pending > 0 || gen !== panel.workspace.generation) return
      var byId = {}
      read.forEach(function(p) { byId[p.id] = p })
      panel.cards = Quiz.cardsOfPages(ids.map(function(i) { return byId[i] }).filter(function(p) { return p }))
      panel.newRound(null)
    }
    workspace.readPages(ids.slice(0, 400), function(pages) { read = pages; both() })
    workspace.files.readFiles([statsPath], function(got) {
      var raw = null
      try { raw = got[panel.statsPath] ? JSON.parse(got[panel.statsPath]) : null } catch (e) { raw = null }
      panel.stats = Quiz.cleanStats(raw)
      both()
    })
  }

  // A round: these cards (the ones missed, to go again), else those due.
  function newRound(only) {
    if (!cards.length) { phase = "empty"; return }
    queue = only && only.length ? only.slice() : Quiz.round(cards, stats, new Date(), Quiz.SESSION)
    at = 0
    asked = queue.length
    right = 0
    missed = []
    firstTry = ({})
    revealed = false
    phase = "card"
    keys.forceActiveFocus()
  }

  function reveal() { if (phase === "card" && !revealed) revealed = true }

  function mark(gotIt) {
    var c = card
    if (!c || !revealed) return
    if (speaker && speaker.reading) speaker.stop()
    var first = !Object.prototype.hasOwnProperty.call(firstTry, c.key)
    if (first) {
      var f = {}
      for (var k in firstTry) f[k] = firstTry[k]
      f[c.key] = gotIt
      firstTry = f
      if (gotIt) right++
      else missed = missed.concat([c])
      var s = {}
      for (var k2 in stats) s[k2] = stats[k2]
      s[c.key] = Quiz.grade(stats[c.key], gotIt, new Date())
      stats = s
      saver.restart()
    }
    var q = queue.slice()
    // Missed: back in the round, a few cards on.
    if (!gotIt) q.splice(Math.min(q.length, at + 4), 0, c)
    queue = q
    revealed = false
    if (at + 1 >= queue.length) phase = "done"
    else at++
  }

  function readCard() {
    if (!speaker || !card) return
    speaker.toggle(revealed ? card.q + ".\n\n" + card.a : card.q)
  }

  Timer { id: saver; interval: 700; onTriggered: panel.saveNow() }
  function saveNow() {
    saver.stop()
    if (!workspace || !statsPath || workspace.folder !== folder || !cards.length) return
    workspace.write(statsPath, JSON.stringify(stats) + "\n")
  }

  // The keys, wherever focus is in the card.
  Item {
    id: keys
    focus: true
    Keys.onPressed: function(e) {
      if (panel.phase === "card") {
        if (!panel.revealed && (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { panel.reveal(); e.accepted = true }
        else if (panel.revealed && (e.key === Qt.Key_1 || e.key === Qt.Key_Left || e.key === Qt.Key_J)) { panel.mark(false); e.accepted = true }
        else if (panel.revealed && (e.key === Qt.Key_2 || e.key === Qt.Key_Right || e.key === Qt.Key_K || e.key === Qt.Key_Space)) { panel.mark(true); e.accepted = true }
        else if (e.key === Qt.Key_R) { panel.readCard(); e.accepted = true }
      } else if (panel.phase === "done" && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) {
        panel.newRound(panel.missed.length ? panel.missed : null); e.accepted = true
      }
    }
  }

  background: Rectangle {
    color: panel.theme.background
    radius: 16
    border.width: 1
    border.color: panel.theme.line
  }

  contentItem: Item {
    // ---- the top: what's quizzed, how far, the score ----
    Item {
      id: head
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
      height: 34
      Icon { id: headIcon; theme: panel.theme; text: panel.theme.icons.school; size: 20; color: panel.theme.accent; anchors.verticalCenter: parent.verticalCenter }
      Text {
        anchors { left: headIcon.right; leftMargin: 10; right: headRight.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: "Quiz: " + panel.title
        font.family: panel.theme.uiFont
        font.pixelSize: 17
        font.weight: Font.DemiBold
        color: panel.theme.text
      }
      Row {
        id: headRight
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Text {
          visible: panel.phase === "card"
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Card " + Math.min(panel.at + 1, panel.queue.length) + " of " + panel.queue.length + "   ✓ " + panel.right
          font.family: panel.theme.uiFont
          font.pixelSize: 13
          color: panel.theme.muted
        }
        IconButton { objectName: "quizClose"; theme: panel.theme; icon: panel.theme.icons.close; size: 30; iconSize: 15; tip: "Close  Esc"; onClicked: panel.close() }
      }
    }
    Rectangle {
      id: track
      anchors { left: parent.left; right: parent.right; top: head.bottom; leftMargin: 20; rightMargin: 20; topMargin: 10 }
      height: 4
      radius: 2
      color: panel.theme.line
      Rectangle {
        height: parent.height
        radius: 2
        color: panel.theme.accent
        width: panel.queue.length ? parent.width * Math.min(1, (panel.phase === "done" ? panel.queue.length : panel.at) / panel.queue.length) : 0
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      }
    }

    // ---- a card ----
    Rectangle {
      id: cardBox
      visible: panel.phase === "card"
      anchors { left: parent.left; right: parent.right; top: track.bottom; bottom: buttons.top; margins: 20 }
      radius: 14
      color: panel.theme.surface
      border.width: 1
      border.color: panel.theme.line
      Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 24
        contentHeight: cardCol.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
          id: cardCol
          width: flick.width
          spacing: 16
          Text {
            width: parent.width
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: panel.card ? (panel.card.kind === "term" ? "What does this mean?" : "Question") + "  ·  " + panel.card.title : ""
            font.family: panel.theme.uiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: panel.theme.faint
          }
          Text {
            objectName: "quizQuestion"
            width: parent.width
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: panel.card ? panel.card.q : ""
            font.family: panel.theme.uiFont
            font.pixelSize: panel.card && panel.card.q.length > 160 ? 18 : 23
            font.weight: Font.DemiBold
            color: panel.theme.text
          }
          Rectangle { visible: panel.revealed; width: parent.width; height: 1; color: panel.theme.line }
          Text {
            objectName: "quizAnswer"
            visible: panel.revealed
            width: parent.width
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: panel.card ? panel.card.a : ""
            font.family: panel.theme.uiFont
            font.pixelSize: 16
            lineHeight: 1.25
            color: panel.theme.text
          }
        }
      }
    }

    // ---- the end of a round ----
    Column {
      visible: panel.phase === "done"
      anchors.centerIn: parent
      width: Math.min(parent.width - 80, 520)
      spacing: 12
      Text {
        objectName: "quizScore"
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: panel.right + " / " + panel.asked
        font.family: panel.theme.uiFont
        font.pixelSize: 54
        font.weight: Font.Bold
        color: panel.right === panel.asked ? panel.theme.accent : panel.theme.text
      }
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: Quiz.verdict(panel.right, panel.asked)
        font.family: panel.theme.uiFont
        font.pixelSize: 16
        color: panel.theme.text
      }
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: panel.counts.total + " cards here  ·  " + panel.counts.known + " you know well  ·  " + panel.counts.due + " due now"
        font.family: panel.theme.uiFont
        font.pixelSize: 13
        color: panel.theme.muted
      }
    }

    // ---- nothing to quiz yet ----
    Column {
      visible: panel.phase === "empty" || panel.phase === "loading"
      anchors.centerIn: parent
      width: Math.min(parent.width - 80, 480)
      spacing: 12
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: panel.phase === "loading" ? "Finding your flashcards…" : "No flashcards here yet"
        font.family: panel.theme.uiFont
        font.pixelSize: 19
        font.weight: Font.DemiBold
        color: panel.theme.text
      }
      Text {
        visible: panel.phase === "empty"
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: "Quiz me asks the toggles on this page and the pages inside it (the question on the line, the answer folded inside), and the rows of a glossary table. Your agent can write them: Ctrl+J, then ❓ Flashcards."
        font.family: panel.theme.uiFont
        font.pixelSize: 14
        color: panel.theme.muted
      }
    }

    // ---- the buttons ----
    Item {
      id: buttons
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 }
      height: 40
      IconButton {
        objectName: "quizRead"
        visible: panel.phase === "card" && panel.speaker !== null && panel.speaker.usable
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        theme: panel.theme
        icon: panel.theme.icons.volume
        checked: panel.speaker !== null && panel.speaker.reading
        tip: panel.speaker && panel.speaker.reading ? "Stop reading  R" : "Read it aloud  R"
        size: 34
        iconSize: 17
        onClicked: panel.readCard()
      }
      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        TextButton {
          objectName: "quizShow"
          visible: panel.phase === "card" && !panel.revealed
          theme: panel.theme; primary: true
          text: "Show answer   Space"
          onClicked: panel.reveal()
        }
        TextButton {
          objectName: "quizMissed"
          visible: panel.phase === "card" && panel.revealed
          theme: panel.theme
          text: "✗  Missed it   1"
          onClicked: panel.mark(false)
        }
        TextButton {
          objectName: "quizGotIt"
          visible: panel.phase === "card" && panel.revealed
          theme: panel.theme; primary: true
          text: "✓  Got it   2"
          onClicked: panel.mark(true)
        }
        TextButton {
          objectName: "quizAgain"
          visible: panel.phase === "done" && panel.missed.length > 0
          theme: panel.theme; primary: true
          text: "Go again on the " + panel.missed.length + " I missed   ⏎"
          onClicked: panel.newRound(panel.missed)
        }
        TextButton {
          objectName: "quizNew"
          visible: panel.phase === "done"
          theme: panel.theme; primary: panel.missed.length === 0
          text: "New round"
          onClicked: panel.newRound(null)
        }
        TextButton {
          objectName: "quizMake"
          visible: panel.phase === "empty"
          theme: panel.theme; primary: true
          text: "❓ Make flashcards with my agent"
          onClicked: { panel.close(); if (panel.view) panel.view.openAgent("page") }
        }
        TextButton {
          visible: panel.phase === "done" || panel.phase === "empty"
          theme: panel.theme
          text: "Close"
          onClicked: panel.close()
        }
      }
    }
  }
}
