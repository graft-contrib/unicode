///|
test "ucd basic properties" {
  assert_eq(@unicode.general_category('A'), Lu)
  assert_eq(@unicode.general_category('中'), Lo)
  assert_eq(@unicode.bidi_class('א'), R)
  assert_eq(@unicode.bidi_class('م'), AL)
  assert_eq(@unicode.bidi_mirroring_glyph('('), Some(')'))
  assert_eq(@unicode.bidi_paired_bracket('['), Some(']'))
  assert_eq(@unicode.east_asian_width('中'), W)
  assert_eq(@unicode.east_asian_width('a'), Na)
  assert_true(@unicode.is_emoji_presentation('😀'))
  assert_true(@unicode.is_variation_selector('\u{FE0F}'))
  assert_true(@unicode.is_white_space(' '))
  assert_eq(@unicode.indic_conjunct_break('\u{094D}'), Linker)
}

///|
test "script UAX #24 resolution with paired brackets" {
  let runs = @unicode.script_runs("Hello (世界) مرحبا!")
  assert_true(runs.length() >= 3)
  assert_eq(runs[0].2, Latin)
  assert_true(runs.iter().any(fn(r) { r.2 == Han }))
  assert_true(runs.iter().any(fn(r) { r.2 == Arabic }))
}

///|
test "width grapheme and variation selectors" {
  assert_eq(@unicode.char_width('a'), 1)
  assert_eq(@unicode.char_width('中'), 2)
  assert_eq(@unicode.char_width('\u{0301}'), 0)
  assert_eq(@unicode.char_width('±', ambiguous=Narrow), 1)
  assert_eq(@unicode.char_width('±', ambiguous=Wide), 2)
  assert_eq(@unicode.grapheme_width("👨‍👩‍👧‍👦"), 2)
  assert_eq(@unicode.grapheme_width("🇺🇸"), 2)
  assert_eq(@unicode.grapheme_width("\u{2764}\u{FE0F}"), 2)
  assert_eq(@unicode.grapheme_width("\u{2764}\u{FE0E}"), 1)
  assert_eq(@unicode.str_width("a中😀"), 5)
}

///|
test "norm NFC NFD NFKC NFKD and stream_safe" {
  let e_acute = "e\u{0301}"
  assert_eq(@unicode.nfc(e_acute), "é")
  assert_eq(@unicode.nfd("é"), e_acute)
  assert_true(@unicode.is_nfc("é"))
  assert_true(!@unicode.is_nfc(e_acute))
  assert_eq(@unicode.nfkc("ﬁ"), "fi")
  assert_eq(@unicode.nfkd("²"), "2")
  assert_true(@unicode.stream_safe("a").length() == 1)
  let many = "a" + "\u{0301}".repeat(40)
  assert_true(@unicode.stream_safe(many).contains("\u{034F}"))
}

///|
test "segment graphemes, words, sentences, and windowed cursor" {
  let gs = @unicode.graphemes("a\u{0301}中👨‍👩‍👧‍👦")
  assert_eq(gs.length(), 3)
  let bs = @unicode.grapheme_boundaries("ab中")
  assert_eq(bs, [0, 1, 2, 3])
  let ws = @unicode.words("Hello, world!")
  assert_true(ws.length() >= 4)
  let ss = @unicode.sentences("Hi. Bye!")
  assert_eq(ss.length(), 2)
  // Windowed cursor fast path on ASCII and CJK
  let win : Array[Int32] = [0x41, 0x42, 0x43, 0x44]
  assert_eq(
    @unicode.grapheme_neighbors_window(win[:], 2, false, false),
    Some((1, 3, true)),
  )
  // Context-insufficient when prefix ends in Extend
  let win2 : Array[Int32] = [0x0301, 0x41]
  assert_eq(@unicode.grapheme_neighbors_window(win2[:], 1, true, false), None)
}

///|
test "linebreak opportunities" {
  let br = @unicode.line_breaks("foo bar\nbaz")
  assert_true(br.iter().any(fn(p) { p.0 == 4 && p.1 == Allowed }))
  assert_true(br.iter().any(fn(p) { p.0 == 8 && p.1 == Mandatory }))
  assert_true(br.iter().any(fn(p) { p.0 == 11 && p.1 == Mandatory }))
}

///|
test "bidi pure LTR fast path, per-line L1, visual_runs, and L4 mirroring" {
  let ltr = @unicode.resolve_paragraph("Hello 123")
  assert_true(ltr.is_pure_ltr)
  assert_eq(ltr.base_level, 0)
  let mixed = @unicode.resolve_paragraph("ab אב  ")
  assert_true(!mixed.is_pure_ltr)
  let lv = mixed.line_levels(0, 7)
  // Trailing spaces reset to paragraph base_level (0) by per-line L1
  assert_eq(lv[5], 0)
  assert_eq(lv[6], 0)
  let runs = mixed.visual_runs(0, 7)
  assert_true(runs.length() >= 2)
  assert_eq(@unicode.mirror_if_rtl('(', 1), ')')
  assert_eq(@unicode.mirror_if_rtl('(', 0), '(')
}

///|
test "case folding, uppercase, lowercase, and Greek Final_Sigma" {
  assert_eq(@unicode.to_uppercase("straße"), "STRASSE")
  assert_eq(@unicode.to_casefold("Straße"), "strasse")
  assert_true(@unicode.caseless_eq("STRASSE", "straße"))
  assert_eq(
    @unicode.to_lowercase("ΣΟΦΟΣ"),
    "σοφός".replace_all(old="ό", new="ο"),
  )
  assert_eq(@unicode.to_lowercase("Σ"), "σ")
  assert_eq(@unicode.to_lowercase("ΟΣ"), "ος")
}

///|
test "ucd VerticalOrientation, Script::iso15924, Cased/Case_Ignorable/Soft_Dotted" {
  assert_eq(@unicode.vertical_orientation('A'), R)
  assert_eq(@unicode.vertical_orientation('中'), U)
  assert_eq(@unicode.vertical_orientation('😀'), U)
  assert_eq(@unicode.Script::Latin.iso15924(), "Latn")
  assert_eq(@unicode.Script::Han.iso15924(), "Hani")
  assert_eq(@unicode.Script::Arabic.iso15924(), "Arab")
  assert_eq(@unicode.Script::Unknown.iso15924(), "Zzzz")
  assert_eq(@unicode.Script::Common.iso15924(), "Zyyy")
  assert_eq(@unicode.Script::Inherited.iso15924(), "Zinh")
  assert_eq(@unicode.Script::Devanagari.iso15924(), "Deva")
  assert_eq(@unicode.Script::Tibetan.iso15924(), "Tibt")
  assert_true(@unicode.is_cased('A'))
  assert_true(@unicode.is_cased('ß'))
  assert_true(!@unicode.is_cased('1'))
  assert_true(@unicode.is_case_ignorable('\u{0301}'))
  assert_true(@unicode.is_case_ignorable('\''))
  assert_true(@unicode.is_soft_dotted('i'))
  assert_true(@unicode.is_soft_dotted('j'))
  assert_true(!@unicode.is_soft_dotted('a'))
}

///|
test "CaseLocale Turkish, Lithuanian, Dutch and to_titlecase" {
  assert_eq(@unicode.to_lowercase("İSTANBUL", locale=Turkish), "istanbul")
  assert_eq(@unicode.to_lowercase("IŞIK", locale=Turkish), "ışık")
  assert_eq(@unicode.to_uppercase("i", locale=Turkish), "İ")
  assert_eq(@unicode.to_casefold("I", locale=Turkish), "ı")
  assert_eq(@unicode.to_casefold("İ", locale=Turkish), "i")
  // Lithuanian More_Above and After_Soft_Dotted
  assert_eq(
    @unicode.to_lowercase("I\u{0300}", locale=Lithuanian),
    "i\u{0307}\u{0300}",
  )
  assert_eq(@unicode.to_uppercase("i\u{0307}", locale=Lithuanian), "I")
  // Dutch titlecase digraph IJ
  assert_eq(@unicode.to_titlecase("ijsland", locale=Dutch), "IJsland")
  assert_eq(@unicode.to_titlecase("hello world"), "Hello World")
  assert_eq(@unicode.to_titlecase("ﬁle"), "File")
}

///|
test "segment streaming iterators and cursor parity" {
  let samples = [
    "Hello, world!", "a\u{0301}中👨‍👩‍👧‍👦🇺🇸", "क्षत्रिय", // Devanagari GB9c Indic_Conjunct_Break
  ]
  for s in samples {
    let expected = @unicode.grapheme_boundaries(s)
    let it = @unicode.GraphemeIter::new(s)
    let got : Array[Int32] = [0]
    while true {
      match it.next() {
        Some((_, e)) => got.push(e)
        None => break
      }
    }
    assert_eq(got, expected)
    // Forward stepping parity
    let mut cur = 0
    let fwd : Array[Int32] = [0]
    while true {
      match @unicode.next_grapheme_boundary(s, cur) {
        Some(n) => {
          fwd.push(n)
          cur = n
        }
        None => break
      }
    }
    assert_eq(fwd, expected)
    // Backward stepping parity
    let mut bcur = s.length()
    let rev : Array[Int32] = [bcur]
    while true {
      match @unicode.prev_grapheme_boundary(s, bcur) {
        Some(p) => {
          rev.push(p)
          bcur = p
        }
        None => break
      }
    }
    rev.rev_in_place()
    assert_eq(rev, expected)
    for b in expected {
      assert_true(@unicode.is_grapheme_boundary(s, b))
    }
  }
  // WordIter & next/prev word boundary
  let ws = "Hello, world! 123"
  let wit = @unicode.WordIter::new(ws)
  let w_slices : Array[StringView] = []
  while true {
    match wit.next_slice() {
      Some(sl) => w_slices.push(sl)
      None => break
    }
  }
  assert_eq(w_slices, @unicode.words(ws))
  assert_eq(@unicode.next_word_boundary(ws, 0), Some(5))
  assert_eq(@unicode.prev_word_boundary(ws, 5), Some(0))
  // SentenceIter
  let ss = "Hi. Bye!"
  let sit = @unicode.SentenceIter::new(ss)
  let s_slices : Array[StringView] = []
  while true {
    match sit.next_slice() {
      Some(sl) => s_slices.push(sl)
      None => break
    }
  }
  assert_eq(s_slices, @unicode.sentences(ss))
}

///|
test "linebreak CSS options, LineBreakIter parity, and SA breaker hook" {
  // CSS `line-break: anywhere` breaks inside ASCII words
  let any_br = @unicode.line_breaks(
    "abcd",
    options=@unicode.LineBreakOptions::new(strictness=Anywhere),
  )
  assert_true(any_br.iter().any(fn(p) { p.0 == 1 && p.1 == Allowed }))
  // CSS `word-break: break-all` breaks inside Latin words
  let ba_br = @unicode.line_breaks(
    "abcd",
    options=@unicode.LineBreakOptions::new(word_break=BreakAll),
  )
  assert_true(ba_br.iter().any(fn(p) { p.0 == 1 && p.1 == Allowed }))
  // CSS `word-break: keep-all` suppresses breaks between CJK ideographs
  let ka_br = @unicode.line_breaks(
    "中文测试",
    options=@unicode.LineBreakOptions::new(word_break=KeepAll),
  )
  assert_true(!ka_br.iter().any(fn(p) { p.0 == 1 && p.1 == Allowed }))
  // CSS `line-break: loose` vs `strict` on iteration mark U+3005
  let loose_br = @unicode.line_breaks(
    "人々",
    options=@unicode.LineBreakOptions::new(strictness=Loose),
  )
  let strict_br = @unicode.line_breaks(
    "人々",
    options=@unicode.LineBreakOptions::new(strictness=Strict),
  )
  assert_true(loose_br.iter().any(fn(p) { p.0 == 1 && p.1 == Allowed }))
  assert_true(!strict_br.iter().any(fn(p) { p.0 == 1 && p.1 == Allowed }))
  // LineBreakIter exact parity
  let txt = "foo bar\r\nbaz 中文テスト 😀!"
  let expected = @unicode.line_breaks(txt)
  let it = @unicode.LineBreakIter::new(txt)
  let got : Array[(Int32, @unicode.BreakKind)] = []
  while true {
    match it.next() {
      Some(item) => got.push(item)
      None => break
    }
  }
  assert_eq(got, expected)
  // SA breaker hook
  let sa_br = @unicode.line_breaks_with_sa_breaker("ภาษาไทย", fn(
    _,
    rs,
    re,
  ) {
    if re - rs > 4 {
      [rs + 4]
    } else {
      []
    }
  })
  assert_true(sa_br.iter().any(fn(p) { p.0 == 4 && p.1 == Allowed }))
}

///|
test "bidi pure-LTR zero-alloc fast path and visual_runs_utf16 with surrogates" {
  assert_true(@unicode.is_pure_ltr_str("Hello, Café! Ελληνικά"))
  assert_true(!@unicode.is_pure_ltr_str("Hello שלום"))
  let ltr = @unicode.resolve_paragraph("Hello, world!")
  assert_true(ltr.is_pure_ltr)
  assert_eq(ltr.level_at(0), 0)
  assert_eq(ltr.line_levels(0, 5), [0, 0, 0, 0, 0])
  assert_eq(ltr.reorder_line(0, 4), [0, 1, 2, 3])
  assert_eq(ltr.visual_runs_utf16(0, 13).length(), 1)
  // Surrogate pair emoji + LTR + RTL Hebrew (mixed levels -> >= 2 visual runs)
  let s = "😀 ab אב"
  let p = @unicode.resolve_paragraph(s)
  let vruns = p.visual_runs_utf16(0, s.length())
  assert_true(vruns.length() >= 2)
  assert_eq(vruns[0].start, 0)
  // Verify total UTF-16 span covered matches s.length()
  let mut covered = 0
  for vr in vruns {
    covered += vr.end - vr.start
  }
  assert_eq(covered, s.length())
}

///|
test "ucd extended properties: MathClass, XID, Pattern, DecompositionType, Numeric, Age, Blocks" {
  // UTR #25 MathClass & UCD Math
  assert_eq(@unicode.math_class('∑'), Some(Large))
  assert_eq(@unicode.math_class('≤'), Some(Relation))
  assert_eq(@unicode.math_class('×'), Some(Binary))
  assert_eq(@unicode.math_class('+'), Some(Vary))
  assert_eq(@unicode.math_class('('), Some(Opening))
  assert_eq(@unicode.math_class(')'), Some(Closing))
  assert_eq(@unicode.math_class('|'), Some(Fence))
  assert_eq(@unicode.math_class('😀'), None)
  assert_true(@unicode.is_math('+'))
  assert_true(@unicode.is_math('∑'))
  assert_true(!@unicode.is_math('a'))

  // Extended binary properties
  assert_true(@unicode.is_alphabetic('α'))
  assert_true(@unicode.is_lowercase('α'))
  assert_true(@unicode.is_uppercase('Α'))
  assert_true(@unicode.is_xid_start('α'))
  assert_true(@unicode.is_xid_continue('0'))
  assert_true(!@unicode.is_xid_start('0'))
  assert_true(@unicode.is_pattern_syntax('+'))
  assert_true(@unicode.is_pattern_white_space(' '))
  assert_true(@unicode.is_diacritic('\u{0302}'))
  assert_true(@unicode.is_dash('—'))
  assert_true(@unicode.is_quotation_mark('"'))
  assert_true(@unicode.is_hex_digit('Ｆ'))
  assert_true(@unicode.is_ascii_hex_digit('f'))
  assert_true(!@unicode.is_ascii_hex_digit('Ｆ'))
  assert_true(@unicode.is_deprecated('\u{0149}'))
  assert_true(@unicode.is_noncharacter('\u{FFFF}'))
  assert_true(@unicode.is_bidi_control('\u{202E}'))
  assert_true(@unicode.is_join_control('\u{200D}'))

  // DecompositionType
  assert_eq(@unicode.decomposition_type('é'), Canonical)
  assert_eq(@unicode.decomposition_type('각'), Canonical)
  assert_eq(@unicode.decomposition_type('ℝ'), Font)
  assert_eq(@unicode.decomposition_type('²'), Super)
  assert_eq(@unicode.decomposition_type('₂'), Sub)
  assert_eq(@unicode.decomposition_type('½'), Fraction)
  assert_eq(@unicode.decomposition_type('ﬁ'), Compat)
  assert_eq(@unicode.decomposition_type('a'), None)

  // NumericType & decimal/digit values
  assert_eq(@unicode.numeric_type('5'), Decimal)
  assert_eq(@unicode.decimal_digit('5'), Some(5))
  assert_eq(@unicode.decimal_digit('٣'), Some(3)) // Arabic-Indic 3
  assert_eq(@unicode.numeric_type('²'), Digit)
  assert_eq(@unicode.decimal_digit('²'), None)
  assert_eq(@unicode.digit_value('²'), Some(2))
  assert_eq(@unicode.numeric_type('½'), Numeric)
  assert_eq(@unicode.digit_value('½'), None)

  // UnicodeAge & Blocks
  assert_eq(@unicode.unicode_age('A'), Some({ major: 1, minor: 1, }))
  assert_eq(@unicode.unicode_age('ℝ'), Some({ major: 1, minor: 1, }))
  assert_true(@unicode.unicode_age('😀') is Some(_))
  assert_eq(@unicode.block('A'), Some("Basic Latin"))
  assert_eq(@unicode.block('∑'), Some("Mathematical Operators"))
  assert_eq(@unicode.block('𝑥'), Some("Mathematical Alphanumeric Symbols"))

  // GeneralCategory group helpers
  assert_true(@unicode.general_category('A').is_letter())
  assert_true(@unicode.general_category('\u{0301}').is_mark())
  assert_true(@unicode.general_category('9').is_number())
  assert_true(@unicode.general_category('.').is_punctuation())
  assert_true(@unicode.general_category('∑').is_symbol())
  assert_true(@unicode.general_category(' ').is_separator())
  assert_true(@unicode.general_category('\n').is_other())

  // Single-step decomposition & composition + math/ident root re-exports
  assert_eq(@unicode.canonical_decomposition('é'), Some(['e', '\u{0301}']))
  assert_eq(@unicode.compose_char_pair('e', '\u{0301}'), Some('é'))
  assert_eq(@unicode.to_math_styled('R', DoubleStruck), Some('ℝ'))
  assert_eq(@unicode.from_math_styled('ℝ'), Some(('R', DoubleStruck)))
  assert_eq(@unicode.to_dotless('i'), Some('ı'))
  assert_eq(
    @unicode.decompose_accented('î', dotless=true),
    Some(('ı', ['\u{0302}'])),
  )
  assert_true(@unicode.is_valid_xid("α_1"))
  assert_true(@unicode.is_valid_identifier("math-expr", profile=Hyphenated))
  assert_true(@unicode.is_trojan_source_safe("x + y = z"))
  assert_true(!@unicode.is_trojan_source_safe("x\u{202E}y"))
}
