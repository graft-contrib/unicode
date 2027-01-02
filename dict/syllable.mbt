///|
/// Pure MoonBit orthographic syllable-cluster breaker for Southeast Asian
/// scripts without inter-word spaces (Thai, Lao, Khmer, Myanmar).
///
/// Intended as a linguistically safe fallback when no dictionary is loaded or
/// for out-of-vocabulary runs so line breaking never splits leading vowels,
/// subscript consonants (coeng/virama), or combining tone marks from their
/// syllable base.
fn is_thai_leading_vowel(cp : Int32) -> Bool {
  cp >= 0x0E40 && cp <= 0x0E44
}

///|
fn is_thai_base(cp : Int32) -> Bool {
  (cp >= 0x0E01 && cp <= 0x0E2E) || cp == 0x0E30 || cp == 0x0E45
}

///|
fn is_thai_combining_or_post(cp : Int32) -> Bool {
  (cp >= 0x0E31 && cp <= 0x0E3A) ||
  cp == 0x0E2F ||
  cp == 0x0E32 ||
  cp == 0x0E33 ||
  (cp >= 0x0E46 && cp <= 0x0E4E)
}

///|
fn is_lao_leading_vowel(cp : Int32) -> Bool {
  cp >= 0x0EC0 && cp <= 0x0EC4
}

///|
fn is_lao_base(cp : Int32) -> Bool {
  (cp >= 0x0E81 && cp <= 0x0EAE) || cp == 0x0EB0 || cp == 0x0EDC || cp == 0x0EDD
}

///|
fn is_lao_combining_or_post(cp : Int32) -> Bool {
  (cp >= 0x0EB1 && cp <= 0x0EBC) ||
  cp == 0x0EAF ||
  cp == 0x0EB2 ||
  cp == 0x0EB3 ||
  (cp >= 0x0EC6 && cp <= 0x0ECD)
}

///|
fn is_khmer_consonant(cp : Int32) -> Bool {
  cp >= 0x1780 && cp <= 0x17B3
}

///|
fn is_khmer_coeng(cp : Int32) -> Bool {
  cp == 0x17D2
}

///|
fn is_khmer_dependent(cp : Int32) -> Bool {
  (cp >= 0x17B4 && cp <= 0x17D3) || cp == 0x17DD
}

///|
fn is_myanmar_consonant(cp : Int32) -> Bool {
  (cp >= 0x1000 && cp <= 0x102A) ||
  cp == 0x103F ||
  (cp >= 0x1050 && cp <= 0x1055)
}

///|
fn is_myanmar_virama(cp : Int32) -> Bool {
  cp == 0x1039
}

///|
fn is_myanmar_dependent(cp : Int32) -> Bool {
  (cp >= 0x102B && cp <= 0x103E) ||
  (cp >= 0x1056 && cp <= 0x1059) ||
  (cp >= 0x105E && cp <= 0x1060) ||
  (cp >= 0x1062 && cp <= 0x1064) ||
  (cp >= 0x1067 && cp <= 0x106D) ||
  (cp >= 0x1071 && cp <= 0x1074) ||
  (cp >= 0x1082 && cp <= 0x108D) ||
  cp == 0x108F ||
  (cp >= 0x109A && cp <= 0x109D)
}

///|
fn is_thai_cp(cp : Int32) -> Bool {
  cp >= 0x0E00 && cp <= 0x0E7F
}

///|
fn is_lao_cp(cp : Int32) -> Bool {
  cp >= 0x0E80 && cp <= 0x0EFF
}

///|
fn is_khmer_cp(cp : Int32) -> Bool {
  cp >= 0x1780 && cp <= 0x17FF
}

///|
fn is_myanmar_cp(cp : Int32) -> Bool {
  cp >= 0x1000 && cp <= 0x109F
}

///|
/// Returns interior scalar indices in `(start, end)` where orthographic
/// syllable boundaries occur for Thai, Lao, Khmer, and Myanmar text.
pub fn se_asian_syllable_breaks(
  cps : ArrayView[Int32],
  start : Int32,
  end : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  if end - start < 2 {
    return out
  }
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > cps.length() { cps.length() } else { end }
  let mut i = lo + 1
  while i < hi {
    let prev = cps[i - 1]
    let cur = cps[i]
    let gc = @ucd.general_category_cp(cur)
    // Never split combining marks from their base
    if gc == Mn || gc == Mc {
      i += 1
      continue
    }
    let can_break = if is_thai_cp(cur) {
      if is_thai_leading_vowel(prev) || is_thai_combining_or_post(cur) {
        false
      } else {
        is_thai_leading_vowel(cur) || is_thai_base(cur)
      }
    } else if is_lao_cp(cur) {
      if is_lao_leading_vowel(prev) || is_lao_combining_or_post(cur) {
        false
      } else {
        is_lao_leading_vowel(cur) || is_lao_base(cur)
      }
    } else if is_khmer_cp(cur) {
      if is_khmer_coeng(prev) || is_khmer_dependent(cur) {
        false
      } else {
        is_khmer_consonant(cur)
      }
    } else if is_myanmar_cp(cur) {
      if is_myanmar_virama(prev) || is_myanmar_dependent(cur) {
        false
      } else {
        is_myanmar_consonant(cur)
      }
    } else {
      false
    }
    if can_break {
      out.push(i)
    }
    i += 1
  }
  out
}
