// Quiz.js - Quiz me: flashcards from your notes, and how well you know each.
//
// A card is a toggle on a page (its line the question, what's folded inside
// it the answer: what Ctrl+J's Flashcards makes), or a row of a glossary
// table (a table whose second column says what the first means). A page's
// quiz takes its own cards and those of every page inside it, so a course's
// hub quizzes the whole course.
//
// How well you know each card is kept in Pages/quiz.json, by the card's
// question: { key: { box, due, right, wrong } }. A card you get right moves
// up a box and comes back later (a day, three, a week, two, a month); one
// you miss goes back to the first box and comes up first next time.
.pragma library
.import "Html.js" as Html

var MAX_CARDS = 2000
var SESSION = 20
// Days until a card in each box is due again.
var DAYS = [0, 1, 3, 7, 14, 30]
var MEANING = /mean|definition|defined|what (it|is)|description|describe|does|purpose|explanation|use[sd]? for/i

function plain(html) {
  return Html.plainText(String(html || "")).replace(/[ \t]+/g, " ").replace(/\n{3,}/g, "\n\n").trim()
}

// A block and everything inside it, as plain text, a block a line.
function textOf(page, id, depth) {
  var b = page.blocks[id]
  if (!b || (depth || 0) > 8) return ""
  var own = ""
  if (b.type === "table" && b.table) own = b.table.rows.map(function(r) { return r.map(plain).join(" | ") }).join("\n")
  else if (b.type !== "mindmap" && b.type !== "sketch" && b.type !== "audio") own = plain(b.html)
  if (own && (b.type === "bullet" || b.type === "number")) own = "• " + own
  if (own && b.type === "check") own = (b.checked ? "☑ " : "☐ ") + own
  var kids = (b.content || []).map(function(k) { return textOf(page, k, (depth || 0) + 1) }).filter(function(t) { return t })
  return [own].concat(kids).filter(function(t) { return t }).join("\n")
}

function hash(text) {
  var h = 5381
  var s = String(text)
  for (var i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0
  return h.toString(36)
}
function keyOf(question) { return "c" + hash(String(question).toLowerCase().replace(/\s+/g, " ").trim()) }

// The cards on one page: [{ key, q, a, kind ("card" or "term"), page, title }].
function cardsOf(page) {
  var out = []
  if (!page || !page.blocks) return out
  function add(q, a, kind) {
    q = String(q || "").trim()
    a = String(a || "").trim()
    if (!q || !a || q.length > 600 || out.length >= MAX_CARDS) return
    out.push({ key: keyOf(q), q: q, a: a.length > 3000 ? a.slice(0, 3000) + "…" : a, kind: kind, page: page.id, title: page.title || "Untitled" })
  }
  function walk(ids, depth) {
    (ids || []).forEach(function(id) {
      var b = page.blocks[id]
      if (!b || depth > 8) return
      if ((b.type === "toggle" || b.toggle) && b.content && b.content.length) {
        add(plain(b.html).replace(/^(q(uestion)?\s*\d*\s*[:.)-]\s*)/i, ""), b.content.map(function(k) { return textOf(page, k, depth + 1) }).filter(function(t) { return t }).join("\n"), "card")
        return
      }
      if (b.type === "table" && b.table && b.table.header !== false && b.table.rows.length > 1 && b.table.rows[0].length >= 2 && MEANING.test(plain(b.table.rows[0][1]))) {
        var head = b.table.rows[0].map(plain)
        b.table.rows.slice(1).forEach(function(r) {
          var extra = []
          for (var c = 2; c < r.length; c++) { var t = plain(r[c]); if (t) extra.push((head[c] || "") + (head[c] ? ": " : "") + t) }
          add(plain(r[0]), [plain(r[1])].concat(extra).join("\n"), "term")
        })
      }
      walk(b.content, depth + 1)
    })
  }
  walk(page.content, 0)
  return out
}

// Every card of these pages, each question once.
function cardsOfPages(pages) {
  var seen = {}
  var out = []
  ;(pages || []).forEach(function(p) {
    cardsOf(p).forEach(function(c) { if (!seen[c.key]) { seen[c.key] = true; out.push(c) } })
  })
  return out
}

// The page and every page inside it (not the trash's), in order.
function pageIds(index, id) {
  var out = []
  var seen = {}
  function walk(pid, depth) {
    var e = index && index.pages ? index.pages[pid] : null
    if (!e || seen[pid] || e.trashed || depth > 20) return
    seen[pid] = true
    out.push(pid)
    ;(e.children || []).forEach(function(k) { walk(k, depth + 1) })
  }
  walk(id, 0)
  return out
}

function day(date) {
  var d = date || new Date()
  function two(n) { return (n < 10 ? "0" : "") + n }
  return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate())
}
function addDays(date, n) { var d = new Date(date.getTime()); d.setDate(d.getDate() + n); return d }

function cleanStats(raw) {
  var out = {}
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out
  for (var k in raw) {
    var s = raw[k]
    if (!/^c[0-9a-z]{1,13}$/.test(k) || !s || typeof s !== "object") continue
    out[k] = {
      box: Math.max(0, Math.min(DAYS.length - 1, Math.floor(Number(s.box) || 0))),
      due: /^\d{4}-\d{2}-\d{2}$/.test(s.due) ? s.due : "",
      right: Math.max(0, Math.floor(Number(s.right) || 0)),
      wrong: Math.max(0, Math.floor(Number(s.wrong) || 0))
    }
  }
  return out
}

// A card marked: the new stats for it.
function grade(stat, right, now) {
  var s = stat ? { box: stat.box, due: stat.due, right: stat.right, wrong: stat.wrong } : { box: 0, due: "", right: 0, wrong: 0 }
  if (right) { s.box = Math.min(DAYS.length - 1, s.box + 1); s.right++ }
  else { s.box = 0; s.wrong++ }
  s.due = day(addDays(now || new Date(), DAYS[s.box]))
  return s
}

// Is it due (never seen, or its day's come)?
function isDue(stat, now) { return !stat || !stat.due || stat.due <= day(now || new Date()) }

// What this round asks, in order: the cards due (those you missed most, and
// in the lowest box, first; new ones mixed in), up to `size`; with none due,
// the ones you know least. `random`: () => [0, 1).
function round(cards, stats, now, size, random) {
  var rnd = random || Math.random
  var n = size || SESSION
  var st = stats || {}
  var withKeys = cards.map(function(c) { return { c: c, s: st[c.key], r: rnd() } })
  function weight(x) { return x.s ? x.s.box * 10 - Math.min(9, x.s.wrong - x.s.right / 2) : 5 }
  var due = withKeys.filter(function(x) { return isDue(x.s, now) })
  var pool = due.length ? due : withKeys
  pool.sort(function(a, b) { return weight(a) - weight(b) || a.r - b.r })
  var picked = pool.slice(0, n)
  // Shuffled a little, so it isn't the same order every time.
  for (var i = picked.length - 1; i > 0; i--) {
    var j = Math.floor(rnd() * (i + 1))
    if (Math.abs(i - j) <= 4) { var t = picked[i]; picked[i] = picked[j]; picked[j] = t }
  }
  return picked.map(function(x) { return x.c })
}

// How many are due now, and how many you know (box 3 or more).
function summary(cards, stats, now) {
  var st = stats || {}
  var due = 0, known = 0
  cards.forEach(function(c) {
    if (isDue(st[c.key], now)) due++
    if (st[c.key] && st[c.key].box >= 3) known++
  })
  return { total: cards.length, due: due, known: known }
}

// Words for the end of a round.
function verdict(right, total) {
  if (!total) return ""
  var p = right / total
  if (p === 1) return "Perfect round. Locked in."
  if (p >= 0.8) return "Strong. Nearly there."
  if (p >= 0.6) return "Good going. The missed ones come back first next time."
  if (p >= 0.4) return "Getting there. Go again on the ones you missed."
  return "Early days. Read the page through, then go again."
}
