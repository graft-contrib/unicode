///|
test "differential parity: eval_nfc & eval_nfkc match @norm on Unicode 18.0 corpus" {
  let samples = [
    "", "hello, world! 0123456789", "café naïve résumé", "e\u{0301}", "A\u{030A}",
    "a\u{0323}\u{0302}", "a\u{0302}\u{0323}", "\u{1100}\u{1161}\u{11A8}", // Hangul L + V + T -> 각
     "\u{AC01}", "\u{FB01}", // ﬁ -> fi in NFKC
     "\u{00B2}", // ² -> 2 in NFKC
     "\u{FF21}\u{FF22}\u{FF23}", // ＡＢＣ -> ABC in NFKC
     "\u{212B}", // Angstrom sign -> Å
     "\u{1E0B}\u{0323}", // ḋ + dot below -> ḍ + dot above
     "\u{00C5}\u{0301}", "\u{2126}", // Ohm sign -> Ω
     "\u{00A0}", // NBSP -> space in NFKC
     "\u{1D400}", // Mathematical Bold Capital A -> A in NFKC
     "\u{F900}", // CJK Compatibility Ideograph -> 豈
     "日本語テスト e\u{0301} \u{FB03} \u{3300}",
  ]
  for s in samples {
    assert_eq(eval_nfc(s), @norm.nfc(s))
    assert_eq(eval_nfkc(s), @norm.nfkc(s))
    assert_eq(eval_nfd(s), @norm.nfd(s))
    assert_eq(eval_nfkd(s), @norm.nfkd(s))
  }
}

///|
test "differential parity: eval_str_width, eval_char_width & eval_ccc match @width/@ucd" {
  let samples = [
    "", "hello", "你好A", "e\u{0301}", "A\u{0300}\u{0301}B", "👨‍👩‍👧‍👦",
    "🇯🇵🇺🇸", "❤\u{FE0F}", "❤\u{FE0E}", "±αβγ", "\u{0000}\u{0007}\u{001B}x\u{007F}",
    "\u{200B}abc\u{FEFF}", "한글テスト123", "👋🏽", "\u{0915}\u{094D}\u{0937}", // Devanagari conjunct (GB9c)
  ]
  for s in samples {
    assert_eq(eval_str_width(s), @width.str_width(s))
    assert_eq(
      eval_str_width(s, ambiguous_wide=true),
      @width.str_width(s, ambiguous=Wide),
    )
  }
  // Exhaustive ASCII & Latin-1 scalar width check
  for cp in 0..<256 {
    assert_eq(eval_char_width(cp), @width.char_width_cp(cp))
    assert_eq(
      eval_char_width(cp, ambiguous_wide=true),
      @width.char_width_cp(cp, ambiguous=Wide),
    )
  }
  // Exhaustive BMP Canonical Combining Class parity against @ucd
  for cp in 0..<0x10000 {
    assert_eq(eval_ccc(cp), @ucd.combining_class_cp(cp))
  }
}
