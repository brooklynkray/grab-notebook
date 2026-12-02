import QtQuick

// The foot of Pages' sidebar, and the shelf's corner: when there's a newer
// Grab Notebook, a line that says so (a click: what's new in it, and updating);
// then who made Grab Notebook, on GitHub (a click opens the profile in your browser).
Column {
  id: sf

  property var theme: null
  property var service: null
  signal notesRequested()

  readonly property string handle: "brooklynkray"
  readonly property string profileUrl: "https://github.com/" + handle
  readonly property var updates: service && service.updates ? service.updates : null
  readonly property bool updateShown: updates !== null && updates.available

  spacing: 2

  // A newer version.
  Rectangle {
    id: updateLine
    objectName: "footerUpdate"
    visible: sf.updateShown
    width: parent.width
    height: 30
    radius: 6
    color: updateHover.hovered ? sf.theme.hover : "transparent"
    Rectangle {
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      width: 7
      height: 7
      radius: 3.5
      color: sf.theme.accent
    }
    Text {
      x: 30
      width: parent.width - 40
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: sf.updates && sf.updates.latest ? "Version " + sf.updates.latest.version + " is available" : ""
      font.family: sf.theme.uiFont
      font.pixelSize: 12
      font.weight: Font.Medium
      color: sf.theme.text
    }
    HoverHandler { id: updateHover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: sf.notesRequested() }
  }

  // On GitHub: there to see, quietly (brighter under the pointer).
  Rectangle {
    id: xLine
    objectName: "footerGitHub"
    width: parent.width
    height: 24
    radius: 6
    color: xHover.hovered ? sf.theme.hover : "transparent"
    Row {
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "\u{f02a4}"
        font.family: sf.theme.iconFont
        font.pixelSize: 12
        color: xHover.hovered ? sf.theme.text : sf.theme.faint
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "Follow me on GitHub"
        font.family: sf.theme.uiFont
        font.pixelSize: 11
        color: xHover.hovered ? sf.theme.muted : sf.theme.faint
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "@" + sf.handle
        font.family: sf.theme.uiFont
        font.pixelSize: 11
        font.underline: xHover.hovered
        color: xHover.hovered ? sf.theme.text : sf.theme.muted
      }
    }
    HoverHandler { id: xHover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: if (sf.service && sf.service.store) sf.service.store.openUrl(sf.profileUrl) }
  }
}
