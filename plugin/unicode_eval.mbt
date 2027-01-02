///|
/// Pure Unicode 18.0.0 compile-time evaluator over the zero-init `#|` string tables
/// in `tables.gen.mbt`:
/// - ASCII validation (`first_non_ascii`)
/// - Full UAX #15 NFC & NFKC normalization with ASCII/Latin-1 fast paths
/// - UTS #39 / Trojan Source BiDi spoofing control audit
/// - Full UAX #29 Extended Grapheme Cluster + UAX #11 terminal column display width
///
/// Designed for ultra-low `graft/vm` instruction fuel (0 init fuel; O(n) fast path
/// on ASCII/Latin-1; ~11-step binary search on non-ASCII scalars).

///|
let hangul_s_base : Int32 = 0xAC00

///|
let hangul_l_base : Int32 = 0x1100

///|
let hangul_v_base : Int32 = 0x1161

///|
let hangul_t_base : Int32 = 0x11A7

///|
let hangul_l_count : Int32 = 19

///|
let hangul_v_count : Int32 = 21

///|
let hangul_t_count : Int32 = 28

///|
let hangul_n_count : Int32 = 588

///|
let hangul_s_count : Int32 = 11172

///|
/// Decodes one 6-bit value from our safe printable ASCII alphabet (`0x30..0x6F`, `~` -> 44).
fn b6_dec(cu : Int32) -> Int32 {
  if cu == 0x7E {
    44
  } else {
    cu - 0x30
  }
}

///|
fn read_b6_1(s : String, off : Int32) -> Int32 {
  b6_dec(s.code_unit_at(off).to_int())
}

///|
fn read_b6_2(s : String, off : Int32) -> Int32 {
  (b6_dec(s.code_unit_at(off).to_int()) << 6) |
  b6_dec(s.code_unit_at(off + 1).to_int())
}

///|
fn read_b6_3(s : String, off : Int32) -> Int32 {
  (b6_dec(s.code_unit_at(off).to_int()) << 12) |
  (b6_dec(s.code_unit_at(off + 1).to_int()) << 6) |
  b6_dec(s.code_unit_at(off + 2).to_int())
}

///|
fn read_b6_4(s : String, off : Int32) -> Int32 {
  (b6_dec(s.code_unit_at(off).to_int()) << 18) |
  (b6_dec(s.code_unit_at(off + 1).to_int()) << 12) |
  (b6_dec(s.code_unit_at(off + 2).to_int()) << 6) |
  b6_dec(s.code_unit_at(off + 3).to_int())
}

///|
/// O(1) offset of record `idx` inside a `#|` chunked constant table.
fn rec_off(idx : Int32, stride : Int32, per_line : Int32) -> Int32 {
  let line = idx / per_line
  let col = idx % per_line
  line * (per_line * stride + 1) + col * stride
}

///|
/// Looks up Canonical Combining Class (`0..255`) for Unicode scalar `cp`.
fn eval_ccc(cp : Int32) -> Int32 {
  if cp < 0x0300 {
    return 0
  }
  let mut lo = 0
  let mut hi = ccc_ranges_count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let off = rec_off(mid, 10, 12)
    let r_lo = read_b6_4(ccc_ranges_str, off)
    if cp < r_lo {
      hi = mid - 1
    } else {
      let r_hi = read_b6_4(ccc_ranges_str, off + 4)
      if cp > r_hi {
        lo = mid + 1
      } else {
        return read_b6_2(ccc_ranges_str, off + 8)
      }
    }
  }
  0
}

///|
fn lookup_decomp_idx(
  table : String,
  count : Int32,
  cp : Int32,
) -> (Int32, Int32)? {
  let mut lo = 0
  let mut hi = count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let off = rec_off(mid, 8, 16)
    let k = read_b6_4(table, off)
    if k == cp {
      let data_off = read_b6_3(table, off + 4)
      let len = read_b6_1(table, off + 7)
      return Some((data_off, len))
    } else if k < cp {
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  None
}

///|
fn decompose_cp_into(cp : Int32, compat : Bool, out : Array[Int32]) -> Unit {
  if cp >= hangul_s_base && cp < hangul_s_base + hangul_s_count {
    let s_idx = cp - hangul_s_base
    let l = hangul_l_base + s_idx / hangul_n_count
    let v = hangul_v_base + s_idx % hangul_n_count / hangul_t_count
    let t = hangul_t_base + s_idx % hangul_t_count
    out.push(l)
    out.push(v)
    if t != hangul_t_base {
      out.push(t)
    }
    return
  }
  if lookup_decomp_idx(canon_idx_str, canon_idx_count, cp)
    is Some((data_off, len)) {
    for i in 0..<len {
      let c = read_b6_4(canon_data_str, rec_off(data_off + i, 4, 32))
      decompose_cp_into(c, compat, out)
    }
    return
  }
  if compat {
    if lookup_decomp_idx(compat_idx_str, compat_idx_count, cp)
      is Some((data_off, len)) {
      for i in 0..<len {
        let c = read_b6_4(compat_data_str, rec_off(data_off + i, 4, 32))
        decompose_cp_into(c, compat, out)
      }
      return
    }
  }
  out.push(cp)
}

///|
fn compose_pair_eval(a : Int32, b : Int32) -> Int32? {
  if a >= hangul_l_base &&
    a < hangul_l_base + hangul_l_count &&
    b >= hangul_v_base &&
    b < hangul_v_base + hangul_v_count {
    let l_idx = a - hangul_l_base
    let v_idx = b - hangul_v_base
    return Some(
      hangul_s_base + (l_idx * hangul_v_count + v_idx) * hangul_t_count,
    )
  }
  if a >= hangul_s_base &&
    a < hangul_s_base + hangul_s_count &&
    (a - hangul_s_base) % hangul_t_count == 0 &&
    b > hangul_t_base &&
    b < hangul_t_base + hangul_t_count {
    return Some(a + (b - hangul_t_base))
  }
  let mut lo = 0
  let mut hi = comp_table_count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let off = rec_off(mid, 12, 10)
    let ka = read_b6_4(comp_table_str, off)
    if ka < a {
      lo = mid + 1
    } else if ka > a {
      hi = mid - 1
    } else {
      let kb = read_b6_4(comp_table_str, off + 4)
      if kb < b {
        lo = mid + 1
      } else if kb > b {
        hi = mid - 1
      } else {
        return Some(read_b6_4(comp_table_str, off + 8))
      }
    }
  }
  None
}

///|
fn reorder_canonical_eval(buf : Array[Int32]) -> Unit {
  let n = buf.length()
  let mut i = 1
  while i < n {
    let ccc = eval_ccc(buf[i])
    if ccc > 0 {
      let cp = buf[i]
      let mut j = i
      while j > 0 && eval_ccc(buf[j - 1]) > ccc {
        buf[j] = buf[j - 1]
        j -= 1
      }
      buf[j] = cp
    }
    i += 1
  }
}

///|
fn compose_in_place_eval(buf : Array[Int32]) -> Unit {
  let n = buf.length()
  if n < 2 {
    return
  }
  let mut starter_pos = 0
  let mut starter_cp = buf[0]
  let mut last_ccc = eval_ccc(starter_cp)
  if last_ccc != 0 {
    last_ccc = 256
  }
  let mut write_pos = 1
  for read_pos in 1..<n {
    let ch = buf[read_pos]
    let ch_ccc = eval_ccc(ch)
    let composed = if last_ccc < ch_ccc || last_ccc == 0 {
      compose_pair_eval(starter_cp, ch)
    } else {
      None
    }
    match composed {
      Some(c) => {
        starter_cp = c
        buf[starter_pos] = c
      }
      None => {
        if ch_ccc == 0 {
          starter_pos = write_pos
          starter_cp = ch
          last_ccc = 0
        } else {
          last_ccc = ch_ccc
        }
        buf[write_pos] = ch
        write_pos += 1
      }
    }
  }
  while buf.length() > write_pos {
    ignore(buf.pop())
  }
}

///|
fn cps_to_string_eval(cps : Array[Int32]) -> String {
  let sb = StringBuilder()
  for cp in cps {
    if cp >= 0xD800 && cp <= 0xDFFF {
      sb.write_char('\u{FFFD}')
    } else {
      sb.write_char(cp.unsafe_to_char())
    }
  }
  sb.to_string()
}

///|
/// Normalizes `s` to Unicode 18.0.0 NFC inside `graft/vm`.
/// Fast path: strings whose code units are all `< 0x100` (pure ASCII + Latin-1)
/// are guaranteed already in NFC (zero combining marks, zero NFC_QC != Yes).
fn eval_nfc(s : String) -> String {
  let len = s.length()
  let mut fast = true
  for i in 0..<len {
    if s.code_unit_at(i).to_int() >= 0x100 {
      fast = false
      break
    }
  }
  if fast {
    return s
  }
  let out : Array[Int32] = []
  let mut i = 0
  while i < len {
    let (cp, next_i) = decode_scalar_at(s, i)
    decompose_cp_into(cp, false, out)
    i = next_i
  }
  reorder_canonical_eval(out)
  compose_in_place_eval(out)
  cps_to_string_eval(out)
}

///|
/// Normalizes `s` to Unicode 18.0.0 NFKC inside `graft/vm`.
/// Fast path: strings whose code units are all `< 0xA0` (pure ASCII + C1 controls)
/// are guaranteed already in NFKC.
fn eval_nfkc(s : String) -> String {
  let len = s.length()
  let mut fast = true
  for i in 0..<len {
    if s.code_unit_at(i).to_int() >= 0xA0 {
      fast = false
      break
    }
  }
  if fast {
    return s
  }
  let out : Array[Int32] = []
  let mut i = 0
  while i < len {
    let (cp, next_i) = decode_scalar_at(s, i)
    decompose_cp_into(cp, true, out)
    i = next_i
  }
  reorder_canonical_eval(out)
  compose_in_place_eval(out)
  cps_to_string_eval(out)
}

///|
/// Normalizes `s` to Unicode 18.0.0 NFD inside `graft/vm`.
/// Fast path: strings whose code units are all `< 0xC0` are guaranteed already in NFD.
fn eval_nfd(s : String) -> String {
  let len = s.length()
  let mut fast = true
  for i in 0..<len {
    if s.code_unit_at(i).to_int() >= 0xC0 {
      fast = false
      break
    }
  }
  if fast {
    return s
  }
  let out : Array[Int32] = []
  let mut i = 0
  while i < len {
    let (cp, next_i) = decode_scalar_at(s, i)
    decompose_cp_into(cp, false, out)
    i = next_i
  }
  reorder_canonical_eval(out)
  cps_to_string_eval(out)
}

///|
/// Normalizes `s` to Unicode 18.0.0 NFKD inside `graft/vm`.
/// Fast path: strings whose code units are all `< 0xA0` are guaranteed already in NFKD.
fn eval_nfkd(s : String) -> String {
  let len = s.length()
  let mut fast = true
  for i in 0..<len {
    if s.code_unit_at(i).to_int() >= 0xA0 {
      fast = false
      break
    }
  }
  if fast {
    return s
  }
  let out : Array[Int32] = []
  let mut i = 0
  while i < len {
    let (cp, next_i) = decode_scalar_at(s, i)
    decompose_cp_into(cp, true, out)
    i = next_i
  }
  reorder_canonical_eval(out)
  cps_to_string_eval(out)
}

///|
/// Finds the first non-ASCII scalar (`cp > 0x7F`) in `s`, returning
/// `(utf16_start, utf16_end, scalar_cp)`.
fn first_non_ascii(s : String) -> (Int32, Int32, Int32)? {
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    if cu > 0x7F {
      let (cp, next_i) = decode_scalar_at(s, i)
      return Some((i, next_i, cp))
    }
    i += 1
  }
  None
}

///|
/// A single BiDi spoofing control hit detected by the UTS #39 / Trojan Source audit.
priv struct BidiSpoofFinding {
  offset : Int32
  end_offset : Int32
  code_point : Int32
  abbr : String
  label : String
  unbalanced : Bool
}

///|
fn classify_bidi_control(cp : Int32) -> (String, String, String)? {
  match cp {
    0x202A => Some(("LRE", "Left-to-Right Embedding", "embedding"))
    0x202B => Some(("RLE", "Right-to-Left Embedding", "embedding"))
    0x202C => Some(("PDF", "Pop Directional Formatting", "embedding_pop"))
    0x202D => Some(("LRO", "Left-to-Right Override", "override"))
    0x202E => Some(("RLO", "Right-to-Left Override", "override"))
    0x2066 => Some(("LRI", "Left-to-Right Isolate", "isolate"))
    0x2067 => Some(("RLI", "Right-to-Left Isolate", "isolate"))
    0x2068 => Some(("FSI", "First Strong Isolate", "isolate"))
    0x2069 => Some(("PDI", "Pop Directional Isolate", "isolate_pop"))
    0x200E => Some(("LRM", "Left-to-Right Mark", "mark"))
    0x200F => Some(("RLM", "Right-to-Left Mark", "mark"))
    0x061C => Some(("ALM", "Arabic Letter Mark", "mark"))
    _ => None
  }
}

///|
/// Audits `s` for UTS #39 / Trojan Source BiDi spoofing control characters:
/// `U+202A..U+202E`, `U+2066..U+2069`, `U+200E`, `U+200F`, `U+061C`.
/// Tracks embedding/override (`LRE`/`RLE`/`LRO`/`RLO`..`PDF`) and isolate
/// (`LRI`/`RLI`/`FSI`..`PDI`) stack balance to flag unbalanced controls as well.
fn audit_bidi_spoofing(s : String) -> Array[BidiSpoofFinding] {
  let findings : Array[BidiSpoofFinding] = []
  let embed_stack : Array[Int32] = []
  let iso_stack : Array[Int32] = []
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    if cu >= 0x061C && cu <= 0x2069 {
      if classify_bidi_control(cu) is Some((abbr, label, category)) {
        let mut unbalanced = false
        match category {
          "embedding" | "override" => embed_stack.push(findings.length())
          "embedding_pop" =>
            if embed_stack.is_empty() {
              unbalanced = true
            } else {
              ignore(embed_stack.pop())
            }
          "isolate" => iso_stack.push(findings.length())
          "isolate_pop" =>
            if iso_stack.is_empty() {
              unbalanced = true
            } else {
              ignore(iso_stack.pop())
            }
          _ => ()
        }
        findings.push({
          offset: i,
          end_offset: i + 1,
          code_point: cu,
          abbr,
          label,
          unbalanced,
        })
      }
      i += 1
    } else if cu >= 0xD800 && cu <= 0xDBFF && i + 1 < len {
      let lo = s.code_unit_at(i + 1).to_int()
      if lo >= 0xDC00 && lo <= 0xDFFF {
        i += 2
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }
  for idx in embed_stack {
    let f = findings[idx]
    findings[idx] = { ..f, unbalanced: true, }
  }
  for idx in iso_stack {
    let f = findings[idx]
    findings[idx] = { ..f, unbalanced: true, }
  }
  findings
}

///|
/// Looks up packed width + grapheme properties for scalar `cp`:
/// - bits 0..1: width kind (`0`=0, `1`=1, `2`=2, `3`=Ambiguous)
/// - bit 2: `is_emoji || is_extended_pictographic`
/// - bit 3: `is_extended_pictographic`
/// - bits 4..7: `GraphemeBreakProperty` (`0..13`)
/// - bits 8..9: `IndicConjunctBreak` (`0..3`)
fn lookup_width_packed(cp : Int32) -> Int32 {
  if cp < 0x80 {
    if cp >= 0x20 && cp < 0x7F {
      return 1
    }
    let gbp = if cp == 0x0D {
      1 // CR
    } else if cp == 0x0A {
      2 // LF
    } else {
      3 // Control
    }
    return gbp << 4
  }
  let mut lo = 0
  let mut hi = width_ranges_count - 1
  while lo <= hi {
    let mid = lo + ((hi - lo) >> 1)
    let off = rec_off(mid, 10, 12)
    let r_lo = read_b6_4(width_ranges_str, off)
    if cp < r_lo {
      hi = mid - 1
    } else {
      let r_hi = read_b6_4(width_ranges_str, off + 4)
      if cp > r_hi {
        lo = mid + 1
      } else {
        return read_b6_2(width_ranges_str, off + 8)
      }
    }
  }
  1
}

///|
fn char_width_from_packed(packed : Int32, ambiguous_wide : Bool) -> Int32 {
  match packed & 3 {
    0 => 0
    1 => 1
    2 => 2
    _ => if ambiguous_wide { 2 } else { 1 }
  }
}

///|
/// Returns the terminal column width of a single Unicode scalar value
/// (matches `@width.char_width_cp`).
fn eval_char_width(cp : Int32, ambiguous_wide~ : Bool = false) -> Int32 {
  if cp >= 0x20 && cp < 0x7F {
    return 1
  }
  if cp <= 0 || cp < 0x20 || (cp >= 0x7F && cp < 0xA0) {
    return 0
  }
  char_width_from_packed(lookup_width_packed(cp), ambiguous_wide)
}

///|
fn eval_cluster_width(
  cps : Array[Int32],
  packed_arr : Array[Int32],
  start : Int32,
  end : Int32,
  ambiguous_wide : Bool,
) -> Int32 {
  if start >= end {
    return 0
  }
  let first_p = packed_arr[start]
  let first_w = char_width_from_packed(first_p, ambiguous_wide)
  let mut ri_count = if ((first_p >> 4) & 0xF) == 6 { 1 } else { 0 }
  let has_emoji = ((first_p >> 2) & 1) != 0
  let mut has_vs15 = false
  let mut has_vs16 = false
  let mut has_zwj = false
  for i in (start + 1)..<end {
    let cp = cps[i]
    if cp == 0xFE0E {
      has_vs15 = true
    } else if cp == 0xFE0F {
      has_vs16 = true
    } else if cp == 0x200D {
      has_zwj = true
    } else if ((packed_arr[i] >> 4) & 0xF) == 6 {
      ri_count += 1
    }
  }
  let w = if ri_count >= 2 {
    2
  } else if has_vs15 && has_emoji && !has_zwj {
    1
  } else if has_vs16 && has_emoji {
    2
  } else if has_zwj && has_emoji {
    2
  } else {
    first_w
  }
  if w > 2 {
    2
  } else {
    w
  }
}

///|
/// Computes total terminal column display width of `s` with exact Unicode 18.0.0
/// UAX #29 Extended Grapheme Cluster + UAX #11 width calculation (matches `@width.str_width`).
/// Fast path: pure printable ASCII returns `s.length()` in O(n) with 0 table lookups.
fn eval_str_width(s : String, ambiguous_wide~ : Bool = false) -> Int32 {
  let len = s.length()
  if len == 0 {
    return 0
  }
  let mut ascii_printable = true
  for i in 0..<len {
    let cu = s.code_unit_at(i).to_int()
    if cu < 0x20 || cu >= 0x7F {
      ascii_printable = false
      break
    }
  }
  if ascii_printable {
    return len
  }
  let cps : Array[Int32] = []
  let packed_arr : Array[Int32] = []
  let mut idx = 0
  while idx < len {
    let (cp, next_idx) = decode_scalar_at(s, idx)
    cps.push(cp)
    packed_arr.push(lookup_width_packed(cp))
    idx = next_idx
  }
  let n = cps.length()
  if n == 0 {
    return 0
  }
  // UAX #29 GB1–GB13 state machine (matches `segment/grapheme.mbt`)
  let p0 = packed_arr[0]
  let mut prev_gbp = (p0 >> 4) & 0xF
  let mut incb_linker_seen = ((p0 >> 8) & 3) == 1
  let mut gb11_state = if ((p0 >> 3) & 1) != 0 { 1 } else { 0 }
  let mut ri_count = if prev_gbp == 6 { 1 } else { 0 }
  let mut cluster_start = 0
  let mut total = 0
  for i in 1..<n {
    let pk = packed_arr[i]
    let gbp = (pk >> 4) & 0xF
    let incb = (pk >> 8) & 3
    let is_ext_pic = ((pk >> 3) & 1) != 0
    // gbp codes: 0=Other, 1=CR, 2=LF, 3=Control, 4=Extend, 5=ZWJ,
    // 6=Regional_Indicator, 7=Prepend, 8=SpacingMark, 9=L, 10=V, 11=T, 12=LV, 13=LVT
    let is_break = if prev_gbp == 1 && gbp == 2 {
      false // GB3: CR × LF
    } else if prev_gbp == 3 || prev_gbp == 1 || prev_gbp == 2 {
      true // GB4
    } else if gbp == 3 || gbp == 1 || gbp == 2 {
      true // GB5
    } else if prev_gbp == 9 && (gbp == 9 || gbp == 10 || gbp == 12 || gbp == 13) {
      false // GB6
    } else if (prev_gbp == 12 || prev_gbp == 10) && (gbp == 10 || gbp == 11) {
      false // GB7
    } else if (prev_gbp == 13 || prev_gbp == 11) && gbp == 11 {
      false // GB8
    } else if gbp == 4 || gbp == 5 {
      false // GB9
    } else if gbp == 8 {
      false // GB9a
    } else if prev_gbp == 7 {
      false // GB9b
    } else if incb_linker_seen && incb == 2 {
      false // GB9c: Linker [Extend|Linker]* × Consonant
    } else if gb11_state == 2 && is_ext_pic {
      false // GB11: ExtPict Extend* ZWJ × ExtPict
    } else if prev_gbp == 6 && gbp == 6 && ri_count % 2 == 1 {
      false // GB12/13
    } else {
      true // GB999
    }
    if is_break {
      total += eval_cluster_width(
        cps, packed_arr, cluster_start, i, ambiguous_wide,
      )
      cluster_start = i
    }
    // Update GB9c state
    match incb {
      1 => incb_linker_seen = true
      3 => ()
      _ => incb_linker_seen = false
    }
    // Update GB11 state
    if is_ext_pic {
      gb11_state = 1
    } else if gb11_state == 1 && gbp == 4 {
      gb11_state = 1
    } else if gb11_state == 1 && gbp == 5 {
      gb11_state = 2
    } else {
      gb11_state = 0
    }
    // Update RI count
    if gbp == 6 {
      if is_break {
        ri_count = 1
      } else {
        ri_count += 1
      }
    } else {
      ri_count = 0
    }
    prev_gbp = gbp
  }
  total += eval_cluster_width(cps, packed_arr, cluster_start, n, ambiguous_wide)
  total
}

///|
/// Counts the number of Unicode scalar values in `s`.
fn count_scalars(s : String) -> Int32 {
  let len = s.length()
  let mut i = 0
  let mut count = 0
  while i < len {
    let (_, next_i) = decode_scalar_at(s, i)
    count += 1
    i = next_i
  }
  count
}
