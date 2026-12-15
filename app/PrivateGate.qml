import QtQuick
import "../Private.js" as Private

// A private page's PIN (DocView): asked before the page is shown ("unlock"),
// or made the first time a page is made private ("create": twice, the same).
Rectangle {
  id: gate

  property var theme: null
  // "unlock" or "create".
  property string mode: "unlock"
  // The PIN as kept (Private.lockOf), to check against.
  property string lock: ""
  property string error: ""
  property int wrong: 0
  property double waitUntil: 0
  property double nowMs: Date.now()

  signal unlocked()
  signal created(string lock)
  signal canceled()

  color: theme.background

  function reset() {
    error = ""
    first.text = ""
    second.text = ""
    Qt.callLater(function() { first.focusField() })
  }

  function submit() {
    nowMs = Date.now()
    if (mode === "unlock") {
      if (nowMs < waitUntil) return
      if (Private.matches(lock, first.text)) { wrong = 0; error = ""; first.text = ""; unlocked(); return }
      wrong++
      first.text = ""
      if (wrong >= 5) { waitUntil = nowMs + 30000; wrong = 0; error = "Too many tries: wait 30 seconds"; waiter.start() }
      else error = "That's not your PIN"
      shake.restart()
      return
    }
    if (!Private.validPin(first.text)) { error = "A PIN is 4 to 12 digits"; shake.restart(); first.focusField(); return }
    if (second.text !== first.text) { error = second.text ? "The two don't match: type it again" : "Type it again underneath"; shake.restart(); second.focusField(); return }
    var made = Private.lockOf(first.text)
    first.text = ""
    second.text = ""
    error = ""
    created(made)
  }

  Timer { id: waiter; interval: 1000; repeat: true; onTriggered: { gate.nowMs = Date.now(); if (gate.nowMs >= gate.waitUntil) { stop(); gate.error = "" } } }

  // Clicks and wheels stop here: nothing of the page under it.
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(w) { w.accepted = true } }

  Column {
    id: box
    anchors.centerIn: parent
    width: Math.min(380, gate.width - 48)
    spacing: 14

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 64; height: 64; radius: 32
      color: gate.theme.accentSoft
      Icon { anchors.centerIn: parent; theme: gate.theme; text: gate.theme.icons.lock; size: 28; color: gate.theme.accent }
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: gate.mode === "unlock" ? "This page is private" : "Choose a PIN for private pages"
      font.family: gate.theme.uiFont
      font.pixelSize: 19
      font.weight: Font.DemiBold
      color: gate.theme.text
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: gate.mode === "unlock"
        ? "Type your PIN to open it. It locks again after 10 minutes, or when Grab Notebook closes."
        : "4 to 12 digits. Private pages are hidden behind it, and agents and commands never read them."
      font.family: gate.theme.uiFont
      font.pixelSize: 13
      color: gate.theme.muted
    }
    Item {
      id: fields
      width: parent.width
      height: col.height
      Column {
        id: col
        width: parent.width
        spacing: 8
        Field {
          id: first
          objectName: "pinField"
          theme: gate.theme
          width: parent.width
          height: 42
          fontSize: 18
          maximumLength: 12
          placeholder: gate.mode === "unlock" ? "PIN" : "New PIN"
          Component.onCompleted: { input.echoMode = TextInput.Password; input.inputMethodHints = Qt.ImhDigitsOnly }
          onAccepted: gate.mode === "create" && second.text === "" ? second.focusField() : gate.submit()
          onEscaped: gate.canceled()
        }
        Field {
          id: second
          objectName: "pinAgain"
          visible: gate.mode === "create"
          theme: gate.theme
          width: parent.width
          height: 42
          fontSize: 18
          maximumLength: 12
          placeholder: "The same again"
          Component.onCompleted: { input.echoMode = TextInput.Password; input.inputMethodHints = Qt.ImhDigitsOnly }
          onAccepted: gate.submit()
          onEscaped: gate.canceled()
        }
      }
      SequentialAnimation {
        id: shake
        NumberAnimation { target: fields; property: "x"; to: -10; duration: 50 }
        NumberAnimation { target: fields; property: "x"; to: 10; duration: 70 }
        NumberAnimation { target: fields; property: "x"; to: -6; duration: 60 }
        NumberAnimation { target: fields; property: "x"; to: 0; duration: 50 }
      }
    }
    Text {
      objectName: "pinError"
      visible: gate.error !== ""
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: gate.error
      font.family: gate.theme.uiFont
      font.pixelSize: 13
      color: gate.theme.dark ? "#ff6b6b" : "#e5484d"
    }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 8
      TextButton {
        theme: gate.theme
        text: gate.mode === "unlock" ? "Go back" : "Cancel"
        onClicked: gate.canceled()
      }
      TextButton {
        objectName: "pinSubmit"
        theme: gate.theme
        primary: true
        text: gate.mode === "unlock" ? "Unlock" : "Make it private"
        onClicked: gate.submit()
      }
    }
    Text {
      visible: gate.mode === "unlock"
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: "Forgot it? Take “privatePin” out of ~/.config/omarchy/shell.json and restart the shell, then choose a new one."
      font.family: gate.theme.uiFont
      font.pixelSize: 11
      color: gate.theme.faint
    }
  }
}
