// Checks Quiz me: cards from toggles and glossary tables, a page and the
// pages inside it, marking cards, and which come up in a round.
// Usage (from the plugin directory): node tests/quiz.test.cjs

const assert = require("node:assert/strict");
const { load, plain } = require("./load.cjs");

const Q = load("Quiz.js");
const W = load("Workspace.js");
let passed = 0;
function check(name, fn) { fn(); passed++; }

function page(blocks, title) { return W.newPage({ title: title || "Nmap", blocks }); }

check("toggles are cards: the line the question, what's inside the answer", () => {
  const p = page([
    { type: "h2", indent: 0, html: "Flashcards" },
    { type: "toggle", indent: 0, html: "Q1: Which flag does a SYN scan?" },
    { type: "p", indent: 1, html: "<code>-sS</code>" },
    { type: "bullet", indent: 1, html: "Needs root" },
    { type: "toggle", indent: 0, html: "An empty toggle" },
  ]);
  const cards = Q.cardsOf(p);
  assert.equal(cards.length, 1);
  assert.equal(cards[0].q, "Which flag does a SYN scan?");
  assert.equal(cards[0].a, "-sS\n• Needs root");
  assert.equal(cards[0].kind, "card");
});

check("a glossary table's rows are cards; another table isn't", () => {
  const md = load("Markdown.js");
  const gloss = { type: "table", indent: 0, html: "", table: { header: true, rows: [["Term", "What it means", "Example"], ["ARP", "Maps IP to MAC", "arp -a"], ["", "no term", ""]] } };
  const budget = { type: "table", indent: 0, html: "", table: { header: true, rows: [["Item", "Planned"], ["Hotel", "€360"]] } };
  const cards = Q.cardsOf(page([gloss, budget]));
  assert.equal(cards.length, 1);
  assert.equal(cards[0].q, "ARP");
  assert.equal(cards[0].a, "Maps IP to MAC\nExample: arp -a");
  assert.equal(cards[0].kind, "term");
});

check("a page and the pages inside it, not the trash's", () => {
  const index = { pages: { a: { children: ["b", "c"] }, b: { children: ["d"] }, c: { trashed: true, children: [] }, d: { children: [] } } };
  assert.deepEqual(plain(Q.pageIds(index, "a")), ["a", "b", "d"]);
});

check("the same question twice is one card", () => {
  const t = [{ type: "toggle", indent: 0, html: "What is ARP?" }, { type: "p", indent: 1, html: "x" }];
  assert.equal(Q.cardsOfPages([page(t), page(t)]).length, 1);
});

check("right moves a card up a box and later; wrong sends it back to now", () => {
  const now = new Date(2026, 11, 15, 10);
  let s = Q.grade(null, true, now);
  assert.deepEqual(plain(s), { box: 1, due: "2026-12-16", right: 1, wrong: 0 });
  s = Q.grade(s, true, now);
  assert.equal(s.box, 2); assert.equal(s.due, "2026-12-18");
  s = Q.grade(s, false, now);
  assert.deepEqual(plain(s), { box: 0, due: "2026-12-15", right: 2, wrong: 1 });
  assert.ok(Q.isDue(s, now));
  assert.ok(!Q.isDue(Q.grade(s, true, now), now));
});

check("a round: due cards, missed ones first; with none due, the least known", () => {
  const now = new Date(2026, 11, 15);
  const cards = ["a", "b", "c", "d"].map((k) => ({ key: k, q: k, a: k }));
  const stats = { a: { box: 3, due: "2027-01-01", right: 3, wrong: 0 }, b: { box: 0, due: "2026-12-15", right: 0, wrong: 4 }, c: { box: 2, due: "2026-12-30", right: 2, wrong: 0 } };
  const r = Q.round(cards, stats, now, 20, () => 0.5);
  assert.deepEqual(r.map((c) => c.key).sort(), ["b", "d"]);
  const all = { a: stats.a, c: stats.c, b: { box: 4, due: "2027-02-01", right: 5, wrong: 0 }, d: { box: 1, due: "2026-12-20", right: 1, wrong: 0 } };
  assert.equal(Q.round(cards, all, now, 2, () => 0.5).length, 2);
  assert.deepEqual(plain(Q.summary(cards, all, now)), { total: 4, due: 0, known: 2 });
});

check("stats read back cleaned", () => {
  assert.deepEqual(plain(Q.cleanStats({ cabc: { box: 9, due: "x", right: "2" }, bad: {}, cz: null })), { cabc: { box: 5, due: "", right: 2, wrong: 0 } });
});

console.log(`quiz: ${passed} checks passed`);
