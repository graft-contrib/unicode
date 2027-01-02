///|
test "UTR #25 MathClass coverage across all 15 classes and short_name roundtrip" {
  let all_classes : Array[@math.MathClass] = [
    Normal,
    Alphabetic,
    Binary,
    Closing,
    Diacritic,
    Fence,
    GlyphPart,
    Large,
    Opening,
    Punctuation,
    Relation,
    Space,
    Unary,
    Vary,
    Special,
  ]
  for cls in all_classes {
    let short = cls.short_name()
    assert_eq(@math.MathClass::from_short_name(short), Some(cls))
    assert_eq(@math.MathClass::from_code(cls.to_code()), Some(cls))
  }
  assert_eq(@math.MathClass::from_short_name("Z"), None)
  assert_eq(@math.MathClass::from_code(0), None)
  assert_eq(@math.MathClass::from_code(16), None)

  // Representative scalars across UTR #25 classes
  assert_eq(@math.math_class('0'), Some(Normal))
  assert_eq(@math.math_class('x'), Some(Alphabetic))
  assert_eq(@math.math_class('α'), Some(Alphabetic))
  assert_eq(@math.math_class('/'), Some(Binary))
  assert_eq(@math.math_class('×'), Some(Binary))
  assert_eq(@math.math_class(')'), Some(Closing))
  assert_eq(@math.math_class('\u{0302}'), Some(Diacritic))
  assert_eq(@math.math_class('|'), Some(Fence))
  assert_eq(@math.math_class('‖'), Some(Fence))
  assert_eq(@math.math_class('∑'), Some(Large))
  assert_eq(@math.math_class('∫'), Some(Large))
  assert_eq(@math.math_class('('), Some(Opening))
  assert_eq(@math.math_class('⟨'), Some(Opening))
  assert_eq(@math.math_class('⟩'), Some(Closing))
  assert_eq(@math.math_class(','), Some(Punctuation))
  assert_eq(@math.math_class('='), Some(Relation))
  assert_eq(@math.math_class('→'), Some(Relation))
  assert_eq(@math.math_class(' '), Some(Space))
  assert_eq(@math.math_class('¬'), Some(Unary))
  assert_eq(@math.math_class('+'), Some(Vary))
  assert_eq(@math.math_class('±'), Some(Vary))
  assert_eq(@math.math_class('😀'), None)

  assert_true(@math.is_delimiter('('))
  assert_true(@math.is_delimiter('|'))
  assert_true(!@math.is_delimiter('+'))
  assert_true(@math.is_large_operator('∑'))
  assert_true(@math.is_relation('≤'))
  assert_true(@math.is_binary_or_vary('+'))
  assert_true(@math.is_binary_or_vary('×'))
  assert_true(@math.is_math_diacritic('\u{0302}'))
}

///|
test "exhaustive U+1D400..=U+1D7FF parity with Unicode 18.0.0 <font> decomposition" {
  let mut assigned = 0
  for cp in 0x1D400..<=0x1D7FF {
    let gc = @ucd.general_category_cp(cp)
    if gc == Cn {
      assert_eq(@math.from_math_styled_cp(cp), None)
    } else {
      assigned += 1
      guard @math.from_math_styled_cp(cp) is Some((base, variant)) else {
        fail("missing from_math_styled_cp mapping for U+\{cp}")
      }
      assert_eq(@math.to_math_styled_cp(base, variant), Some(cp))
      // Every assigned scalar in U+1D400..=U+1D7FF has a 1-scalar <font> decomposition to `base`
      assert_eq(@norm.compatibility_decomposition_cp(cp), Some((Font, [base])))
    }
  }
  assert_eq(assigned, 997)
}

///|
test "all 24+ Letterlike Symbols holes roundtrip and string styling" {
  let holes : Array[(Char, @math.MathVariant, Char)] = [
    ('h', Italic, '\u{210E}'),
    ('B', Script, '\u{212C}'),
    ('E', Script, '\u{2130}'),
    ('F', Script, '\u{2131}'),
    ('H', Script, '\u{210B}'),
    ('I', Script, '\u{2110}'),
    ('L', Script, '\u{2112}'),
    ('M', Script, '\u{2133}'),
    ('R', Script, '\u{211B}'),
    ('e', Script, '\u{212F}'),
    ('g', Script, '\u{210A}'),
    ('o', Script, '\u{2134}'),
    ('C', Fraktur, '\u{212D}'),
    ('H', Fraktur, '\u{210C}'),
    ('I', Fraktur, '\u{2111}'),
    ('R', Fraktur, '\u{211C}'),
    ('Z', Fraktur, '\u{2128}'),
    ('C', DoubleStruck, '\u{2102}'),
    ('H', DoubleStruck, '\u{210D}'),
    ('N', DoubleStruck, '\u{2115}'),
    ('P', DoubleStruck, '\u{2119}'),
    ('Q', DoubleStruck, '\u{211A}'),
    ('R', DoubleStruck, '\u{211D}'),
    ('Z', DoubleStruck, '\u{2124}'),
    ('π', DoubleStruck, '\u{213C}'),
    ('γ', DoubleStruck, '\u{213D}'),
    ('Γ', DoubleStruck, '\u{213E}'),
    ('Π', DoubleStruck, '\u{213F}'),
    ('∑', DoubleStruck, '\u{2140}'),
  ]
  for entry in holes {
    let (base, variant, styled) = entry
    assert_eq(@math.to_math_styled(base, variant), Some(styled))
    assert_eq(@math.from_math_styled(styled), Some((base, variant)))
    assert_eq(@math.base_math_char(styled), base)
    assert_eq(
      @math.restyle_math_char(styled, Bold),
      @math.to_math_styled(base, Bold),
    )
  }
  assert_eq(@math.to_math_styled_str("R^2", DoubleStruck), "ℝ^𝟚")
  assert_eq(@math.to_math_styled_str("ℏ", Bold), "ℏ")
  assert_eq(@math.to_math_styled_str("ℝ", Italic), "𝑅")
}

///|
test "dotless i/j, accent conversion, decomposition, delimiters, and script VS" {
  assert_eq(@math.to_dotless('i'), Some('ı'))
  assert_eq(@math.to_dotless('j'), Some('ȷ'))
  assert_eq(@math.to_dotless('\u{1D456}'), Some('\u{1D6A4}'))
  assert_eq(@math.from_dotless('ı'), Some('i'))
  assert_eq(@math.from_dotless('\u{1D6A5}'), Some('\u{1D457}'))

  assert_eq(@math.accent_to_combining('^'), Some('\u{0302}'))
  assert_eq(@math.accent_to_combining('→'), Some('\u{20D7}'))
  assert_eq(@math.accent_to_combining('\u{0302}'), Some('\u{0302}'))
  assert_eq(@math.accent_to_spacing('\u{0302}'), Some('^'))
  assert_eq(@math.accent_to_spacing('\u{20D7}'), Some('→'))

  assert_eq(@math.decompose_accented('â'), Some(('a', ['\u{0302}'])))
  assert_eq(@math.decompose_accented('î'), Some(('i', ['\u{0302}'])))
  assert_eq(
    @math.decompose_accented('î', dotless=true),
    Some(('ı', ['\u{0302}'])),
  )
  assert_eq(@math.decompose_accented('a'), None)

  assert_eq(@math.math_paired_delimiter('⟨'), Some('⟩'))
  assert_eq(@math.math_paired_delimiter('⌈'), Some('⌉'))
  assert_eq(@math.math_mirror('≤'), Some('≥'))

  assert_true(@math.is_math_variation_selector('\u{FE00}'))
  assert_true(@math.is_math_variation_selector('\u{FE01}'))
  assert_true(!@math.is_math_variation_selector('\u{FE0F}'))
  assert_eq(@math.math_script_chancery('ℬ'), "ℬ\u{FE00}")
  assert_eq(@math.math_script_roundhand('𝒜'), "𝒜\u{FE01}")
  assert_eq(@math.math_script_chancery('A'), "A")
}
