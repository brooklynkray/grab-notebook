// Checks Home's kits: what's coming up, a course's pages, the job tracker.
// Usage (from the plugin directory): node tests/kits.test.cjs

const assert = require("node:assert/strict");
const { load, plain } = require("./load.cjs");

const K = load("Kits.js");
let passed = 0;
function check(name, fn) { fn(); passed++; }

check("coming up: what to get ready for first, soonest first, past ones not", () => {
  const now = new Date(2026, 11, 15, 9);
  const occ = [
    { id: "a", title: "Dentist", start: new Date(2026, 11, 16, 15) },
    { id: "b", title: "CEH exam", start: new Date(2027, 0, 20) },
    { id: "c", title: "Gym", start: new Date(2026, 11, 14) },
    { id: "d", title: "Interview at Acme", start: new Date(2026, 11, 15, 14) },
    { id: "d", title: "Interview at Acme", start: new Date(2026, 11, 22, 14) },
  ];
  const projects = [{ id: "p", title: "Portfolio", due: "2026-12-20", status: "active" }, { id: "q", title: "Old", due: "2026-12-20", status: "done" }];
  const up = plain(K.comingUp(occ, projects, now, 3));
  assert.deepEqual(up.map((x) => [x.title, x.when]), [["Interview at Acme", "Today"], ["Portfolio due", "in 5 days"], ["CEH exam", "in 5 weeks"]]);
});

check("when", () => {
  assert.equal(K.when(0), "Today"); assert.equal(K.when(1), "Tomorrow"); assert.equal(K.when(9), "in 9 days"); assert.equal(K.when(100), "in 3 months");
});

check("a course: the hub and four pages inside it", () => {
  const c = plain(K.course("  BTL1\n "));
  assert.deepEqual(c.map((p) => [p.title, p.parent]), [["BTL1 Hub", ""], ["Course Inbox", "hub"], ["Study Notes", "hub"], ["Glossary", "hub"], ["Flashcards", "hub"]]);
  assert.match(c[4].markdown, /<details><summary>/);
  assert.match(c[3].markdown, /\| Term \| What it means \|/);
});

check("the job tracker: a board, applications in Applied", () => {
  const md = K.jobTracker(["Acme SOC Analyst", "  "]);
  assert.match(md, /```board\n## To apply\n\n## Applied\n- Acme SOC Analyst\n\n## Interview/);
});

console.log(`kits: ${passed} checks passed`);
