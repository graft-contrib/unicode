///|
test "weighted prefix trie Viterbi beats greedy longest-match" {
  // Input: "abcd"
  // Greedy would pick "abc" (10) + unknown "d" (10000) -> cost 10010
  // Viterbi picks "ab" (50) + "cd" (50) -> cost 1900 (two real words)
  let dict = @dict.WordDict::from_weighted_words([
    ("abc", 10),
    ("ab", 50),
    ("cd", 50),
  ])
  assert_true(dict.contains("abc"))
  assert_true(dict.contains("ab"))
  assert_true(dict.contains("cd"))
  assert_true(!dict.contains("abcd"))
  let cps : Array[Int32] = [
    'a'.to_int(),
    'b'.to_int(),
    'c'.to_int(),
    'd'.to_int(),
  ]
  assert_eq(dict.segment_cps(cps[:], 0, 4), [2])
}

///|
test "malformed datrie bytes safely return None" {
  assert_true(@dict.WordDict::from_datrie(b"") is None)
  assert_true(@dict.WordDict::from_datrie(b"not a valid trie file") is None)
  let truncated : Bytes = b"\xD9\xFC\xD9\xFC\x00\x00\x00\x01\x00\x00\x0E\x01"
  assert_true(@dict.WordDict::from_datrie(truncated) is None)
}

///|
test "SE Asian orthographic syllable fallback for Thai, Lao, Khmer, Myanmar" {
  let th : Array[Int32] = []
  for ch in "ประเทศไทย" {
    th.push(ch.to_int())
  }
  let th_breaks = @dict.se_asian_syllable_breaks(th[:], 0, th.length())
  assert_true(th_breaks.length() >= 3)

  let lo : Array[Int32] = []
  for ch in "ສະບາຍດີ" {
    lo.push(ch.to_int())
  }
  let lo_breaks = @dict.se_asian_syllable_breaks(lo[:], 0, lo.length())
  assert_true(lo_breaks.length() >= 1)

  // Khmer coeng (U+17D2) must stay bound to the following subscript consonant
  let km : Array[Int32] = [0x1781, 0x17D2, 0x1798, 0x17C2, 0x179A] // ខ្មែរ
  let km_breaks = @dict.se_asian_syllable_breaks(km[:], 0, km.length())
  assert_true(!km_breaks.contains(1) && !km_breaks.contains(2))

  // Myanmar virama (U+1039) must stay bound to the following consonant
  let my : Array[Int32] = [0x1019, 0x103C, 0x1014, 0x103A, 0x1019, 0x102C] // မြန်မာ
  let my_breaks = @dict.se_asian_syllable_breaks(my[:], 0, my.length())
  assert_true(!my_breaks.contains(1) && !my_breaks.contains(3))
}
