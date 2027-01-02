///|
/// UTR #25 Unicode Mathematics utilities:
/// - `MathClass` classification & operator/delimiter predicates
/// - Mathematical Alphanumeric Symbols (`U+1D400..=U+1D7FF` + all Letterlike
///   Symbols holes) forward & reverse styling (`MathVariant`)
/// - Dotless `i`/`j` and combining/spacing math accent helpers
/// - Mathematical delimiter pairing, RTL mirroring, and standardized script
///   variation selectors (`U+FE00` chancery / `U+FE01` roundhand)
pub using @ucd {type MathClass, math_class, math_class_cp, is_math, is_math_cp}

///|
/// Returns `true` if `cls` is a mathematical delimiter class (`Opening`, `Closing`,
/// or `Fence`).
pub fn is_delimiter_class(cls : MathClass) -> Bool {
  match cls {
    Opening | Closing | Fence => true
    _ => false
  }
}

///|
/// Returns `true` if `cls` is stretchy by default in UTR #25 (`Opening`,
/// `Closing`, or `Fence`).
pub fn is_stretchy_class(cls : MathClass) -> Bool {
  is_delimiter_class(cls)
}

///|
/// Returns `true` if `cls` is an operator class (`Binary`, `Large`, `Relation`,
/// `Unary`, or `Vary`).
pub fn is_operator_class(cls : MathClass) -> Bool {
  match cls {
    Binary | Large | Relation | Unary | Vary => true
    _ => false
  }
}

///|
/// Returns `true` if `ch` has a UTR #25 delimiter class (`Opening`, `Closing`,
/// or `Fence`).
pub fn is_delimiter(ch : Char) -> Bool {
  match @ucd.math_class(ch) {
    Some(cls) => is_delimiter_class(cls)
    None => false
  }
}

///|
/// Returns `true` if `ch` has UTR #25 `MathClass::Large` (n-ary / big operator
/// such as `∑`, `∏`, `∫`).
pub fn is_large_operator(ch : Char) -> Bool {
  @ucd.math_class(ch) == Some(Large)
}

///|
/// Returns `true` if `ch` has UTR #25 `MathClass::Relation` (relations & arrows).
pub fn is_relation(ch : Char) -> Bool {
  @ucd.math_class(ch) == Some(Relation)
}

///|
/// Returns `true` if `ch` has UTR #25 `MathClass::Binary` or `MathClass::Vary`.
pub fn is_binary_or_vary(ch : Char) -> Bool {
  match @ucd.math_class(ch) {
    Some(Binary) | Some(Vary) => true
    _ => false
  }
}

///|
/// Returns `true` if `ch` has UTR #25 `MathClass::Diacritic`.
pub fn is_math_diacritic(ch : Char) -> Bool {
  @ucd.math_class(ch) == Some(Diacritic)
}

///|
/// Unicode Mathematical Alphanumeric style variant (UTR #25 §2.2 / §3.1).
#derive(Eq, Hash, @debug.Debug)
pub(all) enum MathVariant {
  Serif
  Bold
  Italic
  BoldItalic
  Script
  BoldScript
  Fraktur
  BoldFraktur
  DoubleStruck
  Sans
  SansBold
  SansItalic
  SansBoldItalic
  Monospace
}

///|
fn greek_offset_of(cp : Int32) -> Int32 {
  if cp >= 0x0391 && cp <= 0x03A1 {
    cp - 0x0391
  } else if cp == 0x03F4 {
    17
  } else if cp >= 0x03A3 && cp <= 0x03A9 {
    18 + (cp - 0x03A3)
  } else if cp == 0x2207 {
    25
  } else if cp >= 0x03B1 && cp <= 0x03C9 {
    26 + (cp - 0x03B1)
  } else if cp == 0x2202 {
    51
  } else if cp == 0x03F5 {
    52
  } else if cp == 0x03D1 {
    53
  } else if cp == 0x03F0 {
    54
  } else if cp == 0x03D5 {
    55
  } else if cp == 0x03F1 {
    56
  } else if cp == 0x03D6 {
    57
  } else {
    -1
  }
}

///|
fn greek_cp_from_offset(off : Int32) -> Int32 {
  if off >= 0 && off <= 16 {
    0x0391 + off
  } else if off == 17 {
    0x03F4
  } else if off >= 18 && off <= 24 {
    0x03A3 + (off - 18)
  } else if off == 25 {
    0x2207
  } else if off >= 26 && off <= 50 {
    0x03B1 + (off - 26)
  } else {
    match off {
      51 => 0x2202
      52 => 0x03F5
      53 => 0x03D1
      54 => 0x03F0
      55 => 0x03D5
      56 => 0x03F1
      57 => 0x03D6
      _ => -1
    }
  }
}

///|
/// Maps a plain Unicode scalar value (`A-Z`, `a-z`, `0-9`, Greek letters and
/// symbols, dotless `ı`/`ȷ`, `∑`) to its Unicode Mathematical Alphanumeric
/// Symbols code point (honoring all 24+ Letterlike Symbols holes), or `None`
/// if no standardized code point exists for `(cp, variant)`.
pub fn to_math_styled_cp(cp : Int32, variant : MathVariant) -> Int32? {
  // Latin uppercase A..Z
  if cp >= 0x41 && cp <= 0x5A {
    let i = cp - 0x41
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D400 + i)
      Italic => Some(0x1D434 + i)
      BoldItalic => Some(0x1D468 + i)
      Script =>
        match cp {
          0x42 => Some(0x212C) // B
          0x45 => Some(0x2130) // E
          0x46 => Some(0x2131) // F
          0x48 => Some(0x210B) // H
          0x49 => Some(0x2110) // I
          0x4C => Some(0x2112) // L
          0x4D => Some(0x2133) // M
          0x52 => Some(0x211B) // R
          _ => Some(0x1D49C + i)
        }
      BoldScript => Some(0x1D4D0 + i)
      Fraktur =>
        match cp {
          0x43 => Some(0x212D) // C
          0x48 => Some(0x210C) // H
          0x49 => Some(0x2111) // I
          0x52 => Some(0x211C) // R
          0x5A => Some(0x2128) // Z
          _ => Some(0x1D504 + i)
        }
      DoubleStruck =>
        match cp {
          0x43 => Some(0x2102) // C
          0x48 => Some(0x210D) // H
          0x4E => Some(0x2115) // N
          0x50 => Some(0x2119) // P
          0x51 => Some(0x211A) // Q
          0x52 => Some(0x211D) // R
          0x5A => Some(0x2124) // Z
          _ => Some(0x1D538 + i)
        }
      BoldFraktur => Some(0x1D56C + i)
      Sans => Some(0x1D5A0 + i)
      SansBold => Some(0x1D5D4 + i)
      SansItalic => Some(0x1D608 + i)
      SansBoldItalic => Some(0x1D63C + i)
      Monospace => Some(0x1D670 + i)
    }
  }
  // Latin lowercase a..z
  if cp >= 0x61 && cp <= 0x7A {
    let i = cp - 0x61
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D41A + i)
      Italic =>
        if cp == 0x68 {
          Some(0x210E) // Planck constant ℎ
        } else {
          Some(0x1D44E + i)
        }
      BoldItalic => Some(0x1D482 + i)
      Script =>
        match cp {
          0x65 => Some(0x212F) // e
          0x67 => Some(0x210A) // g
          0x6F => Some(0x2134) // o
          _ => Some(0x1D4B6 + i)
        }
      BoldScript => Some(0x1D4EA + i)
      Fraktur => Some(0x1D51E + i)
      DoubleStruck => Some(0x1D552 + i)
      BoldFraktur => Some(0x1D586 + i)
      Sans => Some(0x1D5BA + i)
      SansBold => Some(0x1D5EE + i)
      SansItalic => Some(0x1D622 + i)
      SansBoldItalic => Some(0x1D656 + i)
      Monospace => Some(0x1D68A + i)
    }
  }
  // ASCII digits 0..9
  if cp >= 0x30 && cp <= 0x39 {
    let d = cp - 0x30
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D7CE + d)
      DoubleStruck => Some(0x1D7D8 + d)
      Sans => Some(0x1D7E2 + d)
      SansBold => Some(0x1D7EC + d)
      Monospace => Some(0x1D7F6 + d)
      _ => None
    }
  }
  // Dotless i / j
  if cp == 0x0131 {
    return match variant {
      Serif => Some(cp)
      Italic => Some(0x1D6A4)
      _ => None
    }
  }
  if cp == 0x0237 {
    return match variant {
      Serif => Some(cp)
      Italic => Some(0x1D6A5)
      _ => None
    }
  }
  // Unicode 18.0.0: U+1DF95 -> U+1D6A6 (MATHEMATICAL ITALIC SMALL LIGATURE LONG S WITH DESCENDER S)
  if cp == 0x1DF95 {
    return match variant {
      Serif => Some(cp)
      Italic => Some(0x1D6A6)
      _ => None
    }
  }
  // Greek digamma
  if cp == 0x03DC {
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D7CA)
      _ => None
    }
  }
  if cp == 0x03DD {
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D7CB)
      _ => None
    }
  }
  // Double-struck Greek & N-ary summation in Letterlike Symbols
  if variant == DoubleStruck {
    match cp {
      0x03C0 => return Some(0x213C) // ℼ
      0x03B3 => return Some(0x213D) // ℽ
      0x0393 => return Some(0x213E) // ℾ
      0x03A0 => return Some(0x213F) // ℿ
      0x2211 => return Some(0x2140) // ⅀
      _ => ()
    }
  }
  // Greek letters and symbols (5 blocks of 58 code points)
  let goff = greek_offset_of(cp)
  if goff >= 0 {
    return match variant {
      Serif => Some(cp)
      Bold => Some(0x1D6A8 + goff)
      Italic => Some(0x1D6E2 + goff)
      BoldItalic => Some(0x1D71C + goff)
      SansBold => Some(0x1D756 + goff)
      SansBoldItalic => Some(0x1D790 + goff)
      _ => None
    }
  }
  None
}

///|
/// Maps `ch` to its Unicode Mathematical Alphanumeric Symbols character under
/// `variant`, or `None` if no standardized styled character exists.
pub fn to_math_styled(ch : Char, variant : MathVariant) -> Char? {
  match to_math_styled_cp(ch.to_int(), variant) {
    Some(cp) => Some(cp.unsafe_to_char())
    None => None
  }
}

///|
/// Reverse mapping from a Unicode Mathematical Alphanumeric Symbol (including
/// all Letterlike Symbols holes) back to `(base_scalar, MathVariant)`, or
/// `None` if `cp` is not a styled mathematical alphanumeric scalar.
pub fn from_math_styled_cp(cp : Int32) -> (Int32, MathVariant)? {
  // Letterlike Symbols holes & double-struck Greek/sum
  match cp {
    0x2102 => return Some((0x43, DoubleStruck)) // ℂ
    0x210A => return Some((0x67, Script)) // ℊ
    0x210B => return Some((0x48, Script)) // ℋ
    0x210C => return Some((0x48, Fraktur)) // ℌ
    0x210D => return Some((0x48, DoubleStruck)) // ℍ
    0x210E => return Some((0x68, Italic)) // ℎ
    0x2110 => return Some((0x49, Script)) // ℐ
    0x2111 => return Some((0x49, Fraktur)) // ℑ
    0x2112 => return Some((0x4C, Script)) // ℒ
    0x2115 => return Some((0x4E, DoubleStruck)) // ℕ
    0x2119 => return Some((0x50, DoubleStruck)) // ℙ
    0x211A => return Some((0x51, DoubleStruck)) // ℚ
    0x211B => return Some((0x52, Script)) // ℛ
    0x211C => return Some((0x52, Fraktur)) // ℜ
    0x211D => return Some((0x52, DoubleStruck)) // ℝ
    0x2124 => return Some((0x5A, DoubleStruck)) // ℤ
    0x2128 => return Some((0x5A, Fraktur)) // ℨ
    0x212C => return Some((0x42, Script)) // ℬ
    0x212D => return Some((0x43, Fraktur)) // ℭ
    0x212F => return Some((0x65, Script)) // ℯ
    0x2130 => return Some((0x45, Script)) // ℰ
    0x2131 => return Some((0x46, Script)) // ℱ
    0x2133 => return Some((0x4D, Script)) // ℳ
    0x2134 => return Some((0x6F, Script)) // ℴ
    0x213C => return Some((0x03C0, DoubleStruck)) // ℼ
    0x213D => return Some((0x03B3, DoubleStruck)) // ℽ
    0x213E => return Some((0x0393, DoubleStruck)) // ℾ
    0x213F => return Some((0x03A0, DoubleStruck)) // ℿ
    0x2140 => return Some((0x2211, DoubleStruck)) // ⅀
    _ => ()
  }
  if cp < 0x1D400 || cp > 0x1D7FF {
    return None
  }
  // Latin 13 style blocks of 52 scalars (26 uppercase + 26 lowercase): 0x1D400..0x1D6A3
  if cp <= 0x1D6A3 {
    let rel = cp - 0x1D400
    let block = rel / 52
    let idx = rel % 52
    let base = if idx < 26 { 0x41 + idx } else { 0x61 + (idx - 26) }
    let variant : MathVariant = match block {
      0 => Bold
      1 => Italic
      2 => BoldItalic
      3 => Script
      4 => BoldScript
      5 => Fraktur
      6 => DoubleStruck
      7 => BoldFraktur
      8 => Sans
      9 => SansBold
      10 => SansItalic
      11 => SansBoldItalic
      _ => Monospace
    }
    // Reject reserved hole positions in 0x1D400..0x1D6A3
    if @ucd.general_category_cp(cp) == Cn {
      return None
    }
    return Some((base, variant))
  }
  // Dotless italic i / j and Unicode 18.0.0 italic ligature long s with descender s
  if cp == 0x1D6A4 {
    return Some((0x0131, Italic))
  }
  if cp == 0x1D6A5 {
    return Some((0x0237, Italic))
  }
  if cp == 0x1D6A6 {
    return Some((0x1DF95, Italic))
  }
  // Greek 5 style blocks of 58 scalars: 0x1D6A8..0x1D7C9
  if cp >= 0x1D6A8 && cp <= 0x1D7C9 {
    let rel = cp - 0x1D6A8
    let block = rel / 58
    let off = rel % 58
    let base = greek_cp_from_offset(off)
    if base < 0 {
      return None
    }
    let variant : MathVariant = match block {
      0 => Bold
      1 => Italic
      2 => BoldItalic
      3 => SansBold
      _ => SansBoldItalic
    }
    return Some((base, variant))
  }
  // Bold digamma
  if cp == 0x1D7CA {
    return Some((0x03DC, Bold))
  }
  if cp == 0x1D7CB {
    return Some((0x03DD, Bold))
  }
  // Digits: 5 blocks of 10 scalars: 0x1D7CE..0x1D7FF
  if cp >= 0x1D7CE && cp <= 0x1D7FF {
    let rel = cp - 0x1D7CE
    let block = rel / 10
    let d = rel % 10
    let variant : MathVariant = match block {
      0 => Bold
      1 => DoubleStruck
      2 => Sans
      3 => SansBold
      _ => Monospace
    }
    return Some((0x30 + d, variant))
  }
  None
}

///|
/// Reverse mapping from a styled mathematical alphanumeric character back to
/// `(base_char, MathVariant)`, or `None` if `ch` is not styled.
pub fn from_math_styled(ch : Char) -> (Char, MathVariant)? {
  match from_math_styled_cp(ch.to_int()) {
    Some((base, v)) => Some((base.unsafe_to_char(), v))
    None => None
  }
}

///|
/// Strips Mathematical Alphanumeric styling back to its plain base character,
/// returning `ch` unchanged if it is not a styled mathematical alphanumeric.
pub fn base_math_char(ch : Char) -> Char {
  match from_math_styled(ch) {
    Some((base, _)) => base
    None => ch
  }
}

///|
/// Restyles `ch` (whether already math-styled or plain) into `variant`.
pub fn restyle_math_char(ch : Char, variant : MathVariant) -> Char? {
  to_math_styled(base_math_char(ch), variant)
}

///|
/// Applies `variant` to every eligible character in `text`, preserving
/// characters without a standardized code point in `variant`.
pub fn to_math_styled_str(text : StringView, variant : MathVariant) -> String {
  let sb = StringBuilder()
  for ch in text {
    match restyle_math_char(ch, variant) {
      Some(styled) => sb.write_char(styled)
      None => sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
/// Maps dotted `i`/`j` (plain or mathematical italic) to their dotless form
/// (`ı`, `ȷ`, `𝚤`, `𝚥`) for accent placement per UTR #25 / `Soft_Dotted`.
pub fn to_dotless(ch : Char) -> Char? {
  match ch.to_int() {
    0x0069 => Some('\u{0131}') // i -> ı
    0x006A => Some('\u{0237}') // j -> ȷ
    0x1D456 => Some('\u{1D6A4}') // 𝑖 -> 𝚤
    0x1D457 => Some('\u{1D6A5}') // 𝑗 -> 𝚥
    _ => None
  }
}

///|
/// Inverse of `to_dotless`: maps dotless `ı`/`ȷ`/`𝚤`/`𝚥` back to dotted form.
pub fn from_dotless(ch : Char) -> Char? {
  match ch.to_int() {
    0x0131 => Some('i')
    0x0237 => Some('j')
    0x1D6A4 => Some('\u{1D456}')
    0x1D6A5 => Some('\u{1D457}')
    _ => None
  }
}

///|
/// Returns `true` if `ch` is a combining mark (`Mn`) classified as a UTR #25
/// mathematical diacritic.
pub fn is_combining_math_accent(ch : Char) -> Bool {
  @ucd.general_category(ch) == Mn && @ucd.math_class(ch) == Some(Diacritic)
}

///|
/// Maps common spacing / standalone math accents (such as `^`, `~`, `´`, `` ` ``,
/// `¯`, `¨`, `˙`, `ˇ`, `˘`, `°`, `→`, `←`, `↔`) to their canonical combining
/// mark (`U+0300..U+030C`, `U+20D0..U+20E1`). Returns `Some(ch)` unchanged if
/// `ch` is already a combining math accent.
pub fn accent_to_combining(ch : Char) -> Char? {
  if is_combining_math_accent(ch) {
    return Some(ch)
  }
  match ch.to_int() {
    0x0060 => Some('\u{0300}') // ` -> combining grave
    0x00B4 => Some('\u{0301}') // ´ -> combining acute
    0x005E | 0x02C6 => Some('\u{0302}') // ^ / ˆ -> combining circumflex
    0x007E | 0x02DC => Some('\u{0303}') // ~ / ˜ -> combining tilde
    0x00AF | 0x02C9 => Some('\u{0304}') // ¯ / ˉ -> combining macron
    0x02D8 => Some('\u{0306}') // ˘ -> combining breve
    0x02D9 => Some('\u{0307}') // ˙ -> combining dot above
    0x00A8 => Some('\u{0308}') // ¨ -> combining diaeresis
    0x00B0 | 0x02DA => Some('\u{030A}') // ° / ˚ -> combining ring above
    0x02DD => Some('\u{030B}') // ˝ -> combining double acute
    0x02C7 => Some('\u{030C}') // ˇ -> combining caron
    0x20D0 | 0x21BC => Some('\u{20D0}') // ↼ -> combining left harpoon above
    0x20D1 | 0x21C0 => Some('\u{20D1}') // ⇀ -> combining right harpoon above
    0x2190 => Some('\u{20D6}') // ← -> combining left arrow above
    0x2192 => Some('\u{20D7}') // → -> combining right arrow above
    0x2194 => Some('\u{20E1}') // ↔ -> combining left right arrow above
    _ => None
  }
}

///|
/// Maps a combining math accent (`U+0300..U+030C`, `U+20D0..U+20E1`) to its
/// standalone/spacing equivalent, or `None` if no standard spacing form exists.
pub fn accent_to_spacing(ch : Char) -> Char? {
  match ch.to_int() {
    0x0300 => Some('`')
    0x0301 => Some('\u{00B4}') // ´
    0x0302 => Some('^')
    0x0303 => Some('~')
    0x0304 => Some('\u{00AF}') // ¯
    0x0306 => Some('\u{02D8}') // ˘
    0x0307 => Some('\u{02D9}') // ˙
    0x0308 => Some('\u{00A8}') // ¨
    0x030A => Some('\u{02DA}') // ˚
    0x030B => Some('\u{02DD}') // ˝
    0x030C => Some('\u{02C7}') // ˇ
    0x20D0 => Some('\u{21BC}') // ↼
    0x20D1 => Some('\u{21C0}') // ⇀
    0x20D6 => Some('\u{2190}') // ←
    0x20D7 => Some('\u{2192}') // →
    0x20E1 => Some('\u{2194}') // ↔
    _ => None
  }
}

///|
/// Decomposes a precomposed accented character via UAX #15 NFD into
/// `(base, combining_marks)`. Returns `None` if `ch` does not canonically
/// decompose into a starter followed by one or more combining marks (`ccc > 0`).
/// When `dotless=true`, soft-dotted bases such as `i`/`j` are replaced with
/// their dotless variants (`ı`/`ȷ`).
pub fn decompose_accented(
  ch : Char,
  dotless~ : Bool = false,
) -> (Char, Array[Char])? {
  let cps = @norm.decompose_canonical_cp(ch.to_int())
  if cps.length() < 2 {
    return None
  }
  let base_raw = cps[0].unsafe_to_char()
  let marks : Array[Char] = Array(capacity=cps.length() - 1)
  for i in 1..<cps.length() {
    if @ucd.combining_class_cp(cps[i]) == 0 &&
      @ucd.general_category_cp(cps[i]) != Mn {
      return None
    }
    marks.push(cps[i].unsafe_to_char())
  }
  let base = if dotless {
    match to_dotless(base_raw) {
      Some(d) => d
      None => base_raw
    }
  } else {
    base_raw
  }
  Some((base, marks))
}

///|
/// Returns the paired closing/opening delimiter for `ch` (using `BidiBrackets.txt`),
/// or `None` if `ch` is not a paired delimiter.
pub fn math_paired_delimiter(ch : Char) -> Char? {
  @ucd.bidi_paired_bracket(ch)
}

///|
/// Returns the RTL mirrored mathematical glyph for `ch` (`BidiMirroring.txt`),
/// or `None` if `ch` has no mirrored counterpart.
pub fn math_mirror(ch : Char) -> Char? {
  @ucd.bidi_mirroring_glyph(ch)
}

///|
/// Returns `true` if `ch` is a mathematical standardized variation selector
/// (`U+FE00` VS1 or `U+FE01` VS2).
pub fn is_math_variation_selector(ch : Char) -> Bool {
  let cp = ch.to_int()
  cp == 0xFE00 || cp == 0xFE01
}

///|
/// Returns `true` if `ch` is a mathematical script capital letter (`ℬ`..`ℛ` or
/// `𝒜`..`𝒵`) that supports Unicode 18.0.0 chancery (`U+FE00`) and roundhand
/// (`U+FE01`) standardized variation sequences.
pub fn supports_script_style_vs(ch : Char) -> Bool {
  match from_math_styled(ch) {
    Some((base, Script)) => base >= 'A' && base <= 'Z'
    _ => false
  }
}

///|
/// Appends `U+FE00` (chancery style) to a mathematical script capital letter
/// (or returns `ch` as a string if it does not support script variation selectors).
pub fn math_script_chancery(ch : Char) -> String {
  let sb = StringBuilder()
  sb.write_char(ch)
  if supports_script_style_vs(ch) {
    sb.write_char('\u{FE00}')
  }
  sb.to_string()
}

///|
/// Appends `U+FE01` (roundhand style) to a mathematical script capital letter
/// (or returns `ch` as a string if it does not support script variation selectors).
pub fn math_script_roundhand(ch : Char) -> String {
  let sb = StringBuilder()
  sb.write_char(ch)
  if supports_script_style_vs(ch) {
    sb.write_char('\u{FE01}')
  }
  sb.to_string()
}
