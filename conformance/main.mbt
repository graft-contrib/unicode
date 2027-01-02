///|
const UCD_DIR : String = "/usr/share/unicode/ucd"

///|
fn parse_hex(s : StringView) -> Int32 {
  let mut val = 0
  for ch in s {
    let c = ch.to_int()
    if c >= '0'.to_int() && c <= '9'.to_int() {
      val = (val << 4) | (c - '0'.to_int())
    } else if c >= 'A'.to_int() && c <= 'F'.to_int() {
      val = (val << 4) | (c - 'A'.to_int() + 10)
    } else if c >= 'a'.to_int() && c <= 'f'.to_int() {
      val = (val << 4) | (c - 'a'.to_int() + 10)
    } else {
      break
    }
  }
  val
}

///|
fn parse_dec(s : StringView) -> Int32 {
  let mut val = 0
  for ch in s {
    let c = ch.to_int()
    if c >= '0'.to_int() && c <= '9'.to_int() {
      val = val * 10 + (c - '0'.to_int())
    }
  }
  val
}

///|
fn parse_cp_list(s : StringView) -> Array[Int32] {
  let out : Array[Int32] = []
  for tok in s.trim().split(" ") {
    let t = tok.trim()
    if t.length() > 0 {
      out.push(parse_hex(t))
    }
  }
  out
}

///|
fn parse_break_case(rule : StringView) -> (Array[Int32], Array[Bool]) {
  let cps : Array[Int32] = []
  let brk : Array[Bool] = []
  for tok in rule.trim().split(" ") {
    let t = tok.trim()
    if t.length() == 0 {
      continue
    }
    if t == "÷" {
      brk.push(true)
    } else if t == "×" {
      brk.push(false)
    } else {
      cps.push(parse_hex(t))
    }
  }
  (cps, brk)
}

///|
fn strip_comment(line : StringView) -> StringView {
  match line.find("#") {
    Some(i) => line[:i].trim()
    None => line.trim()
  }
}

///|
fn run_norm_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 || line.has_prefix("@") {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() < 5 {
      continue
    }
    total += 1
    let c1 = parse_cp_list(parts[0])
    let c2 = parse_cp_list(parts[1])
    let c3 = parse_cp_list(parts[2])
    let c4 = parse_cp_list(parts[3])
    let c5 = parse_cp_list(parts[4])
    let ok = @norm.nfc_cps(c1[:]) == c2 &&
      @norm.nfc_cps(c2[:]) == c2 &&
      @norm.nfc_cps(c3[:]) == c2 &&
      @norm.nfc_cps(c4[:]) == c4 &&
      @norm.nfc_cps(c5[:]) == c4 &&
      @norm.nfd_cps(c1[:]) == c3 &&
      @norm.nfd_cps(c2[:]) == c3 &&
      @norm.nfd_cps(c3[:]) == c3 &&
      @norm.nfd_cps(c4[:]) == c5 &&
      @norm.nfd_cps(c5[:]) == c5 &&
      @norm.nfkc_cps(c1[:]) == c4 &&
      @norm.nfkc_cps(c2[:]) == c4 &&
      @norm.nfkc_cps(c3[:]) == c4 &&
      @norm.nfkc_cps(c4[:]) == c4 &&
      @norm.nfkc_cps(c5[:]) == c4 &&
      @norm.nfkd_cps(c1[:]) == c5 &&
      @norm.nfkd_cps(c2[:]) == c5 &&
      @norm.nfkd_cps(c3[:]) == c5 &&
      @norm.nfkd_cps(c4[:]) == c5 &&
      @norm.nfkd_cps(c5[:]) == c5
    if !ok {
      failed += 1
      if printed < 10 {
        println("  NORM FAIL: \{line}")
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn run_grapheme_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    total += 1
    let (cps, expected) = parse_break_case(line)
    let actual = @segment.grapheme_breaks_cps(cps[:])
    if actual != expected {
      failed += 1
      if printed < 10 {
        println("  GRAPHEME FAIL: \{line_v.trim()}")
        println(
          "    expected=\{@debug.to_string(expected)} actual=\{@debug.to_string(actual)}",
        )
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn run_word_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    total += 1
    let (cps, expected) = parse_break_case(line)
    let actual = @segment.word_breaks_cps(cps[:])
    if actual != expected {
      failed += 1
      if printed < 10 {
        println("  WORD FAIL: \{line_v.trim()}")
        println(
          "    expected=\{@debug.to_string(expected)} actual=\{@debug.to_string(actual)}",
        )
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn run_sentence_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    total += 1
    let (cps, expected) = parse_break_case(line)
    let actual = @segment.sentence_breaks_cps(cps[:])
    if actual != expected {
      failed += 1
      if printed < 10 {
        println("  SENTENCE FAIL: \{line_v.trim()}")
        println(
          "    expected=\{@debug.to_string(expected)} actual=\{@debug.to_string(actual)}",
        )
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn run_linebreak_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    total += 1
    let (cps, expected) = parse_break_case(line)
    let raw = @linebreak.line_breaks_cps(cps[:])
    let actual : Array[Bool] = Array(capacity=raw.length())
    for k in raw {
      actual.push(k != None)
    }
    if actual != expected {
      failed += 1
      if printed < 15 {
        println("  LB FAIL: \{line_v.trim()}")
        println(
          "    expected=\{@debug.to_string(expected)} actual=\{@debug.to_string(actual)}",
        )
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn parse_bc(tok : StringView) -> @ucd.BidiClass {
  match tok {
    "L" => L
    "R" => R
    "AL" => AL
    "EN" => EN
    "ES" => ES
    "ET" => ET
    "AN" => AN
    "CS" => CS
    "NSM" => NSM
    "BN" => BN
    "B" => B
    "S" => S
    "WS" => WS
    "ON" => ON
    "LRE" => LRE
    "LRO" => LRO
    "RLE" => RLE
    "RLO" => RLO
    "PDF" => PDF
    "LRI" => LRI
    "RLI" => RLI
    "FSI" => FSI
    "PDI" => PDI
    _ => panic()
  }
}

///|
fn run_bidi_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  let expected_levels : Array[Int32] = []
  let expected_order : Array[Int32] = []
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    if line.has_prefix("@Levels:") {
      expected_levels.clear()
      for tok in line[8:].trim().split(" ") {
        let t = tok.trim()
        if t.length() == 0 {
          continue
        }
        if t == "x" {
          expected_levels.push(-1)
        } else {
          expected_levels.push(parse_dec(t))
        }
      }
      continue
    }
    if line.has_prefix("@Reorder:") {
      expected_order.clear()
      for tok in line[9:].trim().split(" ") {
        let t = tok.trim()
        if t.length() == 0 {
          continue
        }
        expected_order.push(parse_dec(t))
      }
      continue
    }
    let semi = match line.find(";") {
      Some(i) => i
      None => continue
    }
    let classes : Array[@ucd.BidiClass] = []
    for tok in line[:semi].trim().split(" ") {
      let t = tok.trim()
      if t.length() > 0 {
        classes.push(parse_bc(t))
      }
    }
    let bitset = parse_dec(line[semi + 1:].trim())
    for bit in 0..<3 {
      let mask = match bit {
        0 => 1
        1 => 2
        _ => 4
      }
      if (bitset & mask) == 0 {
        continue
      }
      let base_dir : @bidi.BaseDirection = match bit {
        0 => Auto
        1 => Ltr
        _ => Rtl
      }
      total += 1
      let res = @bidi.resolve_paragraph_classes(classes[:], base_dir~)
      let line_lv = res.line_levels(0, classes.length())
      let mut ok = line_lv.length() == expected_levels.length()
      if ok {
        for i in 0..<line_lv.length() {
          if expected_levels[i] >= 0 && line_lv[i] != expected_levels[i] {
            ok = false
            break
          }
        }
      }
      if ok {
        let order = res.reorder_line(0, classes.length(), omit_x9=true)
        let filtered_order : Array[Int32] = []
        for idx in order {
          if expected_levels[idx] >= 0 {
            filtered_order.push(idx)
          }
        }
        if filtered_order != expected_order {
          ok = false
        }
      }
      if !ok {
        failed += 1
        if printed < 10 {
          println("  BIDI FAIL (bit=\{bit}): \{line}")
          println(
            "    exp_lv=\{@debug.to_string(expected_levels)} act_lv=\{@debug.to_string(line_lv)}",
          )
          println("    exp_ord=\{@debug.to_string(expected_order)}")
          printed += 1
        }
      }
    }
  }
  (total, failed)
}

///|
fn run_bidi_char_test(src : String) -> (Int32, Int32) {
  let mut total = 0
  let mut failed = 0
  let mut printed = 0
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() < 5 {
      continue
    }
    total += 1
    let cps = parse_cp_list(parts[0])
    let pdir = parse_dec(parts[1])
    let base_dir : @bidi.BaseDirection = match pdir {
      0 => Ltr
      1 => Rtl
      _ => Auto
    }
    let exp_para_level = parse_dec(parts[2])
    let exp_levels : Array[Int32] = []
    for tok in parts[3].split(" ") {
      let t = tok.trim()
      if t.length() == 0 {
        continue
      }
      if t == "x" {
        exp_levels.push(-1)
      } else {
        exp_levels.push(parse_dec(t))
      }
    }
    let exp_order : Array[Int32] = []
    for tok in parts[4].split(" ") {
      let t = tok.trim()
      if t.length() > 0 {
        exp_order.push(parse_dec(t))
      }
    }
    let res = @bidi.resolve_paragraph_cps(cps[:], base_dir~)
    let line_lv = res.line_levels(0, cps.length())
    let mut ok = res.base_level == exp_para_level &&
      line_lv.length() == exp_levels.length()
    if ok {
      for i in 0..<line_lv.length() {
        if exp_levels[i] >= 0 && line_lv[i] != exp_levels[i] {
          ok = false
          break
        }
      }
    }
    let filtered_order : Array[Int32] = []
    if ok {
      let order = res.reorder_line(0, cps.length(), omit_x9=true)
      for idx in order {
        if exp_levels[idx] >= 0 {
          filtered_order.push(idx)
        }
      }
      if filtered_order != exp_order {
        ok = false
      }
    }
    if !ok {
      failed += 1
      if printed < 10 {
        println("  BIDI-CHAR FAIL: \{line}")
        println("    exp_base=\{exp_para_level} act_base=\{res.base_level}")
        println(
          "    exp_lv=\{@debug.to_string(exp_levels)} act_lv=\{@debug.to_string(line_lv)}",
        )
        println(
          "    exp_ord=\{@debug.to_string(exp_order)} act_ord=\{@debug.to_string(filtered_order)}",
        )
        printed += 1
      }
    }
  }
  (total, failed)
}

///|
fn parse_cp_range(field : StringView) -> (Int32, Int32) {
  let t = field.trim()
  match t.find("..") {
    Some(i) => (parse_hex(t[:i]), parse_hex(t[i + 2:]))
    None => {
      let cp = parse_hex(t)
      (cp, cp)
    }
  }
}

///|
fn run_math_class_test(src : String) -> (Int32, Int32) {
  let expected : Array[@ucd.MathClass?] = Array::make(0x110000, None)
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() >= 2 && parts[1].length() > 0 {
      let (lo, hi) = parse_cp_range(parts[0])
      let cls = @ucd.MathClass::from_short_name(parts[1])
      for cp in lo..<=hi {
        expected[cp] = cls
      }
    }
  }
  let mut failed = 0
  let mut printed = 0
  for cp in 0..<0x110000 {
    let act = @ucd.math_class_cp(cp)
    if act != expected[cp] {
      failed += 1
      if printed < 10 {
        println(
          "  MATHCLASS FAIL cp=\{cp}: exp=\{@debug.to_string(expected[cp])} act=\{@debug.to_string(act)}",
        )
        printed += 1
      }
    }
  }
  (0x110000, failed)
}

///|
fn run_derived_core_props_test(src : String) -> (Int32, Int32) {
  let mask = Array::make(0x110000, 0)
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() == 2 {
      let bit = match parts[1] {
        "Math" => 0
        "Alphabetic" => 1
        "Lowercase" => 2
        "Uppercase" => 3
        "ID_Start" => 4
        "ID_Continue" => 5
        "XID_Start" => 6
        "XID_Continue" => 7
        "Cased" => 8
        "Case_Ignorable" => 9
        "Default_Ignorable_Code_Point" => 10
        _ => -1
      }
      if bit >= 0 {
        let (lo, hi) = parse_cp_range(parts[0])
        for cp in lo..<=hi {
          mask[cp] = mask[cp] | (1 << bit)
        }
      }
    }
  }
  let mut failed = 0
  for cp in 0..<0x110000 {
    let m = mask[cp]
    let ok = @ucd.is_math_cp(cp) == ((m & (1 << 0)) != 0) &&
      @ucd.is_alphabetic_cp(cp) == ((m & (1 << 1)) != 0) &&
      @ucd.is_lowercase_cp(cp) == ((m & (1 << 2)) != 0) &&
      @ucd.is_uppercase_cp(cp) == ((m & (1 << 3)) != 0) &&
      @ucd.is_id_start_cp(cp) == ((m & (1 << 4)) != 0) &&
      @ucd.is_id_continue_cp(cp) == ((m & (1 << 5)) != 0) &&
      @ucd.is_xid_start_cp(cp) == ((m & (1 << 6)) != 0) &&
      @ucd.is_xid_continue_cp(cp) == ((m & (1 << 7)) != 0) &&
      @ucd.is_cased_cp(cp) == ((m & (1 << 8)) != 0) &&
      @ucd.is_case_ignorable_cp(cp) == ((m & (1 << 9)) != 0) &&
      @ucd.is_default_ignorable_cp(cp) == ((m & (1 << 10)) != 0)
    if !ok {
      failed += 1
    }
  }
  (0x110000, failed)
}

///|
fn run_proplist_test(src : String) -> (Int32, Int32) {
  let mask = Array::make(0x110000, 0)
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() >= 2 {
      let bit = match parts[1] {
        "Pattern_Syntax" => 0
        "Pattern_White_Space" => 1
        "Diacritic" => 2
        "Dash" => 3
        "Quotation_Mark" => 4
        "Hex_Digit" => 5
        "ASCII_Hex_Digit" => 6
        "Deprecated" => 7
        "Noncharacter_Code_Point" => 8
        "Bidi_Control" => 9
        "Join_Control" => 10
        "White_Space" => 11
        "Soft_Dotted" => 12
        "Variation_Selector" => 13
        _ => -1
      }
      if bit >= 0 {
        let (lo, hi) = parse_cp_range(parts[0])
        for cp in lo..<=hi {
          mask[cp] = mask[cp] | (1 << bit)
        }
      }
    }
  }
  let mut failed = 0
  for cp in 0..<0x110000 {
    let m = mask[cp]
    let ok = @ucd.is_pattern_syntax_cp(cp) == ((m & (1 << 0)) != 0) &&
      @ucd.is_pattern_white_space_cp(cp) == ((m & (1 << 1)) != 0) &&
      @ucd.is_diacritic_cp(cp) == ((m & (1 << 2)) != 0) &&
      @ucd.is_dash_cp(cp) == ((m & (1 << 3)) != 0) &&
      @ucd.is_quotation_mark_cp(cp) == ((m & (1 << 4)) != 0) &&
      @ucd.is_hex_digit_cp(cp) == ((m & (1 << 5)) != 0) &&
      @ucd.is_ascii_hex_digit_cp(cp) == ((m & (1 << 6)) != 0) &&
      @ucd.is_deprecated_cp(cp) == ((m & (1 << 7)) != 0) &&
      @ucd.is_noncharacter_cp(cp) == ((m & (1 << 8)) != 0) &&
      @ucd.is_bidi_control_cp(cp) == ((m & (1 << 9)) != 0) &&
      @ucd.is_join_control_cp(cp) == ((m & (1 << 10)) != 0) &&
      @ucd.is_white_space_cp(cp) == ((m & (1 << 11)) != 0) &&
      @ucd.is_soft_dotted_cp(cp) == ((m & (1 << 12)) != 0) &&
      @ucd.is_variation_selector_cp(cp) == ((m & (1 << 13)) != 0)
    if !ok {
      failed += 1
    }
  }
  (0x110000, failed)
}

///|
fn run_blocks_test(src : String) -> (Int32, Int32) {
  let expected : Array[String?] = Array::make(0x110000, None)
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() >= 2 {
      let (lo, hi) = parse_cp_range(parts[0])
      let name = parts[1].to_owned()
      for cp in lo..<=hi {
        expected[cp] = Some(name)
      }
    }
  }
  let mut failed = 0
  for cp in 0..<0x110000 {
    if @ucd.block_cp(cp) != expected[cp] {
      failed += 1
    }
  }
  (0x110000, failed)
}

///|
fn run_age_test(src : String) -> (Int32, Int32) {
  let expected : Array[@ucd.UnicodeAge?] = Array::make(0x110000, None)
  for line_v in src.split("\n") {
    let line = strip_comment(line_v)
    if line.length() == 0 {
      continue
    }
    let parts : Array[StringView] = []
    for p in line.split(";") {
      parts.push(p.trim())
    }
    if parts.length() >= 2 {
      let (lo, hi) = parse_cp_range(parts[0])
      let ver = parts[1]
      match ver.find(".") {
        Some(dot) => {
          let age : @ucd.UnicodeAge = {
            major: parse_dec(ver[:dot]),
            minor: parse_dec(ver[dot + 1:]),
          }
          for cp in lo..<=hi {
            expected[cp] = Some(age)
          }
        }
        None => ()
      }
    }
  }
  let mut failed = 0
  for cp in 0..<0x110000 {
    if @ucd.unicode_age_cp(cp) != expected[cp] {
      failed += 1
    }
  }
  (0x110000, failed)
}

///|
async fn read_text(path : String) -> String {
  @utf8.decode_lossy(@fs.read_binary(path))
}

///|
async fn main {
  let _ = @async.with_task_group(fn(_g) { () })
  let ucd_dir = match @env.get_env_var("UCD_DIR") {
    Some(d) => if d.length() > 0 { d } else { UCD_DIR }
    None => UCD_DIR
  }
  let mut any_fail = false
  fn report(name : String, res : (Int32, Int32)) -> Unit {
    let (total, failed) = res
    let status = if failed == 0 { "PASS" } else { "FAIL" }
    println(
      "[\{status}] \{name}: \{total - failed}/\{total} passed (\{failed} failed)",
    )
    if failed > 0 {
      any_fail = true
    }
  }
  report(
    "NormalizationTest.txt",
    run_norm_test(read_text(ucd_dir + "/NormalizationTest.txt")),
  )
  report(
    "GraphemeBreakTest.txt",
    run_grapheme_test(read_text(ucd_dir + "/auxiliary/GraphemeBreakTest.txt")),
  )
  report(
    "WordBreakTest.txt",
    run_word_test(read_text(ucd_dir + "/auxiliary/WordBreakTest.txt")),
  )
  report(
    "SentenceBreakTest.txt",
    run_sentence_test(read_text(ucd_dir + "/auxiliary/SentenceBreakTest.txt")),
  )
  report(
    "LineBreakTest.txt",
    run_linebreak_test(read_text(ucd_dir + "/auxiliary/LineBreakTest.txt")),
  )
  report("BidiTest.txt", run_bidi_test(read_text(ucd_dir + "/BidiTest.txt")))
  report(
    "BidiCharacterTest.txt",
    run_bidi_char_test(read_text(ucd_dir + "/BidiCharacterTest.txt")),
  )
  report(
    "MathClass.txt (UTR #25)",
    run_math_class_test(read_text(ucd_dir + "/MathClass.txt")),
  )
  report(
    "DerivedCoreProperties.txt",
    run_derived_core_props_test(
      read_text(ucd_dir + "/DerivedCoreProperties.txt"),
    ),
  )
  report(
    "PropList.txt",
    run_proplist_test(read_text(ucd_dir + "/PropList.txt")),
  )
  report("Blocks.txt", run_blocks_test(read_text(ucd_dir + "/Blocks.txt")))
  report("DerivedAge.txt", run_age_test(read_text(ucd_dir + "/DerivedAge.txt")))
  if any_fail {
    abort("Unicode 18.0.0 conformance failures")
  }
}
