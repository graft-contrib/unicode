///|
priv struct TrieNode {
  children : Array[(Int32, Int32)]
  mut weight : Int32 // > 0 when terminal word entry
}

///|
priv struct PrefixTrie {
  nodes : Array[TrieNode]
}

///|
fn PrefixTrie::new() -> PrefixTrie {
  { nodes: [{ children: [], weight: 0, }], }
}

///|
fn PrefixTrie::insert(
  self : PrefixTrie,
  word : StringView,
  weight : Int32,
) -> Unit {
  if word.is_empty() || weight <= 0 {
    return
  }
  let mut cur = 0
  for ch in word {
    let cp = ch.to_int()
    let children = self.nodes[cur].children
    let mut found = -1
    for pair in children {
      if pair.0 == cp {
        found = pair.1
        break
      }
    }
    if found >= 0 {
      cur = found
    } else {
      let next = self.nodes.length()
      self.nodes.push({ children: [], weight: 0, })
      self.nodes[cur].children.push((cp, next))
      cur = next
    }
  }
  if weight > self.nodes[cur].weight {
    self.nodes[cur].weight = weight
  }
}

///|
fn PrefixTrie::match_all(
  self : PrefixTrie,
  cps : ArrayView[Int32],
  start : Int32,
  limit : Int32,
  on_match : (Int32, Int32) -> Unit,
) -> Unit {
  let mut cur = 0
  let mut pos = start
  while pos < limit {
    let cp = cps[pos]
    let children = self.nodes[cur].children
    let mut next = -1
    for pair in children {
      if pair.0 == cp {
        next = pair.1
        break
      }
    }
    if next < 0 {
      return
    }
    pos += 1
    let w = self.nodes[next].weight
    if w > 0 {
      on_match(pos, w)
    }
    cur = next
  }
}

///|
priv enum DictBacking {
  Trie(PrefixTrie)
  Datrie(DaTrie)
}

///|
/// Dictionary supporting both custom pure-MoonBit weighted prefix tries and
/// zero-copy `libdatrie` binary `.tri` files (such as `/usr/share/libthai/thbrk.tri`).
struct WordDict {
  backing : DictBacking
}

///|
/// Builds a `WordDict` from unweighted word entries (each with weight 1).
pub fn WordDict::from_words(words : Array[StringView]) -> WordDict {
  let trie = PrefixTrie::new()
  for w in words {
    trie.insert(w, 1)
  }
  { backing: Trie(trie), }
}

///|
/// Builds a `WordDict` from weighted `(word, weight)` entries for Viterbi
/// segmentation. Higher weights are preferred when segment counts tie or
/// compete closely.
pub fn WordDict::from_weighted_words(
  words : Array[(StringView, Int32)],
) -> WordDict {
  let trie = PrefixTrie::new()
  for pair in words {
    trie.insert(pair.0, pair.1)
  }
  { backing: Trie(trie), }
}

///|
/// Loads a zero-copy `WordDict` from binary `libdatrie` bytes.
/// Returns `None` on invalid magic headers or truncated/corrupted data.
pub fn WordDict::from_datrie(bytes : Bytes) -> WordDict? {
  match DaTrie::parse(bytes) {
    Some(dt) => Some({ backing: Datrie(dt), })
    None => None
  }
}

///|
fn WordDict::match_all(
  self : WordDict,
  cps : ArrayView[Int32],
  start : Int32,
  limit : Int32,
  on_match : (Int32, Int32) -> Unit,
) -> Unit {
  match self.backing {
    Trie(t) => t.match_all(cps, start, limit, on_match)
    Datrie(dt) => dt.match_all(cps, start, limit, on_match)
  }
}

///|
/// Returns `true` iff `word` is an exact entry in this dictionary.
pub fn WordDict::contains(self : WordDict, word : StringView) -> Bool {
  if word.is_empty() {
    return false
  }
  let cps : Array[Int32] = []
  for ch in word {
    cps.push(ch.to_int())
  }
  let target = cps.length()
  let mut found = false
  self.match_all(cps[:], 0, target, fn(end_idx, _) {
    if end_idx == target {
      found = true
    }
  })
  found
}

///|
/// Segments `cps[start..end]` using Viterbi / shortest-path dynamic programming
/// over the dictionary word lattice, minimizing total cost:
/// - Known word match of weight `w`: edge cost `1000 - clamp(w, 0, 500)`
/// - Unknown fallback grapheme/scalar step: edge cost `10000`
/// Never splits combining marks (`Mn`/`Mc`) from their base scalar.
/// Returns interior scalar break indices strictly inside `(start, end)`.
pub fn WordDict::segment_cps(
  self : WordDict,
  cps : ArrayView[Int32],
  start : Int32,
  end : Int32,
) -> Array[Int32] {
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > cps.length() { cps.length() } else { end }
  let len = hi - lo
  if len < 2 {
    return []
  }
  let inf : Int64 = 1_000_000_000_000_000L
  let dp_cost = Array::make(len + 1, inf)
  let dp_prev = Array::make(len + 1, -1)
  dp_cost[0] = 0L
  for i in 0..<len {
    let base_cost = dp_cost[i]
    if base_cost >= inf {
      continue
    }
    let abs_i = lo + i
    // Dictionary word edges
    self.match_all(cps, abs_i, hi, fn(abs_j, weight) {
      let j = abs_j - lo
      if j <= i || j > len {
        return
      }
      // Do not end a word right before a combining mark attached to its last char
      if abs_j < hi {
        let gc = @ucd.general_category_cp(cps[abs_j])
        if gc == Mn || gc == Mc {
          return
        }
      }
      let bonus = if weight > 500 {
        500L
      } else if weight < 0 {
        0L
      } else {
        weight.to_int64()
      }
      // Slight preference for fewer, longer real words (1000 per word minus weight bonus)
      let cand = base_cost + (1000L - bonus)
      if cand < dp_cost[j] {
        dp_cost[j] = cand
        dp_prev[j] = i
      }
    })
    // Unknown fallback hop (keeps combining marks attached to their base)
    let mut step_end = abs_i + 1
    while step_end < hi {
      let gc = @ucd.general_category_cp(cps[step_end])
      if gc == Mn || gc == Mc {
        step_end += 1
      } else {
        break
      }
    }
    let j = step_end - lo
    let fb_cand = base_cost + 10_000L
    if fb_cand < dp_cost[j] {
      dp_cost[j] = fb_cand
      dp_prev[j] = i
    }
  }
  // Backtrack optimal boundaries
  let rev : Array[Int32] = []
  let mut cur = len
  while cur > 0 {
    let p = dp_prev[cur]
    if p <= 0 {
      break
    }
    rev.push(lo + p)
    cur = p
  }
  let out : Array[Int32] = Array(capacity=rev.length())
  let mut k = rev.length() - 1
  while k >= 0 {
    out.push(rev[k])
    k -= 1
  }
  out
}

///|
/// Computes UAX #14 line breaks over `text`, breaking `SA` (Thai, Lao, Khmer,
/// Myanmar) runs using `dict` (Viterbi shortest path) when provided, or
/// orthographic syllable clustering (`se_asian_syllable_breaks`) as fallback.
pub fn line_breaks_with_dict(
  text : StringView,
  dict : WordDict?,
  options~ : @linebreak.LineBreakOptions = @linebreak.LineBreakOptions::default(),
) -> Array[(Int32, @linebreak.BreakKind)] {
  match dict {
    Some(d) =>
      @linebreak.line_breaks_with_sa_breaker(text, options~, fn(
        cps,
        run_start,
        run_end,
      ) {
        let breaks = d.segment_cps(cps, run_start, run_end)
        if breaks.is_empty() {
          se_asian_syllable_breaks(cps, run_start, run_end)
        } else {
          breaks
        }
      })
    None =>
      @linebreak.line_breaks_with_sa_breaker(
        text,
        options~,
        se_asian_syllable_breaks,
      )
  }
}
