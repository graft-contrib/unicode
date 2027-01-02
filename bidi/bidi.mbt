///|
const MAX_DEPTH : Int32 = 125

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) enum BaseDirection {
  Auto
  Ltr
  Rtl
}

///|
#derive(Eq, Hash, @debug.Debug)
enum OverrideStatus {
  Neutral
  LeftToRight
  RightToLeft
}

///|
#derive(Eq, Hash, @debug.Debug)
struct StatusEntry {
  level : Int32
  override_status : OverrideStatus
  isolate_status : Bool
}

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) struct VisualRun {
  /// Inclusive logical start index in the paragraph scalar array.
  start : Int32
  /// Exclusive logical end index in the paragraph scalar array.
  end : Int32
  /// Resolved embedding level (even = LTR, odd = RTL).
  level : Int32
}

///|
pub fn VisualRun::is_rtl(self : VisualRun) -> Bool {
  (self.level & 1) == 1
}

///|
pub struct ParagraphBidi {
  base_level : Int32
  is_pure_ltr : Bool
  levels : Array[Int32]
  priv orig_classes : Array[@ucd.BidiClass]
  /// Pre-L1 resolved classes (retained for per-line L1 reset on wrapped lines).
  priv resolved_classes : Array[@ucd.BidiClass]
  priv scalar_count : Int32
  priv utf16_len : Int32
  /// Scalar index -> UTF-16 code unit offset (length `scalar_count + 1`).
  /// Empty when 1:1 with UTF-16 (pure BMP or pure-LTR fast path).
  priv scalar_to_utf16 : Array[Int32]
}

///|
/// Zero-allocation check whether `text` contains only code units `< 0x0590`
/// (ASCII, Latin-1, Latin Extended, Greek, Cyrillic, Armenian — zero RTL or
/// BiDi formatting characters exist below U+0590).
pub fn is_pure_ltr_str(text : StringView) -> Bool {
  let len = text.length()
  for i in 0..<len {
    if text.code_unit_at(i).to_int() >= 0x0590 {
      return false
    }
  }
  true
}

///|
fn ParagraphBidi::is_fast_ltr(self : ParagraphBidi) -> Bool {
  self.is_pure_ltr && self.orig_classes.is_empty()
}

///|
pub fn ParagraphBidi::level_at(self : ParagraphBidi, idx : Int32) -> Int32 {
  if self.is_fast_ltr() {
    0
  } else {
    self.levels[idx]
  }
}

///|
fn ParagraphBidi::u16_to_scalar(self : ParagraphBidi, u16_off : Int32) -> Int32 {
  if u16_off <= 0 {
    return 0
  }
  if self.scalar_to_utf16.is_empty() {
    return if u16_off > self.scalar_count { self.scalar_count } else { u16_off }
  }
  let n = self.scalar_count
  let mut lo = 0
  let mut hi = n
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if self.scalar_to_utf16[mid] < u16_off {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
fn ParagraphBidi::scalar_to_u16(self : ParagraphBidi, s_idx : Int32) -> Int32 {
  if s_idx <= 0 {
    return 0
  }
  if self.scalar_to_utf16.is_empty() {
    return if s_idx > self.utf16_len { self.utf16_len } else { s_idx }
  }
  if s_idx >= self.scalar_to_utf16.length() {
    self.utf16_len
  } else {
    self.scalar_to_utf16[s_idx]
  }
}

///|
fn is_removed_by_x9(bc : @ucd.BidiClass) -> Bool {
  match bc {
    RLE | LRE | RLO | LRO | PDF | BN => true
    _ => false
  }
}

///|
fn is_isolate_initiator(bc : @ucd.BidiClass) -> Bool {
  match bc {
    LRI | RLI | FSI => true
    _ => false
  }
}

///|
fn is_strong_for_p2(bc : @ucd.BidiClass) -> Bool {
  bc == L || bc == R || bc == AL
}

///|
fn level_to_dir(level : Int32) -> @ucd.BidiClass {
  if (level & 1) == 0 {
    L
  } else {
    R
  }
}

///|
fn least_greater_odd(level : Int32) -> Int32 {
  (level + 1) | 1
}

///|
fn least_greater_even(level : Int32) -> Int32 {
  (level + 2) & (0x7FFFFFFF ^ 1)
}

///|
/// Computes P2/P3 paragraph base level from `classes[start..end]`.
fn compute_base_level_from_classes(
  classes : Array[@ucd.BidiClass],
  start : Int32,
  end : Int32,
  base_dir : BaseDirection,
) -> Int32 {
  match base_dir {
    Ltr => return 0
    Rtl => return 1
    Auto => ()
  }
  let mut i = start
  let mut depth = 0
  while i < end {
    let bc = classes[i]
    if is_isolate_initiator(bc) {
      depth += 1
    } else if bc == PDI && depth > 0 {
      depth -= 1
    } else if depth == 0 && is_strong_for_p2(bc) {
      return if bc == R || bc == AL { 1 } else { 0 }
    }
    i += 1
  }
  0
}

///|
fn build_isolate_matches(
  classes : Array[@ucd.BidiClass],
) -> (Array[Int32], Array[Int32]) {
  let n = classes.length()
  let open_to_close = Array::make(n, -1)
  let close_to_open = Array::make(n, -1)
  let stack : Array[Int32] = []
  for i in 0..<n {
    let bc = classes[i]
    if is_isolate_initiator(bc) {
      stack.push(i)
    } else if bc == PDI && !stack.is_empty() {
      match stack.pop() {
        Some(open_idx) => {
          open_to_close[open_idx] = i
          close_to_open[i] = open_idx
        }
        None => ()
      }
    }
  }
  (open_to_close, close_to_open)
}

///|
/// Core UAX #9 paragraph solver operating directly on `BidiClass` array.
/// When `cps` is `Some`, N0 paired bracket algorithm runs using Unicode
/// `BidiBrackets.txt` data (with canonical equivalence for U+2329/U+3008 etc.).
/// When `cps` is `None`, N0 is skipped (matching `BidiTest.txt` specification).
pub fn resolve_paragraph_classes(
  orig_classes : ArrayView[@ucd.BidiClass],
  base_dir~ : BaseDirection = Auto,
  cps? : ArrayView[Int32],
) -> ParagraphBidi {
  let n = orig_classes.length()
  if n == 0 {
    let base_level = match base_dir {
      Rtl => 1
      _ => 0
    }
    return {
      base_level,
      is_pure_ltr: base_level == 0,
      levels: [],
      orig_classes: [],
      resolved_classes: [],
      scalar_count: 0,
      utf16_len: 0,
      scalar_to_utf16: [],
    }
  }
  // Zero-alloc pure-LTR fast path check
  if base_dir != Rtl {
    let mut needs_bidi = false
    for i in 0..<n {
      match orig_classes[i] {
        R | AL | AN | RLE | LRE | RLO | LRO | PDF | LRI | RLI | FSI | PDI => {
          needs_bidi = true
          break
        }
        _ => ()
      }
    }
    if !needs_bidi {
      let levels = Array::make(n, 0)
      let orig = Array(capacity=n)
      let res = Array(capacity=n)
      for i in 0..<n {
        let c = orig_classes[i]
        orig.push(c)
        res.push(c)
      }
      return {
        base_level: 0,
        is_pure_ltr: true,
        levels,
        orig_classes: orig,
        resolved_classes: res,
        scalar_count: n,
        utf16_len: n,
        scalar_to_utf16: [],
      }
    }
  }
  let orig : Array[@ucd.BidiClass] = Array(capacity=n)
  let work : Array[@ucd.BidiClass] = Array(capacity=n)
  let mut has_isolate = false
  for i in 0..<n {
    let c = orig_classes[i]
    orig.push(c)
    work.push(c)
    if is_isolate_initiator(c) || c == PDI {
      has_isolate = true
    }
  }
  let base_level = compute_base_level_from_classes(orig, 0, n, base_dir)
  let (iso_open_to_close, iso_close_to_open) = if has_isolate {
    build_isolate_matches(orig)
  } else {
    ([], [])
  }
  // X1–X8: Explicit levels and directions
  let levels = Array::make(n, base_level)
  let stack : Array[StatusEntry] = [
    { level: base_level, override_status: Neutral, isolate_status: false, },
  ]
  let mut overflow_isolate_count = 0
  let mut overflow_embedding_count = 0
  let mut valid_isolate_count = 0
  for i in 0..<n {
    let bc = orig[i]
    let top = stack[stack.length() - 1]
    match bc {
      RLE => {
        let next_lvl = least_greater_odd(top.level)
        if next_lvl <= MAX_DEPTH &&
          overflow_isolate_count == 0 &&
          overflow_embedding_count == 0 {
          stack.push({
            level: next_lvl,
            override_status: Neutral,
            isolate_status: false,
          })
        } else if overflow_isolate_count == 0 {
          overflow_embedding_count += 1
        }
        levels[i] = top.level
      }
      LRE => {
        let next_lvl = least_greater_even(top.level)
        if next_lvl <= MAX_DEPTH &&
          overflow_isolate_count == 0 &&
          overflow_embedding_count == 0 {
          stack.push({
            level: next_lvl,
            override_status: Neutral,
            isolate_status: false,
          })
        } else if overflow_isolate_count == 0 {
          overflow_embedding_count += 1
        }
        levels[i] = top.level
      }
      RLO => {
        let next_lvl = least_greater_odd(top.level)
        if next_lvl <= MAX_DEPTH &&
          overflow_isolate_count == 0 &&
          overflow_embedding_count == 0 {
          stack.push({
            level: next_lvl,
            override_status: RightToLeft,
            isolate_status: false,
          })
        } else if overflow_isolate_count == 0 {
          overflow_embedding_count += 1
        }
        levels[i] = top.level
      }
      LRO => {
        let next_lvl = least_greater_even(top.level)
        if next_lvl <= MAX_DEPTH &&
          overflow_isolate_count == 0 &&
          overflow_embedding_count == 0 {
          stack.push({
            level: next_lvl,
            override_status: LeftToRight,
            isolate_status: false,
          })
        } else if overflow_isolate_count == 0 {
          overflow_embedding_count += 1
        }
        levels[i] = top.level
      }
      RLI | LRI | FSI => {
        let eff_bc = if bc == FSI {
          let match_end = if has_isolate && iso_open_to_close[i] >= 0 {
            iso_open_to_close[i]
          } else {
            n
          }
          let sub_lvl = compute_base_level_from_classes(
            orig,
            i + 1,
            match_end,
            Auto,
          )
          if sub_lvl == 1 {
            @ucd.BidiClass::RLI
          } else {
            @ucd.BidiClass::LRI
          }
        } else {
          bc
        }
        levels[i] = top.level
        if top.override_status == LeftToRight {
          work[i] = L
        } else if top.override_status == RightToLeft {
          work[i] = R
        }
        let next_lvl = if eff_bc == RLI {
          least_greater_odd(top.level)
        } else {
          least_greater_even(top.level)
        }
        if next_lvl <= MAX_DEPTH &&
          overflow_isolate_count == 0 &&
          overflow_embedding_count == 0 {
          valid_isolate_count += 1
          stack.push({
            level: next_lvl,
            override_status: Neutral,
            isolate_status: true,
          })
        } else {
          overflow_isolate_count += 1
        }
      }
      PDI => {
        if overflow_isolate_count > 0 {
          overflow_isolate_count -= 1
        } else if valid_isolate_count > 0 {
          overflow_embedding_count = 0
          while stack.length() > 1 && !stack[stack.length() - 1].isolate_status {
            let _ = stack.pop()
          }
          if stack.length() > 1 {
            let _ = stack.pop()
          }
          valid_isolate_count -= 1
        }
        let cur_top = stack[stack.length() - 1]
        levels[i] = cur_top.level
        if cur_top.override_status == LeftToRight {
          work[i] = L
        } else if cur_top.override_status == RightToLeft {
          work[i] = R
        }
      }
      PDF => {
        if overflow_isolate_count > 0 {
          ()
        } else if overflow_embedding_count > 0 {
          overflow_embedding_count -= 1
        } else if stack.length() > 1 && !top.isolate_status {
          let _ = stack.pop()
        }
        levels[i] = stack[stack.length() - 1].level
      }
      B => levels[i] = base_level
      _ => {
        levels[i] = top.level
        if top.override_status == LeftToRight {
          work[i] = L
        } else if top.override_status == RightToLeft {
          work[i] = R
        }
      }
    }
  }
  // X10: Snapshot explicit embedding levels for sos/eos computation (I1/I2 must not affect neighbor sos/eos)
  let emb_levels : Array[Int32] = Array(capacity=n)
  for lv in levels {
    emb_levels.push(lv)
  }
  // Build level runs (ignoring X9-removed characters) and isolating run sequences
  let run_starts : Array[Int32] = []
  let run_ends : Array[Int32] = [] // indices into non-removed list
  let active_pos : Array[Int32] = []
  for i in 0..<n {
    if !is_removed_by_x9(orig[i]) {
      active_pos.push(i)
    }
  }
  let m = active_pos.length()
  if m == 0 {
    return {
      base_level,
      is_pure_ltr: base_level == 0,
      levels,
      orig_classes: orig,
      resolved_classes: work,
      scalar_count: n,
      utf16_len: n,
      scalar_to_utf16: [],
    }
  }
  let pos_to_run = Array::make(n, -1)
  let mut r_start = 0
  let mut cur_lvl = levels[active_pos[0]]
  for k in 1..<m {
    let lv = levels[active_pos[k]]
    if lv != cur_lvl {
      let rid = run_starts.length()
      run_starts.push(r_start)
      run_ends.push(k)
      for j in r_start..<k {
        pos_to_run[active_pos[j]] = rid
      }
      r_start = k
      cur_lvl = lv
    }
  }
  let last_rid = run_starts.length()
  run_starts.push(r_start)
  run_ends.push(m)
  for j in r_start..<m {
    pos_to_run[active_pos[j]] = last_rid
  }
  let num_runs = run_starts.length()
  // Link isolating run sequences using matched isolate initiator -> PDI
  let run_next = Array::make(num_runs, -1)
  let run_has_prev = Array::make(num_runs, false)
  if has_isolate {
    for rid in 0..<num_runs {
      let last_pos = active_pos[run_ends[rid] - 1]
      if is_isolate_initiator(orig[last_pos]) {
        let pdi = iso_open_to_close[last_pos]
        if pdi >= 0 && !is_removed_by_x9(orig[pdi]) {
          let next_rid = pos_to_run[pdi]
          if next_rid >= 0 {
            run_next[rid] = next_rid
            run_has_prev[next_rid] = true
          }
        }
      }
    }
  }
  // Collect sequences and apply W1–W7, N0, N1–N2, I1–I2 to each sequence
  for rid in 0..<num_runs {
    if run_has_prev[rid] {
      continue
    }
    let seq : Array[Int32] = []
    let mut cur_r = rid
    let mut first_run_end_pos = -1
    let mut last_run_start_pos = -1
    while cur_r >= 0 {
      let rs = run_starts[cur_r]
      let re = run_ends[cur_r]
      if first_run_end_pos < 0 {
        first_run_end_pos = active_pos[re - 1]
      }
      last_run_start_pos = active_pos[rs]
      for k in rs..<re {
        seq.push(active_pos[k])
      }
      cur_r = run_next[cur_r]
    }
    let seq_level = levels[seq[0]]
    // Compute sos (preceding level before seq[0], ignoring X9 removed)
    let mut prev_pos = seq[0] - 1
    while prev_pos >= 0 && is_removed_by_x9(orig[prev_pos]) {
      prev_pos -= 1
    }
    let start_level = if prev_pos >= 0 {
      emb_levels[prev_pos]
    } else {
      base_level
    }
    let sos = level_to_dir(
      if start_level > seq_level {
        start_level
      } else {
        seq_level
      },
    )
    // Compute eos (following level after seq.last, unless sequence ends in unmatched isolate initiator)
    let last_pos = seq[seq.length() - 1]
    let end_level = if is_isolate_initiator(orig[last_pos]) &&
      (!has_isolate || iso_open_to_close[last_pos] < 0) {
      base_level
    } else {
      let mut nxt_pos = last_pos + 1
      while nxt_pos < n && is_removed_by_x9(orig[nxt_pos]) {
        nxt_pos += 1
      }
      if nxt_pos < n {
        emb_levels[nxt_pos]
      } else {
        base_level
      }
    }
    let eos = level_to_dir(
      if end_level > seq_level {
        end_level
      } else {
        seq_level
      },
    )
    let _ = first_run_end_pos
    let _ = last_run_start_pos
    let _ = iso_close_to_open
    resolve_isolating_run(seq, orig, work, levels, seq_level, sos, eos, cps)
  }
  {
    base_level,
    is_pure_ltr: false,
    levels,
    orig_classes: orig,
    resolved_classes: work,
    scalar_count: n,
    utf16_len: n,
    scalar_to_utf16: [],
  }
}

///|
fn canonical_bracket_cp(cp : Int32) -> Int32 {
  match cp {
    0x2329 => 0x3008
    0x232A => 0x3009
    _ => cp
  }
}

///|
fn resolve_isolating_run(
  seq : Array[Int32],
  orig : Array[@ucd.BidiClass],
  work : Array[@ucd.BidiClass],
  levels : Array[Int32],
  seq_level : Int32,
  sos : @ucd.BidiClass,
  eos : @ucd.BidiClass,
  cps : ArrayView[Int32]?,
) -> Unit {
  let len = seq.length()
  // W1: NSM -> type of previous character (or sos)
  let mut prev_t = sos
  for i in 0..<len {
    let p = seq[i]
    let t = work[p]
    if t == NSM {
      let replacement = match prev_t {
        LRI | RLI | FSI | PDI => @ucd.BidiClass::ON
        _ => prev_t
      }
      work[p] = replacement
      prev_t = replacement
    } else {
      prev_t = t
    }
  }
  // W2: EN -> AN if last strong type was AL
  let mut last_strong = sos
  for i in 0..<len {
    let p = seq[i]
    let t = work[p]
    if t == L || t == R || t == AL {
      last_strong = t
    } else if t == EN && last_strong == AL {
      work[p] = AN
    }
  }
  // W3: AL -> R
  for i in 0..<len {
    let p = seq[i]
    if work[p] == AL {
      work[p] = R
    }
  }
  // W4: single ES between ENs -> EN; single CS between ENs/ANs -> same
  for i in 1..<(len - 1) {
    let p = seq[i]
    let t = work[p]
    if t == ES {
      if work[seq[i - 1]] == EN && work[seq[i + 1]] == EN {
        work[p] = EN
      }
    } else if t == CS {
      let lt = work[seq[i - 1]]
      let rt = work[seq[i + 1]]
      if lt == EN && rt == EN {
        work[p] = EN
      } else if lt == AN && rt == AN {
        work[p] = AN
      }
    }
  }
  // W5: sequence of ET adjacent to EN -> EN
  let mut i = 0
  while i < len {
    if work[seq[i]] == ET {
      let start = i
      while i < len && work[seq[i]] == ET {
        i += 1
      }
      let left_en = start > 0 && work[seq[start - 1]] == EN
      let right_en = i < len && work[seq[i]] == EN
      if left_en || right_en {
        for j in start..<i {
          work[seq[j]] = EN
        }
      }
    } else {
      i += 1
    }
  }
  // W6: separators and terminators -> ON
  for k in 0..<len {
    let p = seq[k]
    match work[p] {
      ES | ET | CS => work[p] = ON
      _ => ()
    }
  }
  // W7: EN -> L if previous strong type (or sos) is L
  let mut prev_strong = sos
  for k in 0..<len {
    let p = seq[k]
    let t = work[p]
    if t == L || t == R {
      prev_strong = t
    } else if t == EN && prev_strong == L {
      work[p] = L
    }
  }
  // N0: Paired Bracket Algorithm (BD16 + N0)
  match cps {
    Some(cp_arr) => {
      let open_stack : Array[(Int32, Int32)] = [] // (seq_idx, canonical_close_cp)
      let pairs : Array[(Int32, Int32)] = []
      for k in 0..<len {
        let p = seq[k]
        if work[p] != ON {
          continue
        }
        let cp = cp_arr[p]
        match @ucd.bidi_bracket_type_cp(cp) {
          Open => {
            if open_stack.length() >= 63 {
              break
            }
            match @ucd.bidi_paired_bracket_cp(cp) {
              Some(close_cp) =>
                open_stack.push((k, canonical_bracket_cp(close_cp)))
              None => ()
            }
          }
          Close => {
            let canon = canonical_bracket_cp(cp)
            let mut j = open_stack.length() - 1
            while j >= 0 {
              if open_stack[j].1 == canon {
                pairs.push((open_stack[j].0, k))
                while open_stack.length() > j {
                  let _ = open_stack.pop()
                }
                break
              }
              j -= 1
            }
          }
          None => ()
        }
      }
      if !pairs.is_empty() {
        pairs.sort_by(fn(a, b) { a.0 - b.0 })
        let emb_dir = level_to_dir(seq_level)
        let opp_dir = if emb_dir == L {
          @ucd.BidiClass::R
        } else {
          @ucd.BidiClass::L
        }
        for pair in pairs {
          let (oi, ci) = pair
          let mut found_emb = false
          let mut found_opp = false
          for k in (oi + 1)..<ci {
            let t = work[seq[k]]
            let eff_strong = if t == EN || t == AN {
              @ucd.BidiClass::R
            } else {
              t
            }
            if eff_strong == emb_dir {
              found_emb = true
              break
            } else if eff_strong == opp_dir {
              found_opp = true
            }
          }
          let set_dir : @ucd.BidiClass? = if found_emb {
            Some(emb_dir)
          } else if found_opp {
            let mut prev_dir = sos
            let mut j = oi - 1
            while j >= 0 {
              let t = work[seq[j]]
              let eff_strong = if t == EN || t == AN {
                @ucd.BidiClass::R
              } else {
                t
              }
              if eff_strong == L || eff_strong == R {
                prev_dir = eff_strong
                break
              }
              j -= 1
            }
            if prev_dir == opp_dir {
              Some(opp_dir)
            } else {
              Some(emb_dir)
            }
          } else {
            None
          }
          match set_dir {
            Some(d) => {
              work[seq[oi]] = d
              work[seq[ci]] = d
              // N0c: NSMs (original class before W1) immediately following either bracket take the resolved direction
              let mut k1 = oi + 1
              while k1 < len && orig[seq[k1]] == NSM {
                work[seq[k1]] = d
                k1 += 1
              }
              let mut k2 = ci + 1
              while k2 < len && orig[seq[k2]] == NSM {
                work[seq[k2]] = d
                k2 += 1
              }
            }
            None => ()
          }
        }
      }
    }
    None => ()
  }
  // N1 & N2: Neutral and isolate formatting types
  let is_ni = fn(t : @ucd.BidiClass) -> Bool {
    match t {
      B | S | WS | ON | FSI | LRI | RLI | PDI => true
      _ => false
    }
  }
  let ni_strong = fn(t : @ucd.BidiClass) -> @ucd.BidiClass {
    match t {
      EN | AN => R
      _ => t
    }
  }
  let emb = level_to_dir(seq_level)
  let mut k = 0
  while k < len {
    if is_ni(work[seq[k]]) {
      let start = k
      while k < len && is_ni(work[seq[k]]) {
        k += 1
      }
      let left = if start > 0 { ni_strong(work[seq[start - 1]]) } else { sos }
      let right = if k < len { ni_strong(work[seq[k]]) } else { eos }
      let resolved = if left == right { left } else { emb }
      for j in start..<k {
        work[seq[j]] = resolved
      }
    } else {
      k += 1
    }
  }
  // I1 & I2: Implicit levels
  for idx in 0..<len {
    let p = seq[idx]
    let t = work[p]
    let lv = levels[p]
    if (lv & 1) == 0 {
      if t == R {
        levels[p] = lv + 1
      } else if t == AN || t == EN {
        levels[p] = lv + 2
      }
    } else if t == L || t == EN || t == AN {
      levels[p] = lv + 1
    }
  }
}

///|
/// Resolves UAX #9 paragraph levels over a slice of Unicode scalar values.
pub fn resolve_paragraph_cps(
  cps : ArrayView[Int32],
  base_dir~ : BaseDirection = Auto,
) -> ParagraphBidi {
  let n = cps.length()
  let classes : Array[@ucd.BidiClass] = Array(capacity=n)
  for cp in cps {
    classes.push(@ucd.bidi_class_cp(cp))
  }
  resolve_paragraph_classes(classes[:], base_dir~, cps~)
}

///|
/// Resolves UAX #9 paragraph levels over a `StringView`.
/// Uses a zero-allocation fast path for pure-LTR strings (`cp < 0x0590`) when
/// `base_dir` is `Auto` or `Ltr`.
pub fn resolve_paragraph(
  text : StringView,
  base_dir~ : BaseDirection = Auto,
) -> ParagraphBidi {
  let len = text.length()
  if base_dir != Rtl && is_pure_ltr_str(text) {
    return {
      base_level: 0,
      is_pure_ltr: true,
      levels: [],
      orig_classes: [],
      resolved_classes: [],
      scalar_count: len,
      utf16_len: len,
      scalar_to_utf16: [],
    }
  }
  let cps : Array[Int32] = Array(capacity=len)
  let mut has_non_bmp = false
  for ch in text {
    let cp = ch.to_int()
    if cp > 0xFFFF {
      has_non_bmp = true
    }
    cps.push(cp)
  }
  let res = resolve_paragraph_cps(cps[:], base_dir~)
  if !has_non_bmp {
    return { ..res, scalar_count: cps.length(), utf16_len: len, }
  }
  let map : Array[Int32] = Array(capacity=cps.length() + 1)
  let mut off = 0
  for cp in cps {
    map.push(off)
    off += if cp > 0xFFFF { 2 } else { 1 }
  }
  map.push(off)
  { ..res, scalar_count: cps.length(), utf16_len: off, scalar_to_utf16: map, }
}

///|
/// Applies UAX #9 Rule L1 to a single wrapped visual line `[start, end)` and
/// returns the per-line adjusted embedding levels (length `end - start`).
pub fn ParagraphBidi::line_levels(
  self : ParagraphBidi,
  start : Int32,
  end : Int32,
) -> Array[Int32] {
  let len = end - start
  if len <= 0 {
    return []
  }
  if self.is_fast_ltr() {
    return Array::make(len, 0)
  }
  let out : Array[Int32] = Array(capacity=len)
  for i in start..<end {
    let c = self.orig_classes[i]
    if c == B || c == S {
      out.push(self.base_level)
    } else {
      out.push(self.levels[i])
    }
  }
  // Reset any sequence of WS / isolate formatting / removed X9 chars preceding B, S, or end-of-line
  let is_l1_resettable = fn(c : @ucd.BidiClass) -> Bool {
    match c {
      WS | FSI | LRI | RLI | PDI | RLE | LRE | RLO | LRO | PDF | BN => true
      _ => false
    }
  }
  let mut j = len - 1
  while j >= 0 && is_l1_resettable(self.orig_classes[start + j]) {
    out[j] = self.base_level
    j -= 1
  }
  for k in 0..<len {
    let c = self.orig_classes[start + k]
    if c == B || c == S {
      let mut m = k - 1
      while m >= 0 && is_l1_resettable(self.orig_classes[start + m]) {
        out[m] = self.base_level
        m -= 1
      }
    }
  }
  out
}

///|
/// Applies UAX #9 Rules L1 and L2 to logical range `[start, end)`, returning
/// visual order indices relative to the paragraph (or omitting X9-removed
/// characters when `omit_x9` is true).
pub fn ParagraphBidi::reorder_line(
  self : ParagraphBidi,
  start : Int32,
  end : Int32,
  omit_x9~ : Bool = false,
) -> Array[Int32] {
  let len = end - start
  if len <= 0 {
    return []
  }
  if self.is_fast_ltr() {
    let out : Array[Int32] = Array(capacity=len)
    for k in 0..<len {
      out.push(start + k)
    }
    return out
  }
  let line_lv = self.line_levels(start, end)
  let indices : Array[Int32] = Array(capacity=len)
  let lv : Array[Int32] = Array(capacity=len)
  for k in 0..<len {
    let idx = start + k
    if omit_x9 && is_removed_by_x9(self.orig_classes[idx]) {
      continue
    }
    indices.push(idx)
    lv.push(line_lv[k])
  }
  let m = indices.length()
  if m <= 1 {
    return indices
  }
  let mut max_lvl = 0
  let mut min_odd = 128
  for v in lv {
    if v > max_lvl {
      max_lvl = v
    }
    if (v & 1) == 1 && v < min_odd {
      min_odd = v
    }
  }
  if min_odd > max_lvl {
    return indices
  }
  let mut cur = max_lvl
  while cur >= min_odd {
    let mut i = 0
    while i < m {
      if lv[i] >= cur {
        let s = i
        while i < m && lv[i] >= cur {
          i += 1
        }
        // Reverse [s, i)
        let mut lo = s
        let mut hi = i - 1
        while lo < hi {
          let tmp_idx = indices[lo]
          indices[lo] = indices[hi]
          indices[hi] = tmp_idx
          let tmp_lv = lv[lo]
          lv[lo] = lv[hi]
          lv[hi] = tmp_lv
          lo += 1
          hi -= 1
        }
      } else {
        i += 1
      }
    }
    cur -= 1
  }
  indices
}

///|
/// Groups a wrapped line `[start, end)` into contiguous visual runs in display
/// order (left-to-right), after applying UAX #9 L1 and L2.
pub fn ParagraphBidi::visual_runs(
  self : ParagraphBidi,
  start : Int32,
  end : Int32,
) -> Array[VisualRun] {
  let len = end - start
  if len <= 0 {
    return []
  }
  if self.is_fast_ltr() {
    return [{ start, end, level: 0, }]
  }
  let line_lv = self.line_levels(start, end)
  // Prevent X9-removed format controls from splitting adjacent runs during L2 reordering
  let eff_lv : Array[Int32] = Array(capacity=len)
  let mut last_non_x9 : Int32 = -1
  for k in 0..<len {
    if !is_removed_by_x9(self.orig_classes[start + k]) {
      last_non_x9 = line_lv[k]
    }
    eff_lv.push(if last_non_x9 >= 0 { last_non_x9 } else { line_lv[k] })
  }
  let mut first_non_x9 : Int32 = -1
  for k in 0..<len {
    if !is_removed_by_x9(self.orig_classes[start + k]) {
      first_non_x9 = line_lv[k]
      break
    }
  }
  if first_non_x9 >= 0 {
    for k in 0..<len {
      if is_removed_by_x9(self.orig_classes[start + k]) {
        eff_lv[k] = first_non_x9
      } else {
        break
      }
    }
  }
  let runs : Array[VisualRun] = []
  let mut cur_start = start
  let mut cur_lvl = eff_lv[0]
  for k in 1..<len {
    if eff_lv[k] != cur_lvl {
      runs.push({ start: cur_start, end: start + k, level: cur_lvl, })
      cur_start = start + k
      cur_lvl = eff_lv[k]
    }
  }
  runs.push({ start: cur_start, end, level: cur_lvl, })
  let m = runs.length()
  let mut max_lvl = 0
  let mut min_odd = 128
  for r in runs {
    if r.level > max_lvl {
      max_lvl = r.level
    }
    if (r.level & 1) == 1 && r.level < min_odd {
      min_odd = r.level
    }
  }
  if min_odd <= max_lvl {
    let mut cur = max_lvl
    while cur >= min_odd {
      let mut i = 0
      while i < m {
        if runs[i].level >= cur {
          let s = i
          while i < m && runs[i].level >= cur {
            i += 1
          }
          let mut lo = s
          let mut hi = i - 1
          while lo < hi {
            let tmp = runs[lo]
            runs[lo] = runs[hi]
            runs[hi] = tmp
            lo += 1
            hi -= 1
          }
        } else {
          i += 1
        }
      }
      cur -= 1
    }
  }
  runs
}

///|
/// UAX #9 Rule L4 helper: returns the mirrored glyph for `ch` when its resolved
/// embedding level is odd (RTL), or `ch` unchanged otherwise.
pub fn mirror_if_rtl(ch : Char, level : Int32) -> Char {
  if (level & 1) == 1 {
    match @ucd.bidi_mirroring_glyph(ch) {
      Some(m) => m
      None => ch
    }
  } else {
    ch
  }
}

///|
/// Groups a wrapped line `[start_u16, end_u16)` into contiguous visual runs
/// with UTF-16 code unit `[start, end)` offsets directly usable for `StringView`
/// slicing.
pub fn ParagraphBidi::visual_runs_utf16(
  self : ParagraphBidi,
  start_u16 : Int32,
  end_u16 : Int32,
) -> Array[VisualRun] {
  if end_u16 <= start_u16 {
    return []
  }
  if self.is_fast_ltr() {
    return [{ start: start_u16, end: end_u16, level: 0, }]
  }
  let s_start = self.u16_to_scalar(start_u16)
  let s_end = self.u16_to_scalar(end_u16)
  let runs = self.visual_runs(s_start, s_end)
  if self.scalar_to_utf16.is_empty() {
    return runs
  }
  let out : Array[VisualRun] = Array(capacity=runs.length())
  for r in runs {
    out.push({
      start: self.scalar_to_u16(r.start),
      end: self.scalar_to_u16(r.end),
      level: r.level,
    })
  }
  out
}

///|
pub fn ParagraphBidi::resolved_class_at(
  self : ParagraphBidi,
  idx : Int32,
) -> @ucd.BidiClass {
  if self.is_fast_ltr() {
    L
  } else {
    self.resolved_classes[idx]
  }
}
