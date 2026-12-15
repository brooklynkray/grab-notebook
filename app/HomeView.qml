import QtQuick
import QtQuick.Controls
import "../Kits.js" as Kits
import "../Calendar.js" as Calendar
import "../Workspace.js" as Workspace

// Grab Notebook's front page (the sidebar's Home): the name at the top, your
// topics (the pages at the top of the tree) as cards to click into, a card
// to start a new topic, and the pages you changed last. Shown in place of a
// page, the way the Library and People are (DocView.homeShown).
Item {
  id: home

  property var theme: null
  property var workspace: null
  // DocView: opening pages and making new ones.
  property var view: null

  // What it says at the top. Change these to rename the front page.
  property string brand: "Grab"
  property string subtitle: "Brooklyn's Notebook"

  // A colour for each topic card, picked by its id so a card keeps its colour.
  readonly property var palette: ["#7aa2f7", "#9ece6a", "#e0af68", "#f7768e", "#bb9af7", "#7dcfff", "#ff9e64", "#73daca"]
  function colorFor(id) {
    var h = 0
    var s = String(id || "")
    for (var i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0
    return palette[h % palette.length]
  }

  function plain(e) { return e && !e.trashed && !e.template && !e.archived && !e.synced }

  // Coming up: the next exams, courses, interviews and deadlines (Kits.js).
  readonly property var upcoming: {
    var r = workspace ? workspace.revision + workspace.calendarRevision : 0
    if (!workspace || !workspace.ready) return []
    var now = new Date(nowMs)
    var start = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    var occ = Calendar.occurrences(workspace.calendar, start, new Date(start.getTime() + 120 * 86400000))
    return Kits.comingUp(occ, Workspace.projectList(workspace.index, now), now, 4)
  }

  // A page's pages, those shown (not in the trash, the archive, the templates).
  function kids(ix, id) {
    var e = ix.pages[id]
    return e ? e.children.filter(function(c) { return home.plain(ix.pages[c]) }) : []
  }
  function countUnder(ix, id) {
    var n = 0
    kids(ix, id).forEach(function(c) { n += 1 + home.countUnder(ix, c) })
    return n
  }

  // The topics: the pages at the top of the tree (projects have their own place).
  readonly property var topics: {
    var r = workspace ? workspace.revision : 0
    if (!workspace) return []
    var ix = workspace.index
    return ix.top.filter(function(id) { var e = ix.pages[id]; return home.plain(e) && !e.project }).map(function(id) {
      var e = ix.pages[id]
      var under = home.kids(ix, id)
      return {
        id: id, icon: e.icon, title: e.title || "Untitled", modified: e.modified,
        count: home.countUnder(ix, id),
        peek: under.slice(0, 3).map(function(c) { var k = ix.pages[c]; return { id: c, icon: k.icon, title: k.title || "Untitled" } })
      }
    })
  }

  // The pages changed last, anywhere in the tree.
  readonly property var recent: {
    var r = workspace ? workspace.revision : 0
    if (!workspace) return []
    var ix = workspace.index
    return Object.keys(ix.pages).filter(function(id) { return home.plain(ix.pages[id]) })
      .sort(function(a, b) { return ix.pages[a].modified < ix.pages[b].modified ? 1 : -1 })
      .slice(0, 6).map(function(id) {
        var e = ix.pages[id]
        var p = e.parent && ix.pages[e.parent] ? ix.pages[e.parent].title || "Untitled" : ""
        return { id: id, icon: e.icon, title: e.title || "Untitled", parent: p, modified: e.modified }
      })
  }
  readonly property int pageTotal: {
    var r = workspace ? workspace.revision : 0
    if (!workspace) return 0
    var ix = workspace.index
    return Object.keys(ix.pages).filter(function(id) { return home.plain(ix.pages[id]) }).length
  }
  readonly property int editedThisWeek: {
    var r = workspace ? workspace.revision : 0
    if (!workspace) return 0
    var ix = workspace.index
    var since = new Date(Date.now() - 7 * 86400000).toISOString()
    return Object.keys(ix.pages).filter(function(id) { return home.plain(ix.pages[id]) && ix.pages[id].modified >= since }).length
  }

  property double nowMs: Date.now()
  Timer { interval: 60000; repeat: true; running: home.visible; onTriggered: home.nowMs = Date.now() }

  function greeting() {
    var h = new Date(nowMs).getHours()
    return h < 5 ? "Up late" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
  }
  function today() {
    var d = new Date(nowMs)
    var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    return days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()]
  }
  function ago(iso) {
    var t = new Date(iso).getTime()
    if (isNaN(t)) return ""
    var m = Math.max(0, Math.round((nowMs - t) / 60000))
    if (m < 1) return "just now"
    if (m < 60) return m + " min ago"
    var h = Math.round(m / 60)
    if (h < 24) return h + (h === 1 ? " hour ago" : " hours ago")
    var d = Math.round(h / 24)
    if (d < 7) return d === 1 ? "yesterday" : d + " days ago"
    var w = Math.round(d / 7)
    if (d < 60) return w === 1 ? "a week ago" : w + " weeks ago"
    return Math.round(d / 30) + " months ago"
  }

  function reset() { flick.contentY = 0; nowMs = Date.now() }
  // Always shown from the top, with the banner.
  onVisibleChanged: if (visible) reset()

  Rectangle { anchors.fill: parent; color: home.theme.background }

  Flickable {
    id: flick
    anchors.fill: parent
    contentWidth: width
    contentHeight: body.height + 96
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    Column {
      id: body
      x: Math.max(24, (flick.width - width) / 2)
      y: 32
      width: Math.min(980, flick.width - 48)
      spacing: 28

      // ---- the banner: Grab, and whose notebook it is ----------------------------------------
      Rectangle {
        id: banner
        width: parent.width
        height: 188
        radius: 18
        clip: true
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: Qt.alpha(home.theme.accent, 0.34) }
          GradientStop { position: 1; color: Qt.alpha(home.colorFor("grab-2"), 0.16) }
        }
        border.width: 1
        border.color: Qt.alpha(home.theme.accent, 0.35)

        // A few soft circles, for something to look at.
        Repeater {
          model: [{ x: 0.78, y: -0.35, r: 170, c: 0 }, { x: 0.9, y: 0.55, r: 110, c: 3 }, { x: 0.62, y: 0.7, r: 70, c: 1 }]
          Rectangle {
            x: banner.width * modelData.x - modelData.r / 2
            y: banner.height * modelData.y - modelData.r / 2
            width: modelData.r; height: modelData.r; radius: modelData.r / 2
            color: Qt.alpha(home.palette[modelData.c], 0.14)
          }
        }

        Column {
          anchors.left: parent.left
          anchors.leftMargin: 32
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2
          Text {
            textFormat: Text.PlainText
            text: home.brand
            font.family: home.theme.markerFont
            font.pixelSize: 64
            color: home.theme.text
          }
          Text {
            textFormat: Text.PlainText
            text: home.subtitle
            font.family: home.theme.uiFont
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: home.theme.text
            opacity: 0.85
          }
        }

        Column {
          anchors.right: parent.right
          anchors.rightMargin: 32
          anchors.verticalCenter: parent.verticalCenter
          spacing: 4
          visible: banner.width > 560
          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: home.greeting()
            font.family: home.theme.uiFont
            font.pixelSize: 18
            font.weight: Font.DemiBold
            color: home.theme.text
          }
          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: home.today()
            font.family: home.theme.uiFont
            font.pixelSize: 13
            color: home.theme.muted
          }
          Item { width: 1; height: 8 }
          Row {
            anchors.right: parent.right
            spacing: 8
            Repeater {
              model: [
                { n: home.topics.length, label: home.topics.length === 1 ? "topic" : "topics" },
                { n: home.pageTotal, label: home.pageTotal === 1 ? "page" : "pages" },
                { n: home.editedThisWeek, label: "this week" }
              ]
              Rectangle {
                height: 26
                width: statText.implicitWidth + 20
                radius: 13
                color: Qt.alpha(home.theme.background, 0.55)
                Text {
                  id: statText
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData.n + " " + modelData.label
                  font.family: home.theme.uiFont
                  font.pixelSize: 12
                  color: home.theme.text
                }
              }
            }
          }
        }
      }

      // ---- coming up: days to go -------------------------------------------------------------
      Column {
        objectName: "homeComingUp"
        width: parent.width
        spacing: 12
        Text {
          textFormat: Text.PlainText
          text: "Coming up"
          font.family: home.theme.uiFont
          font.pixelSize: 15
          font.weight: Font.DemiBold
          color: home.theme.muted
        }
        Row {
          id: upRow
          visible: home.upcoming.length > 0
          width: parent.width
          spacing: 14
          readonly property real cardW: (width - spacing * (Math.max(1, home.upcoming.length) - 1)) / Math.max(1, home.upcoming.length)
          Repeater {
            model: home.upcoming
            Rectangle {
              id: upCard
              required property var modelData
              width: Math.min(upRow.cardW, 320)
              height: 92
              radius: 14
              readonly property color tint: modelData.days <= 3 ? "#f7768e" : modelData.days <= 14 ? "#e0af68" : home.theme.accent
              color: upHover.hovered ? Qt.alpha(tint, 0.2) : Qt.alpha(tint, 0.1)
              border.width: 1
              border.color: Qt.alpha(tint, 0.45)
              HoverHandler { id: upHover; cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: upCard.modelData.kind === "due" ? home.view.open(upCard.modelData.id) : home.view.openCalendar(Calendar.dayIso(upCard.modelData.date), false) }
              Row {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  width: 58
                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    textFormat: Text.PlainText
                    text: upCard.modelData.days <= 0 ? "!" : String(upCard.modelData.days)
                    font.family: home.theme.uiFont
                    font.pixelSize: 34
                    font.weight: Font.Bold
                    color: upCard.tint
                  }
                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    textFormat: Text.PlainText
                    text: upCard.modelData.days <= 0 ? "today" : upCard.modelData.days === 1 ? "day" : "days"
                    font.family: home.theme.uiFont
                    font.pixelSize: 11
                    color: home.theme.muted
                  }
                }
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - 72
                  spacing: 4
                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: upCard.modelData.title
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    font.family: home.theme.uiFont
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: home.theme.text
                  }
                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: upCard.modelData.when + "  \u00b7  " + Qt.formatDate(upCard.modelData.date, "ddd d MMM")
                    elide: Text.ElideRight
                    font.family: home.theme.uiFont
                    font.pixelSize: 12
                    color: home.theme.muted
                  }
                }
              }
            }
          }
        }
        // Nothing coming up: where to put it.
        Rectangle {
          objectName: "homeComingUpEmpty"
          visible: home.upcoming.length === 0
          width: parent.width
          height: 54
          radius: 14
          color: emptyHover.hovered ? home.theme.hover : "transparent"
          border.width: 1
          border.color: home.theme.line
          HoverHandler { id: emptyHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: home.view.openCalendar("", false) }
          Text {
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: "No exams, interviews or deadlines coming up. Put them on the calendar (Ctrl+Shift+C) and they count down here."
            font.family: home.theme.uiFont
            font.pixelSize: 13
            color: home.theme.muted
          }
        }
      }

      // ---- your topics ----------------------------------------------------------------------
      Column {
        width: parent.width
        spacing: 12
        Text {
          textFormat: Text.PlainText
          text: "Your topics"
          font.family: home.theme.uiFont
          font.pixelSize: 15
          font.weight: Font.DemiBold
          color: home.theme.muted
        }

        Grid {
          id: grid
          readonly property int gap: 14
          readonly property int cols: Math.max(1, Math.floor((width + gap) / (230 + gap)))
          readonly property real cardW: (width - gap * (cols - 1)) / cols
          width: parent.width
          columns: cols
          spacing: gap

          Repeater {
            model: home.topics
            Rectangle {
              id: card
              objectName: "homeTopic"
              readonly property color tint: home.colorFor(modelData.id)
              width: grid.cardW
              height: 176
              radius: 14
              color: cardHover.hovered ? Qt.alpha(tint, 0.2) : Qt.alpha(tint, 0.11)
              border.width: 1
              border.color: Qt.alpha(tint, cardHover.hovered ? 0.6 : 0.28)
              scale: cardTap.pressed ? 0.98 : 1
              Behavior on color { ColorAnimation { duration: 120 } }
              Behavior on scale { NumberAnimation { duration: 90 } }

              HoverHandler { id: cardHover; cursorShape: Qt.PointingHandCursor }
              TapHandler { id: cardTap; onTapped: home.view.open(modelData.id) }

              // A stripe of the topic's colour along the top.
              Rectangle {
                width: parent.width; height: 6
                radius: 3
                color: card.tint
                opacity: 0.85
              }

              Column {
                anchors.fill: parent
                anchors.margins: 16
                anchors.topMargin: 20
                spacing: 6
                Text {
                  textFormat: Text.PlainText
                  text: modelData.icon || "\u{1f4c1}"
                  font.family: "Noto Color Emoji"
                  font.pixelSize: 30
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.title
                  elide: Text.ElideRight
                  font.family: home.theme.uiFont
                  font.pixelSize: 17
                  font.weight: Font.DemiBold
                  color: home.theme.text
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: (modelData.count === 0 ? "No pages inside yet" : modelData.count + (modelData.count === 1 ? " page" : " pages")) + "  ·  " + home.ago(modelData.modified)
                  elide: Text.ElideRight
                  font.family: home.theme.uiFont
                  font.pixelSize: 12
                  color: home.theme.muted
                }
                Item { width: 1; height: 2 }
                // The first pages inside it, to go straight to.
                Flow {
                  width: parent.width
                  height: 26
                  clip: true
                  spacing: 6
                  Repeater {
                    model: modelData.peek
                    Rectangle {
                      height: 24
                      width: Math.min(chipText.implicitWidth + 16, card.width - 32)
                      radius: 12
                      color: chipHover.hovered ? Qt.alpha(card.tint, 0.35) : Qt.alpha(home.theme.background, 0.6)
                      Text {
                        id: chipText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, card.width - 48)
                        textFormat: Text.PlainText
                        text: (modelData.icon ? modelData.icon + " " : "") + modelData.title
                        elide: Text.ElideRight
                        font.family: home.theme.uiFont
                        font.pixelSize: 11
                        color: home.theme.text
                      }
                      HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                      TapHandler { onTapped: home.view.open(modelData.id) }
                    }
                  }
                }
              }
            }
          }

          // A new topic: a page at the top of the tree, its title ready to type.
          Rectangle {
            objectName: "homeNewTopic"
            width: grid.cardW
            height: 176
            radius: 14
            color: newHover.hovered ? home.theme.hover : "transparent"
            border.width: 2
            border.color: newHover.hovered ? home.theme.accent : home.theme.line
            Behavior on color { ColorAnimation { duration: 120 } }
            HoverHandler { id: newHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: home.view.newPage("") }
            Column {
              anchors.centerIn: parent
              spacing: 8
              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 44; height: 44; radius: 22
                color: newHover.hovered ? home.theme.accent : home.theme.accentSoft
                Icon {
                  anchors.centerIn: parent
                  theme: home.theme
                  text: home.theme.icons.plus
                  size: 22
                  color: newHover.hovered ? home.theme.onAccent : home.theme.accent
                }
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: "New topic"
                font.family: home.theme.uiFont
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: home.theme.text
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: "Start a new area to grab knowledge into"
                font.family: home.theme.uiFont
                font.pixelSize: 11
                color: home.theme.muted
              }
            }
          }

          // One click: a course's hub with its pages, or the job tracker.
          Repeater {
            model: [
              { id: "course", icon: "\ud83c\udf93", title: "New course", line: "A hub with inbox, notes, glossary, flashcards" },
              { id: "jobs", icon: "\ud83d\udcbc", title: home.view && home.view.jobTrackerId() ? "Job tracker" : "New job tracker", line: "Your applications on a board, Applied to Offer" }
            ]
            Rectangle {
              id: kit
              required property var modelData
              objectName: "homeKit_" + modelData.id
              width: grid.cardW
              height: 176
              radius: 14
              color: kitHover.hovered ? home.theme.hover : "transparent"
              border.width: 2
              border.color: kitHover.hovered ? home.theme.accent : home.theme.line
              Behavior on color { ColorAnimation { duration: 120 } }
              HoverHandler { id: kitHover; cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: kit.modelData.id === "course" ? home.askCourse() : home.view.openJobTracker() }
              Column {
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 8
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  textFormat: Text.PlainText
                  text: kit.modelData.icon
                  font.pixelSize: 30
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  textFormat: Text.PlainText
                  text: kit.modelData.title
                  font.family: home.theme.uiFont
                  font.pixelSize: 15
                  font.weight: Font.DemiBold
                  color: home.theme.text
                }
                Text {
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.Wrap
                  textFormat: Text.PlainText
                  text: kit.modelData.line
                  font.family: home.theme.uiFont
                  font.pixelSize: 11
                  color: home.theme.muted
                }
              }
            }
          }
        }
      }

      // ---- what you changed last -------------------------------------------------------------
      Column {
        width: parent.width
        spacing: 8
        visible: home.recent.length > 0
        Text {
          textFormat: Text.PlainText
          text: "Pick up where you left off"
          font.family: home.theme.uiFont
          font.pixelSize: 15
          font.weight: Font.DemiBold
          color: home.theme.muted
        }
        Rectangle {
          width: parent.width
          height: recentCol.height + 12
          radius: 14
          color: home.theme.surface
          Column {
            id: recentCol
            y: 6
            width: parent.width
            Repeater {
              model: home.recent
              Rectangle {
                width: recentCol.width
                height: 46
                color: recentHover.hovered ? home.theme.hover : "transparent"
                radius: 10
                HoverHandler { id: recentHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: home.view.open(modelData.id) }
                Text {
                  id: recentIcon
                  x: 18
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: modelData.icon || "\u{1f4c4}"
                  font.family: "Noto Color Emoji"
                  font.pixelSize: 18
                }
                Column {
                  x: 54
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - x - whenText.width - 36
                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: modelData.title
                    elide: Text.ElideRight
                    font.family: home.theme.uiFont
                    font.pixelSize: 14
                    color: home.theme.text
                  }
                  Text {
                    visible: modelData.parent !== ""
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "in " + modelData.parent
                    elide: Text.ElideRight
                    font.family: home.theme.uiFont
                    font.pixelSize: 11
                    color: home.theme.muted
                  }
                }
                Text {
                  id: whenText
                  anchors.right: parent.right
                  anchors.rightMargin: 18
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: home.ago(modelData.modified)
                  font.family: home.theme.uiFont
                  font.pixelSize: 12
                  color: home.theme.muted
                }
              }
            }
          }
        }
      }
    }
  }

  // A new course: its name first.
  function askCourse() {
    courseName.text = ""
    coursePop.x = (home.width - coursePop.width) / 2
    coursePop.y = 120
    coursePop.open()
    courseName.focusField()
  }
  Pop {
    id: coursePop
    objectName: "coursePop"
    theme: home.theme
    width: Math.min(460, home.width - 40)
    padding: 16
    modal: true
    contentItem: Column {
      spacing: 12
      Text {
        textFormat: Text.PlainText
        text: "\ud83c\udf93  A new course"
        font.family: home.theme.uiFont
        font.pixelSize: 15
        font.weight: Font.DemiBold
        color: home.theme.text
      }
      Field {
        id: courseName
        theme: home.theme
        width: parent.width
        height: 40
        fontSize: 15
        maximumLength: 80
        placeholder: "Its name: CompTIA CySA+, BTL1, First aid\u2026"
        onAccepted: { if (courseName.text.trim()) { coursePop.close(); home.view.newCourse(courseName.text) } }
        onEscaped: coursePop.close()
      }
      Text {
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: "Makes \u201c<name> Hub\u201d at the top of Pages, with a Course Inbox, Study Notes, a Glossary and Flashcards inside it."
        font.family: home.theme.uiFont
        font.pixelSize: 12
        color: home.theme.muted
      }
    }
  }
}
