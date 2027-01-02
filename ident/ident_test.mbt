///|
test "UAX #31 identifiers across Default, Programming, and Hyphenated profiles" {
  assert_true(@ident.is_valid_xid("alpha"))
  assert_true(@ident.is_valid_xid("αβγ_1"))
  assert_true(@ident.is_valid_xid("变量名"))
  assert_true(!@ident.is_valid_xid(""))
  assert_true(!@ident.is_valid_xid("1abc"))
  assert_true(!@ident.is_valid_xid("_foo"))
  assert_true(!@ident.is_valid_xid("foo-bar"))
  assert_true(!@ident.is_valid_xid("foo bar"))

  assert_true(@ident.is_valid_id("alpha1"))
  assert_true(!@ident.is_valid_id(""))
  assert_true(!@ident.is_valid_id("9lives"))

  // Programming profile allows leading '_'
  assert_true(@ident.is_valid_identifier("_private_1", profile=Programming))
  assert_true(@ident.is_valid_identifier("_", profile=Programming))
  assert_true(!@ident.is_valid_identifier("foo-bar", profile=Programming))
  assert_true(!@ident.is_valid_identifier("1foo", profile=Programming))

  // Hyphenated profile allows '-' inside identifiers (CSS / Typst style)
  assert_true(@ident.is_valid_identifier("line-break", profile=Hyphenated))
  assert_true(@ident.is_valid_identifier("_my-ident-2", profile=Hyphenated))
  assert_true(!@ident.is_valid_identifier("-leading", profile=Hyphenated))

  // Pattern_Syntax & Pattern_White_Space
  assert_true(@ident.is_pattern_syntax('+'))
  assert_true(@ident.is_pattern_syntax('('))
  assert_true(!@ident.is_pattern_syntax('_'))
  assert_true(!@ident.is_pattern_syntax('a'))
  assert_true(@ident.is_pattern_white_space(' '))
  assert_true(@ident.is_pattern_white_space('\n'))
  assert_true(@ident.is_pattern_white_space('\u{200E}'))
  assert_true(!@ident.is_pattern_white_space('\u{00A0}'))
}

///|
test "UTS #39 runtime Trojan Source BiDi control auditing" {
  assert_true(@ident.is_trojan_source_safe("Hello 世界 שלום"))
  assert_true(!@ident.is_trojan_source_safe("abc\u{202E}def"))
  assert_true(!@ident.is_trojan_source_safe("x\u{2066}y\u{2069}z"))
  assert_eq(@ident.find_bidi_controls("clean text"), [])
  assert_eq(@ident.find_bidi_controls("a\u{202E}b\u{2069}"), [
    (1, '\u{202E}'),
    (3, '\u{2069}'),
  ])
}
