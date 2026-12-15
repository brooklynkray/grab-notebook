import QtQuick
import QtTest
import "../.." as GrabNotebook
import "../../app"
import "../../Workspace.js" as Workspace
import "../../Quiz.js" as Quiz
import "../../Private.js" as Private

// Grab Notebook's own: a course and the job tracker from Home, Quiz me, the
// one-click asks in Ask your agent, and private pages behind a PIN.
Item {
  id: root
  width: 1320
  height: 900

  FakeFiles { id: files }
  FakeService { id: service; user: ({ sounds: false }) }
  Theme { id: th }
  GrabNotebook.Workspace { id: ws; files: files }

  GrabNotebook.Api {
    id: api
    workspace: ws
    files: files
  }

  DocView {
    id: view
    anchors.fill: parent
    theme: th
    workspace: ws
    service: service
  }

  TestCase {
    name: "Features"
    when: windowShown

    function initTestCase() {
      files.reset()
      ws.welcomed = false
      ws.load()
      tryCompare(ws, "ready", true, 3000)
    }

    function kids(id) { return (ws.index.pages[id].children || []).map(function(k) { return ws.index.pages[k].title }) }
    function child(item, name) {
      if (!item) return null
      if (item.objectName === name) return item
      var list = item.children || []
      for (var i = 0; i < list.length; i++) { var f = child(list[i], name); if (f) return f }
      if (item.contentItem && item.contentItem !== item) return child(item.contentItem, name)
      return null
    }

    function test_1_a_course_from_home() {
      view.newCourse("BTL1")
      var hub = Workspace.pageNamed(ws.index, "BTL1 Hub")
      verify(hub !== "", "the hub's made")
      compare(kids(hub).join(","), "Course Inbox,Study Notes,Glossary,Flashcards")
      tryVerify(function() { return view.page !== null && view.page.id === hub }, 2000, "and opened")
      var cards = ws.readPageNow(ws.index.pages[hub].children[3])
      compare(Quiz.cardsOf(cards).length, 1, "its Flashcards page has a card to start")
      // Its links to its pages are its own, not another course's.
      var page = ws.readPageNow(hub)
      var links = Object.keys(page.blocks).filter(function(k) { return page.blocks[k].type === "page" }).map(function(k) { return k })
      compare(links.length, 4)
      links.forEach(function(l) { compare(ws.index.pages[l].parent, hub) })
    }

    function test_2_the_job_tracker() {
      var topic = ws.createPage({ title: "Job Applications" })
      ws.createPage({ parent: topic.id, title: "Acme SOC Analyst" })
      ws.createPage({ parent: topic.id, title: "Initech GRC" })
      compare(view.jobTrackerId(), "")
      view.openJobTracker()
      var t = view.jobTrackerId()
      verify(t !== "")
      compare(ws.index.pages[t].parent, topic.id, "in the jobs topic")
      compare(kids(topic.id)[0], "Job Tracker", "first in it")
      var page = ws.readPageNow(t)
      var board = Object.keys(page.blocks).map(function(k) { return page.blocks[k] }).filter(function(b) { return b.type === "board" })[0]
      verify(board, "a board")
      var cols = board.data.columns.map(function(c) { return c.name + ":" + c.cards.map(function(x) { return x.text }).join("+") })
      compare(cols.join("|"), "To apply:|Applied:Acme SOC Analyst+Initech GRC|Interview:|Offer:|Not this time:")
      view.openJobTracker()
      compare(Object.keys(ws.index.pages).filter(function(id) { return ws.index.pages[id].title === "Job Tracker" }).length, 1, "opened again, not made again")
    }

    function test_3_quiz_me() {
      var hub = Workspace.pageNamed(ws.index, "BTL1 Hub")
      view.open(hub)
      tryVerify(function() { return view.page !== null && view.page.id === hub }, 2000)
      view.openQuiz()
      tryCompare(view.quizPanel, "phase", "card", 3000)
      compare(view.quizPanel.queue.length, 1)
      keyClick(Qt.Key_Space)
      verify(view.quizPanel.revealed)
      keyClick(Qt.Key_2)
      compare(view.quizPanel.phase, "done")
      compare(view.quizPanel.right, 1)
      view.quizPanel.close()
      tryVerify(function() { return files.disk[ws.folder + "/quiz.json"] !== undefined }, 3000, "how you did is kept")
      var kept = JSON.parse(files.disk[ws.folder + "/quiz.json"])
      compare(Object.keys(kept).length, 1)
      compare(kept[Object.keys(kept)[0]].box, 1)
    }

    function test_4_one_click_asks() {
      var hub = Workspace.pageNamed(ws.index, "BTL1 Hub")
      view.open(hub)
      tryVerify(function() { return view.page !== null }, 2000)
      view.openAgentBox("page")
      tryVerify(function() { return view.agentBox.opened }, 1000)
      verify(child(view.agentBox.contentItem, "quick_flashcards") !== null, "a Flashcards button")
      verify(child(view.agentBox.contentItem, "quick_organise") !== null, "an Organise button")
      view.agentBox.close()
    }

    function test_5_private_pages() {
      var hub = Workspace.pageNamed(ws.index, "BTL1 Hub")
      view.open(hub)
      tryVerify(function() { return view.page !== null && view.page.id === hub }, 2000)
      // The first time: a PIN chosen, twice.
      view.setPagePrivate(hub, true)
      compare(view.pinFor, hub)
      verify(view.privateGate.visible)
      compare(view.privateGate.mode, "create")
      child(view.privateGate, "pinField").text = "4821"
      child(view.privateGate, "pinAgain").text = "4829"
      view.privateGate.submit()
      verify(view.privateGate.error !== "", "two that don't match: said")
      child(view.privateGate, "pinAgain").text = "4821"
      view.privateGate.submit()
      verify(Private.matches(service.settings.privatePin, "4821"), "the PIN kept, hashed")
      verify(service.settings.privatePin.indexOf("4821") < 0)
      verify(ws.index.pages[hub].private === true)
      verify(view.privateOpen && !view.privateGate.visible, "open, as you made it private")
      // Locked again: hidden, and not for agents.
      view.lockPrivate()
      verify(view.gateShown && view.privateGate.visible)
      compare(view.privateGate.mode, "unlock")
      view.openAgent("page")
      verify(!view.agentBox.opened, "agents don't get a private page")
      child(view.privateGate, "pinField").text = "1111"
      view.privateGate.submit()
      verify(!view.privateOpen && view.privateGate.error !== "")
      child(view.privateGate, "pinField").text = "4821"
      view.privateGate.submit()
      verify(view.privateOpen && !view.privateGate.visible, "the right PIN opens it")
      // A page inside it is private too.
      verify(Workspace.isPrivate(ws.index, ws.index.pages[hub].children[0]))
      view.setPagePrivate(hub, false)
      verify(!Workspace.isPrivate(ws.index, hub))
    }
    function test_6_commands_never_see_a_private_page() {
      var secret = ws.createPage({ title: "Passport numbers", blocks: [{ type: "p", indent: 0, html: "zebra-secret" }] })
      var inside = ws.createPage({ parent: secret.id, title: "Driving licence" })
      ws.setPrivate(secret.id, true)
      tryVerify(function() { return ws.contactsLoaded && ws.calendarLoaded }, 3000)
      var list = JSON.parse(api.list())
      verify(!list.some(function(p) { return p.id === secret.id || p.id === inside.id }), "not listed")
      var found = JSON.parse(api.find("zebra-secret"))
      compare(found.length, 0, "not found")
      verify(api.read(secret.id).indexOf("zebra-secret") < 0 && JSON.parse(api.read(secret.id)).ok === false, "not read")
      verify(JSON.parse(api.blocks(inside.id)).ok === false, "nor the pages inside it")
      ws.setPrivate(secret.id, false)
      verify(JSON.parse(api.list()).some(function(p) { return p.id === secret.id }), "not private: there again")
    }
  }
}
