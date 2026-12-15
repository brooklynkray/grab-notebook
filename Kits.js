// Kits.js - what Home sets up in one click, and what it counts down to.
//
// "Coming up": the next exams, courses, interviews and deadlines on the
// calendar, and the projects due, as days to go. A course: a hub page with
// the pages every course needs inside it. A job tracker: a board of your
// applications, from Applied to Offer.
.pragma library

// What sounds like something to get ready for.
var BIG = /\b(exam|test|assessment|quiz|course|class|lecture|module|interview|deadline|due|submit|submission|hand[- ]?in|certif\w*|presentation|start|starts|first day)\b/i

function startOfDay(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }
function daysTo(date, now) { return Math.round((startOfDay(date) - startOfDay(now)) / 86400000) }

function when(days) {
  if (days <= 0) return "Today"
  if (days === 1) return "Tomorrow"
  if (days < 14) return "in " + days + " days"
  if (days < 60) return "in " + Math.round(days / 7) + " weeks"
  return "in " + Math.round(days / 30) + " months"
}

// occurrences: Calendar.occurrences over the days ahead ({ id, title, start,
// allDay }); projects: Workspace.projectList ({ id, title, due, status }).
// [{ kind ("event" or "due"), id, title, days, when, date, big }], the ones
// to get ready for first, then the soonest; at most `max`.
function comingUp(occurrences, projects, now, max) {
  var n = now || new Date()
  var out = []
  var seen = {}
  ;(occurrences || []).forEach(function(o) {
    if (!o || !o.start || seen[o.id]) return
    var days = daysTo(o.start, n)
    if (days < 0) return
    seen[o.id] = true
    out.push({ kind: "event", id: o.id, title: o.title || "An event", days: days, when: when(days), date: o.start, big: BIG.test(o.title || "") })
  })
  ;(projects || []).forEach(function(p) {
    if (!p || !p.due || p.status === "done") return
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(p.due)
    if (!m) return
    var d = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]))
    var days = daysTo(d, n)
    if (days < 0 || days > 120) return
    out.push({ kind: "due", id: p.id, title: (p.title || "A project") + " due", days: days, when: when(days), date: d, big: true })
  })
  out.sort(function(a, b) { return (b.big ? 1 : 0) - (a.big ? 1 : 0) || a.days - b.days })
  return out.slice(0, max || 4).sort(function(a, b) { return a.days - b.days })
}

function clean(name) { return String(name || "").replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 80) }

// A course's pages: [{ key, title, icon, markdown, parent (a key, or "" for
// the hub) }], the hub first.
function course(name) {
  var n = clean(name) || "New course"
  return [
    { key: "hub", parent: "", title: n + " Hub", icon: "🎓", markdown:
      "> [!NOTE] Everything for " + n + " lives here. Brain-dump into **Course Inbox**, then Ctrl+J → 🧹 Organise. Press **Ctrl+Shift+Q** on this page to quiz yourself on the whole course.\n\n" +
      "## Key dates\n\n- [ ] Course starts: \n- [ ] Exam: \n\nPut them on the calendar too (Ctrl+Shift+C) and they count down on Home.\n\n" +
      "## Plan\n\n- [ ] Read the course outline\n- [ ] Make flashcards for each module (Ctrl+J → ❓ Flashcards)\n- [ ] Book the exam\n\n" +
      "## Pages\n\n[[Course Inbox]] · [[Study Notes]] · [[Glossary]] · [[Flashcards]]\n" },
    { key: "inbox", parent: "hub", title: "Course Inbox", icon: "📥", markdown:
      "> [!TIP] Dump everything here as it comes: links, slides, what the trainer said, your own thoughts. Talk it in with Ctrl+Shift+T. Then Ctrl+J → 🧹 Organise, and move what's sorted into Study Notes.\n\n" },
    { key: "notes", parent: "hub", title: "Study Notes", icon: "📝", markdown:
      "One section a module. Ask your agent for a 🧠 mind map or a 📊 diagram of anything that's hard to picture.\n\n## Module 1\n\n" },
    { key: "glossary", parent: "hub", title: "Glossary", icon: "📖", markdown:
      "Every term worth knowing. Quiz me asks these too.\n\n| Term | What it means | Example |\n|---|---|---|\n| | | |\n" },
    { key: "cards", parent: "hub", title: "Flashcards", icon: "❓", markdown:
      "Each toggle is a card: the question on its line, the answer inside. Press **Ctrl+Shift+Q** to be quizzed.\n\n## Flashcards\n\n<details><summary>What's the first thing to learn on this course?</summary>\n\nWrite the answer here.\n\n</details>\n" }
  ]
}

// The job tracker's page: a board from Applied to Offer, each application a
// card ("[[Page]]" for those you have a page for).
function jobTracker(applications) {
  var cards = (applications || []).map(function(t) { return "- " + clean(t) }).filter(function(l) { return l.length > 2 }).slice(0, 60)
  return "> [!TIP] Drag a card along as it moves on. Put a follow-up reminder on an application with **@** (“@next mon 10am”), and keep the CV you sent on its page.\n\n" +
    "```board\n## To apply\n\n## Applied\n" + cards.join("\n") + "\n\n## Interview\n\n## Offer\n\n## Not this time\n```\n\n" +
    "## Follow-ups\n\n- [ ] \n"
}
