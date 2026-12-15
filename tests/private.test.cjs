// Checks private pages: the PIN kept hashed, a page and the pages in it
// private, and what commands see without them.
// Usage (from the plugin directory): node tests/private.test.cjs

const assert = require("node:assert/strict");
const { load, plain } = require("./load.cjs");

const P = load("Private.js");
const W = load("Workspace.js");
let passed = 0;
function check(name, fn) { fn(); passed++; }

check("sha256 is SHA-256", () => {
  assert.equal(P.sha256(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
  assert.equal(P.sha256("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
});

check("a PIN is kept hashed and salted, and checked", () => {
  const a = P.lockOf("4821"), b = P.lockOf("4821");
  assert.ok(P.hasLock(a) && a !== b && !a.includes("4821"));
  assert.ok(P.matches(a, "4821") && !P.matches(a, "4820") && !P.matches("", "4821"));
  assert.ok(!P.validPin("12") && !P.validPin("12a4") && P.validPin("1234"));
});

check("private: the page and the pages inside it; the index commands see has none of them", () => {
  const ix = W.cleanIndex({ pages: {
    "11111111-1111-4111-8111-111111111111": { title: "ID stuff", private: true, children: ["22222222-2222-4222-8222-222222222222"] },
    "22222222-2222-4222-8222-222222222222": { title: "Passport", parent: "11111111-1111-4111-8111-111111111111" },
    "33333333-3333-4333-8333-333333333333": { title: "CEH" },
  }, top: ["11111111-1111-4111-8111-111111111111", "33333333-3333-4333-8333-333333333333"] });
  assert.ok(W.isPrivate(ix, "22222222-2222-4222-8222-222222222222"));
  assert.ok(!W.isPrivate(ix, "33333333-3333-4333-8333-333333333333"));
  const shown = W.withoutPrivate(ix);
  assert.deepEqual(Object.keys(shown.pages), ["33333333-3333-4333-8333-333333333333"]);
  assert.deepEqual(plain(W.allPages(shown)).map((p) => p.title), ["CEH"]);
  assert.match(W.indexJson(ix), /"private": ?true/);
});

console.log(`private: ${passed} checks passed`);
