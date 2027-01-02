///|
const BLOCK_SHIFT : Int32 = 7

///|
const BLOCK_MASK : Int32 = 0x7F

///|
const MAX_CP : Int32 = 0x10FFFF

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) enum BreakKind {
  None
  Allowed
  Mandatory
}

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) enum LineBreakStrictness {
  Auto
  Loose
  Normal
  Strict
  Anywhere
}

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) enum WordBreak {
  Normal
  BreakAll
  KeepAll
}

///|
#derive(Eq, Hash, @debug.Debug)
pub(all) struct LineBreakOptions {
  resolve_cj_as_ns : Bool
  strictness : LineBreakStrictness
  word_break : WordBreak
}

///|
pub fn LineBreakOptions::default() -> LineBreakOptions {
  { resolve_cj_as_ns: true, strictness: Auto, word_break: Normal, }
}

///|
pub fn LineBreakOptions::new(
  resolve_cj_as_ns~ : Bool = true,
  strictness~ : LineBreakStrictness = Auto,
  word_break~ : WordBreak = Normal,
) -> LineBreakOptions {
  { resolve_cj_as_ns, strictness, word_break, }
}

///|
fn is_css_iteration_mark(cp : Int32) -> Bool {
  cp == 0x3005 ||
  cp == 0x303B ||
  cp == 0x309D ||
  cp == 0x309E ||
  cp == 0x30FD ||
  cp == 0x30FE
}

///|
fn is_css_small_kana(cp : Int32) -> Bool {
  cp == 0x3041 ||
  cp == 0x3043 ||
  cp == 0x3045 ||
  cp == 0x3047 ||
  cp == 0x3049 ||
  cp == 0x3063 ||
  cp == 0x3083 ||
  cp == 0x3085 ||
  cp == 0x3087 ||
  cp == 0x308E ||
  cp == 0x3095 ||
  cp == 0x3096 ||
  cp == 0x30A1 ||
  cp == 0x30A3 ||
  cp == 0x30A5 ||
  cp == 0x30A7 ||
  cp == 0x30A9 ||
  cp == 0x30C3 ||
  cp == 0x30E3 ||
  cp == 0x30E5 ||
  cp == 0x30E7 ||
  cp == 0x30EE ||
  cp == 0x30F5 ||
  cp == 0x30F6 ||
  (cp >= 0x31F0 && cp <= 0x31FF) ||
  (cp >= 0xFF67 && cp <= 0xFF6F)
}

///|
fn is_css_centered_punct(cp : Int32) -> Bool {
  cp == 0x30FB || cp == 0xFF65 || cp == 0x00B7
}

///|
fn is_css_loose_hyphen(cp : Int32) -> Bool {
  cp == 0x2010 || cp == 0x2013
}

///|
fn is_keep_all_cjk(c : LineBreakClass) -> Bool {
  match c {
    ID | CJ | H2 | H3 | JL | JV | JT => true
    _ => false
  }
}

///|
fn is_al_hl_nu(c : LineBreakClass) -> Bool {
  c == AL || c == HL || c == NU
}

///|
fn trie_u8(stage1 : Bytes, stage2 : Bytes, cp : Int32) -> Int32 {
  if cp < 0 || cp > MAX_CP {
    return 0
  }
  let bidx = cp >> BLOCK_SHIFT << 1
  let block = stage1[bidx].to_int() | (stage1[bidx + 1].to_int() << 8)
  stage2[(block << BLOCK_SHIFT) | (cp & BLOCK_MASK)].to_int()
}

///|
pub fn line_break_class_cp(cp : Int32) -> LineBreakClass {
  LineBreakClass::from_code(trie_u8(lb_stage1, lb_stage2, cp))
}

///|
fn is_hard_break_raw(c : LineBreakClass) -> Bool {
  c == BK || c == CR || c == LF || c == NL
}

///|
fn is_eaw_fa_hw(cp : Int32) -> Bool {
  match @ucd.east_asian_width_cp(cp) {
    F | W | H => true
    _ => false
  }
}

///|
fn is_dotted_circle(cp : Int32) -> Bool {
  cp == 0x25CC
}

///|
fn is_ext_pict_unassigned(cp : Int32) -> Bool {
  @ucd.is_extended_pictographic_cp(cp) && @ucd.general_category_cp(cp) == Cn
}

///|
fn is_qu_pi(cp : Int32) -> Bool {
  line_break_class_cp(cp) == QU && @ucd.general_category_cp(cp) == Pi
}

///|
fn is_qu_pf(cp : Int32) -> Bool {
  line_break_class_cp(cp) == QU && @ucd.general_category_cp(cp) == Pf
}

///|
fn is_sot_or_bk_cr_lf_nl_sp_gl_zw_zwj(
  cls : Array[LineBreakClass],
  pos : Int32,
) -> Bool {
  if pos < 0 {
    return true
  }
  match cls[pos] {
    BK | CR | LF | NL | SP | GL | ZW | ZWJ => true
    _ => false
  }
}

///|
fn is_sot_or_bk_cr_lf_nl_sp_gl_zw_zwj_op_qu(
  cls : Array[LineBreakClass],
  pos : Int32,
) -> Bool {
  if pos < 0 {
    return true
  }
  match cls[pos] {
    BK | CR | LF | NL | SP | GL | ZW | ZWJ | OP | QU => true
    _ => false
  }
}

///|
/// Computes UAX #14 Line Break opportunities (LB1–LB31, Unicode 18.0.0) over
/// Unicode scalar values `cps`.
///
/// Returns an array of length `cps.length() + 1` where `out[i]` is the break
/// kind before scalar index `i` (`out[0] == None`, `out[n] == Mandatory` for
/// non-empty input, matching `LineBreakTest.txt`). Empty input returns `[]`.
pub fn line_breaks_cps(
  cps : ArrayView[Int32],
  options~ : LineBreakOptions = LineBreakOptions::default(),
) -> Array[BreakKind] {
  let n = cps.length()
  if n == 0 {
    return []
  }
  // CSS `line-break: anywhere`: allow break at every extended grapheme cluster
  // boundary while preserving mandatory breaks and CR × LF.
  if options.strictness == Anywhere {
    let gbreaks = @segment.grapheme_breaks_cps(cps)
    let out : Array[BreakKind] = Array::make(n + 1, None)
    out[0] = None
    out[n] = Mandatory
    for i in 1..<n {
      let rp = line_break_class_cp(cps[i - 1])
      let rc = line_break_class_cp(cps[i])
      if rp == BK {
        out[i] = Mandatory
      } else if rp == CR && rc == LF {
        out[i] = None
      } else if rp == CR || rp == LF || rp == NL {
        out[i] = Mandatory
      } else if gbreaks[i] {
        out[i] = Allowed
      }
    }
    return out
  }
  let resolve_cj_ns = match options.strictness {
    Loose => false
    Strict => true
    _ => options.resolve_cj_as_ns
  }
  let raw : Array[LineBreakClass] = Array(capacity=n)
  let cls : Array[LineBreakClass] = Array(capacity=n)
  for cp in cps {
    let r = line_break_class_cp(cp)
    raw.push(r)
    // LB1: assign default class to AI, CJ, SA, SG, XX
    let resolved = match r {
      AI | SG | XX => AL
      SA =>
        match @ucd.general_category_cp(cp) {
          Mn | Mc => CM
          _ => AL
        }
      CJ => if resolve_cj_ns { NS } else { ID }
      _ => r
    }
    cls.push(resolved)
  }
  // LB9 & LB10: attach CM/ZWJ to preceding base (unless preceding is BK/CR/LF/NL/SP/ZW or sot).
  // Track effective class (`eff[i]`) and raw/attached base index (`base[i]`).
  let eff : Array[LineBreakClass] = Array(capacity=n)
  let base : Array[Int32] = Array(capacity=n)
  for i in 0..<n {
    let c = cls[i]
    if (c == CM || c == ZWJ) && i > 0 {
      let prev_eff = eff[i - 1]
      if !is_hard_break_raw(prev_eff) && prev_eff != SP && prev_eff != ZW {
        eff.push(prev_eff)
        base.push(base[i - 1])
        continue
      }
    }
    let e = if c == CM || c == ZWJ { AL } else { c } // LB10
    eff.push(e)
    base.push(i)
  }
  // Helpers to walk backward / forward over non-attached (non-CM/ZWJ-merged) positions
  let prev_idx = fn(pos : Int32) -> Int32 {
    if pos <= 0 {
      return -1
    }
    let b = base[pos - 1]
    b
  }
  let next_idx = fn(pos : Int32) -> Int32 {
    let mut k = pos + 1
    while k < n && base[k] == base[pos] {
      k += 1
    }
    if k < n {
      k
    } else {
      -1
    }
  }
  let prev_non_sp = fn(pos : Int32) -> Int32 {
    let mut k = pos
    while k >= 0 && eff[k] == SP {
      k = prev_idx(k)
    }
    k
  }
  let next_non_sp = fn(pos : Int32) -> Int32 {
    let mut k = pos
    while k >= 0 && eff[k] == SP {
      k = next_idx(k)
    }
    k
  }
  let is_lb28a_base = fn(idx : Int32) -> Bool {
    if idx < 0 {
      return false
    }
    let ec = eff[idx]
    ec == AK || ec == AS || is_dotted_circle(cps[idx])
  }
  let out : Array[BreakKind] = Array::make(n + 1, None)
  out[0] = None // LB2
  out[n] = Mandatory // LB3
  for i in 1..<n {
    let r_prev = cls[i - 1]
    let r_cur = cls[i]
    // LB4, LB5
    if r_prev == BK {
      out[i] = Mandatory // LB4
      continue
    }
    if r_prev == CR && r_cur == LF {
      out[i] = None // LB5
      continue
    }
    if r_prev == CR || r_prev == LF || r_prev == NL {
      out[i] = Mandatory // LB5
      continue
    }
    // LB6
    if r_cur == BK || r_cur == CR || r_cur == LF || r_cur == NL {
      out[i] = None
      continue
    }
    // LB7
    if r_cur == SP || r_cur == ZW {
      out[i] = None
      continue
    }
    // LB8: ZW SP* ÷
    if prev_non_sp(i - 1) >= 0 && eff[prev_non_sp(i - 1)] == ZW {
      out[i] = Allowed
      continue
    }
    // LB8a: ZWJ ×
    if r_prev == ZWJ {
      out[i] = None
      continue
    }
    // LB9: X (CM | ZWJ)* -> X (do not break before CM or ZWJ when attached)
    if (r_cur == CM || r_cur == ZWJ) &&
      !is_hard_break_raw(r_prev) &&
      r_prev != SP &&
      r_prev != ZW {
      out[i] = None
      continue
    }
    // From here on, position `i` is a base position (effective stream index `p_cur = i`, `p_prev = base[i - 1]`).
    let p_prev = base[i - 1]
    let lp = eff[p_prev]
    let rp = eff[i]
    let lp_cp = cps[p_prev]
    let rp_cp = cps[i]
    // LB11: × WJ, WJ ×
    if rp == WJ || lp == WJ {
      out[i] = None
      continue
    }
    // LB12: GL ×
    if lp == GL {
      out[i] = None
      continue
    }
    // LB12a (Unicode 18.0.0): [^SP HY HH] × GL
    if rp == GL && lp != SP && lp != HY && lp != HH {
      out[i] = None
      continue
    }
    // LB13: × CL | × CP | × EX | × SY
    if rp == CL || rp == CP || rp == EX || rp == SY {
      out[i] = None
      continue
    }
    // LB14: OP SP* ×
    let pns = prev_non_sp(p_prev)
    if pns >= 0 && eff[pns] == OP {
      out[i] = None
      continue
    }
    // LB15a: (sot | BK | CR | LF | NL | OP | QU | GL | SP | ZW) [\p{Pi}&QU] SP* ×
    if pns >= 0 && is_qu_pi(cps[pns]) {
      let before_pi = prev_idx(pns)
      if is_sot_or_bk_cr_lf_nl_sp_gl_zw_zwj_op_qu(eff, before_pi) {
        out[i] = None
        continue
      }
    }
    // LB15b: × [\p{Pf}&QU] (SP | GL | WJ | CL | QU | CP | EX | IS | SY | BK | CR | LF | NL | ZW | eot)
    if is_qu_pf(rp_cp) {
      let after_pf = next_idx(i)
      let ok = if after_pf < 0 {
        true
      } else {
        match eff[after_pf] {
          SP | GL | WJ | CL | QU | CP | EX | IS | SY | BK | CR | LF | NL | ZW =>
            true
          _ => false
        }
      }
      if ok {
        out[i] = None
        continue
      }
    }
    // LB15c: SP ÷ IS NU
    if lp == SP && rp == IS {
      let after_is = next_idx(i)
      if after_is >= 0 && eff[after_is] == NU {
        out[i] = Allowed
        continue
      }
    }
    // LB15d: × IS
    if rp == IS {
      out[i] = None
      continue
    }
    // LB16: (CL | CP) SP* × NS
    if rp == NS && pns >= 0 && (eff[pns] == CL || eff[pns] == CP) {
      out[i] = None
      continue
    }
    // LB17: B2 SP* × B2
    if rp == B2 && pns >= 0 && eff[pns] == B2 {
      out[i] = None
      continue
    }
    // LB18: SP ÷
    if lp == SP {
      out[i] = Allowed
      continue
    }
    // LB19: × [QU - \p{Pi}], [QU - \p{Pf}] ×
    if rp == QU && !is_qu_pi(rp_cp) {
      out[i] = None
      continue
    }
    if lp == QU && !is_qu_pf(lp_cp) {
      out[i] = None
      continue
    }
    // LB19a (Unicode 18.0.0):
    // [^$EastAsian] × QU, × QU (eot | [^$EastAsian]), QU × [^$EastAsian], (sot | [^$EastAsian]) QU ×
    if rp == QU {
      let after_qu = next_idx(i)
      let prev_not_ea = !is_eaw_fa_hw(lp_cp)
      let next_not_ea = after_qu < 0 || !is_eaw_fa_hw(cps[after_qu])
      if prev_not_ea || next_not_ea {
        out[i] = None
        continue
      }
    }
    if lp == QU {
      let before_qu = prev_idx(p_prev)
      let prev_not_ea = before_qu < 0 || !is_eaw_fa_hw(cps[before_qu])
      let next_not_ea = !is_eaw_fa_hw(rp_cp)
      if prev_not_ea || next_not_ea {
        out[i] = None
        continue
      }
    }
    // LB20: ÷ CB, CB ÷
    if rp == CB || lp == CB {
      out[i] = Allowed
      continue
    }
    // LB20a (Unicode 18.0.0): (sot | BK | CR | LF | NL | SP | ZW | CB | GL) (HY | HH) × (AL | HL)
    if (lp == HY || lp == HH) && (rp == AL || rp == HL) {
      let b = prev_idx(p_prev)
      if b < 0 ||
        eff[b] == BK ||
        eff[b] == CR ||
        eff[b] == LF ||
        eff[b] == NL ||
        eff[b] == SP ||
        eff[b] == ZW ||
        eff[b] == CB ||
        eff[b] == GL {
        out[i] = None
        continue
      }
    }
    // CSS `line-break: loose`: allow break before U+2010/U+2013 hyphens,
    // centered punctuation, iteration marks, and IN inseparable characters.
    if options.strictness == Loose &&
      (
        is_css_loose_hyphen(rp_cp) ||
        is_css_centered_punct(rp_cp) ||
        is_css_iteration_mark(rp_cp) ||
        rp == IN
      ) {
      out[i] = Allowed
      continue
    }
    // CSS `line-break: strict`: forbid break before iteration marks and small kana.
    if options.strictness == Strict &&
      (is_css_iteration_mark(rp_cp) || is_css_small_kana(rp_cp)) {
      out[i] = None
      continue
    }
    // LB21: × BA, × HH, × HY, × NS, BB ×
    if rp == BA || rp == HH || rp == HY || rp == NS || lp == BB {
      out[i] = None
      continue
    }
    // LB21a: HL (HY | HH) × [^HL]
    if (lp == HY || lp == HH) && rp != HL {
      let b = prev_idx(p_prev)
      if b >= 0 && eff[b] == HL {
        out[i] = None
        continue
      }
    }
    // LB21b: SY × HL
    if lp == SY && rp == HL {
      out[i] = None
      continue
    }
    // LB22: × IN (relaxed in CSS `line-break: loose`)
    if rp == IN {
      out[i] = if options.strictness == Loose { Allowed } else { None }
      continue
    }
    // LB23: (AL | HL) × NU, NU × (AL | HL)
    if ((lp == AL || lp == HL) && rp == NU) ||
      (lp == NU && (rp == AL || rp == HL)) {
      out[i] = None
      continue
    }
    // LB23a: PR × (ID | EB | EM), (ID | EB | EM) × PO
    if (lp == PR && (rp == ID || rp == EB || rp == EM)) ||
      ((lp == ID || lp == EB || lp == EM) && rp == PO) {
      out[i] = None
      continue
    }
    // LB24: (PR | PO) × (AL | HL), (AL | HL) × (PR | PO)
    if ((lp == PR || lp == PO) && (rp == AL || rp == HL)) ||
      ((lp == AL || lp == HL) && (rp == PR || rp == PO)) {
      out[i] = None
      continue
    }
    // LB25 (Unicode 18.0.0 extended numeric pattern):
    // ((PR | PO) ×)? (OP | HY)? NU (NU | SY | IS)* (CL | CP)? (PR | PO)?
    if rp == NU && (lp == PR || lp == PO || lp == HY || lp == IS || lp == NU) {
      out[i] = None
      continue
    }
    if rp == NU && lp == SY {
      let mut k = prev_idx(p_prev)
      while k >= 0 && (eff[k] == SY || eff[k] == IS) {
        k = prev_idx(k)
      }
      if k >= 0 && eff[k] == NU {
        out[i] = None
        continue
      }
    }
    if (lp == OP || lp == HY) && rp == NU {
      out[i] = None
      continue
    }
    if rp == PR || rp == PO {
      // Check if preceded by NU (NU | SY | IS)* (CL | CP)?
      let mut k = p_prev
      if k >= 0 && (eff[k] == CL || eff[k] == CP) {
        k = prev_idx(k)
      }
      while k >= 0 && (eff[k] == SY || eff[k] == IS) {
        k = prev_idx(k)
      }
      if k >= 0 && eff[k] == NU {
        out[i] = None
        continue
      }
    }
    if rp == OP || rp == HY {
      let n_after = next_idx(i)
      if n_after >= 0 && eff[n_after] == NU && (lp == PR || lp == PO) {
        out[i] = None
        continue
      }
    }
    if lp == PR || lp == PO {
      if rp == NU {
        out[i] = None
        continue
      }
      let n_after = next_idx(i)
      if (rp == OP || rp == HY) && n_after >= 0 && eff[n_after] == NU {
        out[i] = None
        continue
      }
    }
    if (lp == CL || lp == CP || lp == NU || lp == SY || lp == IS) &&
      (rp == PR || rp == PO) {
      // Handled accurately above: only break if no NU behind
      ()
    }
    if lp == NU && (rp == SY || rp == IS || rp == CL || rp == CP) {
      out[i] = None
      continue
    }
    // Check LB25 continuation for (SY | IS | CL | CP) preceded by NU (NU | SY | IS)*
    if (rp == PR || rp == PO) &&
      (lp == CL || lp == CP || lp == SY || lp == IS || lp == NU) {
      // already handled
      ()
    }
    // LB26: JL × (JL | JV | H2 | H3), (JV | H2) × (JV | JT), (JT | H3) × JT
    if (lp == JL && (rp == JL || rp == JV || rp == H2 || rp == H3)) ||
      ((lp == JV || lp == H2) && (rp == JV || rp == JT)) ||
      ((lp == JT || lp == H3) && rp == JT) {
      out[i] = None
      continue
    }
    // LB27: (JL | JV | JT | H2 | H3) × PO, PR × (JL | JV | JT | H2 | H3)
    if ((lp == JL || lp == JV || lp == JT || lp == H2 || lp == H3) && rp == PO) ||
      (lp == PR && (rp == JL || rp == JV || rp == JT || rp == H2 || rp == H3)) {
      out[i] = None
      continue
    }
    // LB28: (AL | HL) × (AL | HL)
    if (lp == AL || lp == HL) && (rp == AL || rp == HL) {
      out[i] = None
      continue
    }
    // LB28a (Aksara / Brahmic sequences)
    if lp == AP && is_lb28a_base(i) {
      out[i] = None
      continue
    }
    if is_lb28a_base(p_prev) && (rp == VF || rp == VI) {
      out[i] = None
      continue
    }
    if lp == VI && is_lb28a_base(i) {
      let b = prev_idx(p_prev)
      if b >= 0 && is_lb28a_base(b) {
        out[i] = None
        continue
      }
    }
    if is_lb28a_base(p_prev) && is_lb28a_base(i) {
      let n1 = next_idx(i)
      if n1 >= 0 && eff[n1] == VF {
        out[i] = None
        continue
      }
    }
    // LB29: IS × (AL | HL)
    if lp == IS && (rp == AL || rp == HL) {
      out[i] = None
      continue
    }
    // LB30: (AL | HL | NU) × [OP - $EastAsian], [CP - $EastAsian] × (AL | HL | NU)
    if (lp == AL || lp == HL || lp == NU) && rp == OP && !is_eaw_fa_hw(rp_cp) {
      out[i] = None
      continue
    }
    if lp == CP && !is_eaw_fa_hw(lp_cp) && (rp == AL || rp == HL || rp == NU) {
      out[i] = None
      continue
    }
    // LB30a: sot (RI RI)* RI × RI, [^RI] (RI RI)* RI × RI
    if lp == RI && rp == RI {
      let mut count = 0
      let mut k = p_prev
      while k >= 0 && eff[k] == RI {
        count += 1
        k = prev_idx(k)
      }
      if count % 2 == 1 {
        out[i] = None
        continue
      }
    }
    // LB30b: EB × EM, [\p{Extended_Pictographic}&\p{Cn}] × EM
    if rp == EM && (lp == EB || is_ext_pict_unassigned(lp_cp)) {
      out[i] = None
      continue
    }
    // Ignore unused helper warning
    let _ = next_non_sp
    let _ = is_sot_or_bk_cr_lf_nl_sp_gl_zw_zwj
    // LB31: ALL ÷ ALL
    out[i] = Allowed
  }
  // CSS `word-break` tailoring (respects mandatory breaks, LB9 CM/ZWJ
  // attachment, and non-tailorable punctuation rules).
  if options.word_break != Normal {
    for i in 1..<n {
      if out[i] == Mandatory {
        continue
      }
      let r_prev = cls[i - 1]
      let r_cur = cls[i]
      if r_prev == BK || r_prev == CR || r_prev == LF || r_prev == NL {
        continue
      }
      if r_cur == BK ||
        r_cur == CR ||
        r_cur == LF ||
        r_cur == NL ||
        r_cur == SP ||
        r_cur == ZW {
        continue
      }
      if (r_cur == CM || r_cur == ZWJ) &&
        !is_hard_break_raw(r_prev) &&
        r_prev != SP &&
        r_prev != ZW {
        continue
      }
      let p_prev = base[i - 1]
      let lp = eff[p_prev]
      let rp = eff[i]
      let raw_lp = raw[p_prev]
      let raw_rp = raw[i]
      if lp == WJ || rp == WJ || lp == GL || r_prev == ZWJ {
        continue
      }
      match options.word_break {
        BreakAll =>
          if out[i] == None && is_al_hl_nu(lp) && is_al_hl_nu(rp) {
            out[i] = Allowed
          }
        KeepAll =>
          if out[i] == Allowed &&
            (
              (is_keep_all_cjk(raw_lp) && is_keep_all_cjk(raw_rp)) ||
              (is_keep_all_cjk(raw_lp) && is_al_hl_nu(raw_rp)) ||
              (is_al_hl_nu(raw_lp) && is_keep_all_cjk(raw_rp))
            ) {
            out[i] = None
          }
        Normal => ()
      }
    }
  }
  out
}

///|
/// Computes UAX #14 line breaks over `text` and invokes `sa_breaker` for each
/// contiguous run of raw `SA` characters (Thai, Lao, Khmer, Myanmar).
/// Interior scalar positions returned by `sa_breaker(cps, run_start, run_end)`
/// are promoted from `None` to `Allowed` without violating `CM`/`ZWJ`
/// attachment or `LB4`–`LB12` rules.
pub fn line_breaks_with_sa_breaker(
  text : StringView,
  options~ : LineBreakOptions = LineBreakOptions::default(),
  sa_breaker : (ArrayView[Int32], Int32, Int32) -> Array[Int32],
) -> Array[(Int32, BreakKind)] {
  let len = text.length()
  if len == 0 {
    return []
  }
  let cps : Array[Int32] = Array(capacity=len)
  let offs : Array[Int32] = Array(capacity=len + 1)
  let mut off = 0
  for ch in text {
    let cp = ch.to_int()
    cps.push(cp)
    offs.push(off)
    off += if cp > 0xFFFF { 2 } else { 1 }
  }
  offs.push(off)
  let kinds = line_breaks_cps(cps[:], options~)
  let n = cps.length()
  let mut i = 0
  while i < n {
    if line_break_class_cp(cps[i]) == SA {
      let run_start = i
      while i < n && line_break_class_cp(cps[i]) == SA {
        i += 1
      }
      let run_end = i
      if run_end - run_start >= 2 {
        let breaks = sa_breaker(cps[:], run_start, run_end)
        for bi in breaks {
          if bi > run_start && bi < run_end && kinds[bi] == None {
            let cur_cls = line_break_class_cp(cps[bi])
            let prev_cls = line_break_class_cp(cps[bi - 1])
            let cur_gc = @ucd.general_category_cp(cps[bi])
            let is_attached = cur_cls == CM ||
              cur_cls == ZWJ ||
              cur_gc == Mn ||
              cur_gc == Mc ||
              prev_cls == ZWJ ||
              cur_cls == WJ ||
              prev_cls == WJ ||
              prev_cls == GL
            if !is_attached {
              kinds[bi] = Allowed
            }
          }
        }
      }
    } else {
      i += 1
    }
  }
  let out : Array[(Int32, BreakKind)] = []
  for j in 1..<=n {
    if kinds[j] != None {
      out.push((offs[j], kinds[j]))
    }
  }
  out
}

///|
/// Streaming iterator yielding `(utf16_offset, BreakKind)` break opportunities
/// matching `line_breaks(text, options~)` exactly.
struct LineBreakIter {
  items : Array[(Int32, BreakKind)]
  mut idx : Int32
}

///|
pub fn LineBreakIter::new(
  text : StringView,
  options~ : LineBreakOptions = LineBreakOptions::default(),
) -> LineBreakIter {
  { items: line_breaks(text, options~), idx: 0, }
}

///|
pub fn LineBreakIter::next(self : LineBreakIter) -> (Int32, BreakKind)? {
  if self.idx >= self.items.length() {
    return None
  }
  let item = self.items[self.idx]
  self.idx += 1
  Some(item)
}

///|
/// Lazy `Iter` yielding `(utf16_offset, BreakKind)` break opportunities.
pub fn LineBreakIter::iter(self : LineBreakIter) -> Iter[(Int32, BreakKind)] {
  Iter(() => self.next())
}

///|
/// Returns break opportunities as `(utf16_offset, BreakKind)` pairs for `text`.
pub fn line_breaks(
  text : StringView,
  options~ : LineBreakOptions = LineBreakOptions::default(),
) -> Array[(Int32, BreakKind)] {
  let len = text.length()
  if len == 0 {
    return []
  }
  let cps : Array[Int32] = Array(capacity=len)
  let offs : Array[Int32] = Array(capacity=len + 1)
  let mut off = 0
  for ch in text {
    let cp = ch.to_int()
    cps.push(cp)
    offs.push(off)
    off += if cp > 0xFFFF { 2 } else { 1 }
  }
  offs.push(off)
  let kinds = line_breaks_cps(cps[:], options~)
  let out : Array[(Int32, BreakKind)] = []
  for i in 1..<=cps.length() {
    if kinds[i] != None {
      out.push((offs[i], kinds[i]))
    }
  }
  out
}
