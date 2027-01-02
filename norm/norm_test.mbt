///|
test "norm compose_decomposed matches nfc/nfkc on decomposed inputs including Hangul" {
  // Combining acute accent
  let nfd_e = @norm.nfd("é")
  assert_eq(@norm.compose_decomposed(nfd_e), "é")
  assert_eq(@norm.compose_decomposed_cps([0x65, 0x0301][:]), [0x00E9])
  // Pure ASCII fast path
  assert_eq(@norm.compose_decomposed("Hello, ASCII 123!"), "Hello, ASCII 123!")
  // Hangul L + V + T -> LVT syllable (한 = U+D55C = U+1112 + U+1161 + U+11AB)
  let hangul_nfd = @norm.nfd("한글")
  assert_eq(@norm.compose_decomposed(hangul_nfd), "한글")
  assert_eq(@norm.compose_decomposed_cps([0x1112, 0x1161, 0x11AB][:]), [0xD55C])
  // NFKD -> NFKC composition
  let nfkd_s = @norm.nfkd("ﬁé²")
  assert_eq(@norm.compose_decomposed(nfkd_s), @norm.nfkc("ﬁé²"))
  // Multi-mark canonically ordered sequence
  let multi = @norm.nfd("ệ")
  assert_eq(@norm.compose_decomposed(multi), "ệ")
  // Empty string
  assert_eq(@norm.compose_decomposed(""), "")
  assert_eq(@norm.compose_decomposed_cps([][:]), [])
}

///|
test "norm quick_check cutoffs and Maybe handling across all 4 forms" {
  assert_eq(@norm.nfd_quick_check("Hello\u{00A0}"), Yes)
  assert_eq(@norm.nfkd_quick_check("Hello\u{00A0}"), No)
  assert_eq(@norm.nfc_quick_check("Hello\u{00A0}"), Yes)
  assert_eq(@norm.nfkc_quick_check("Hello\u{00A0}"), No)
  assert_eq(@norm.nfc_quick_check("e\u{0301}"), Maybe)
  assert_true(!@norm.is_nfc("e\u{0301}"))
  assert_true(@norm.is_nfd("e\u{0301}"))
  assert_true(@norm.is_nfc("é"))
  assert_true(!@norm.is_nfd("é"))
}
