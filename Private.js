// Private.js - private pages' PIN: kept as a salted SHA-256 ("salt:hash", in
// the settings), never the PIN itself.
//
// Private pages are a screen, not a safe: their files are plain JSON in the
// notes folder like every page's. In the window they're hidden behind the
// PIN (shown again after 10 minutes, or when the window closes); agents and
// commands don't read them, and they're left out of search, the Library
// and the Markdown copy.
.pragma library

var RELOCK_MS = 10 * 60 * 1000

function sha256(ascii) {
  function rightRotate(v, n) { return (v >>> n) | (v << (32 - n)) }
  var maxWord = Math.pow(2, 32)
  var result = ""
  var words = []
  var asciiBitLength = ascii.length * 8
  var hash = [], k = []
  var primeCounter = 0
  var isComposite = {}
  for (var candidate = 2; primeCounter < 64; candidate++) {
    if (!isComposite[candidate]) {
      for (var i = 0; i < 313; i += candidate) isComposite[i] = candidate
      hash[primeCounter] = (Math.pow(candidate, 0.5) * maxWord) | 0
      k[primeCounter++] = (Math.pow(candidate, 1 / 3) * maxWord) | 0
    }
  }
  hash = hash.slice(0, 8)
  ascii += "\x80"
  while (ascii.length % 64 - 56) ascii += "\x00"
  for (i = 0; i < ascii.length; i++) {
    var j = ascii.charCodeAt(i)
    words[i >> 2] |= j << ((3 - i) % 4) * 8
  }
  words[words.length] = ((asciiBitLength / maxWord) | 0)
  words[words.length] = (asciiBitLength)
  for (j = 0; j < words.length;) {
    var w = words.slice(j, j += 16)
    var oldHash = hash
    hash = hash.slice(0, 8)
    for (i = 0; i < 64; i++) {
      var w15 = w[i - 15], w2 = w[i - 2]
      var a = hash[0], e = hash[4]
      var temp1 = hash[7] + (rightRotate(e, 6) ^ rightRotate(e, 11) ^ rightRotate(e, 25)) + ((e & hash[5]) ^ ((~e) & hash[6])) + k[i]
        + (w[i] = (i < 16) ? w[i] : (w[i - 16] + (rightRotate(w15, 7) ^ rightRotate(w15, 18) ^ (w15 >>> 3)) + w[i - 7] + (rightRotate(w2, 17) ^ rightRotate(w2, 19) ^ (w2 >>> 10))) | 0)
      var temp2 = (rightRotate(a, 2) ^ rightRotate(a, 13) ^ rightRotate(a, 22)) + ((a & hash[1]) ^ (a & hash[2]) ^ (hash[1] & hash[2]))
      hash = [(temp1 + temp2) | 0].concat(hash)
      hash[4] = (hash[4] + temp1) | 0
    }
    for (i = 0; i < 8; i++) hash[i] = (hash[i] + oldHash[i]) | 0
  }
  for (i = 0; i < 8; i++) for (j = 3; j + 1; j--) { var b = (hash[i] >> (j * 8)) & 255; result += ((b < 16) ? "0" : "") + b.toString(16) }
  return result
}

// A PIN: 4 to 12 digits.
function validPin(pin) { return /^[0-9]{4,12}$/.test(String(pin || "")) }

function salt(random) {
  var r = random || Math.random
  var s = ""
  for (var i = 0; i < 12; i++) s += "abcdefghijklmnopqrstuvwxyz0123456789"[Math.floor(r() * 36)]
  return s
}

// What's kept for a PIN: "salt:hash" (the hash cut to 48 characters).
function lockOf(pin, random) {
  var s = salt(random)
  return s + ":" + sha256(s + ":" + pin).slice(0, 48)
}

function matches(lock, pin) {
  var m = /^([a-z0-9]{12}):([0-9a-f]{48})$/.exec(String(lock || ""))
  return !!m && validPin(pin) && sha256(m[1] + ":" + pin).slice(0, 48) === m[2]
}

function hasLock(lock) { return /^[a-z0-9]{12}:[0-9a-f]{48}$/.test(String(lock || "")) }
