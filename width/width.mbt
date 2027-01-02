///|
#derive(Eq, Hash, @debug.Debug)
pub(all) enum AmbiguousWidth {
  Narrow
  Wide
}

///|
/// Returns the terminal column width of a single Unicode scalar value using
/// Unicode 18.0.0 East_Asian_Width, General_Category, Emoji_Presentation, and
/// Default_Ignorable properties.
///
/// - `0` for C0/C1 controls, DEL, combining marks (`Mn`/`Me`), `Cf`, ZWJ,
///   variation selectors, Default_Ignorable, and terminal image placeholder diacritics.
/// - `2` for `W`, `F`, and `Emoji_Presentation` scalars.
/// - `1` or `2` for `A` (East Asian Ambiguous), controlled by `ambiguous`.
/// - `1` otherwise.
pub fn char_width_cp(cp : Int32, ambiguous~ : AmbiguousWidth = Narrow) -> Int32 {
  // Printable ASCII fast path
  if cp >= 0x20 && cp < 0x7F {
    return 1
  }
  // NUL, C0, DEL, C1
  if cp <= 0 || cp < 0x20 || (cp >= 0x7F && cp < 0xA0) {
    return 0
  }
  // Soft hyphen (U+00AD) has width 1 in POSIX wcwidth / historical terminals,
  // but 0 in modern Unicode display; keep 0 as Default_Ignorable.
  if cp == 0x200B ||
    cp == 0x200C ||
    cp == 0x200D ||
    cp == 0xFEFF ||
    @ucd.is_variation_selector_cp(cp) ||
    @ucd.is_default_ignorable_cp(cp) {
    return 0
  }
  let gc = @ucd.general_category_cp(cp)
  match gc {
    Mn | Me | Cf | Cc | Cs | Zl | Zp => return 0
    _ => ()
  }
  if @ucd.is_emoji_presentation_cp(cp) {
    return 2
  }
  match @ucd.east_asian_width_cp(cp) {
    W | F => 2
    A =>
      match ambiguous {
        Wide => 2
        Narrow => 1
      }
    _ => 1
  }
}

///|
pub fn char_width(ch : Char, ambiguous~ : AmbiguousWidth = Narrow) -> Int32 {
  char_width_cp(ch.to_int(), ambiguous~)
}

///|
/// Computes the terminal column width of a single extended grapheme cluster.
///
/// Handles:
/// - `U+FE0E` (VS15 text presentation) forcing width `1`
/// - `U+FE0F` (VS16 emoji presentation) promoting Emoji bases to width `2`
/// - Regional Indicator pairs (flags) having width `2`
/// - Emoji ZWJ sequences having width `2` (never summing components)
/// - Combining marks / skin tone modifiers contributing `0`
pub fn grapheme_width(
  cluster : StringView,
  ambiguous~ : AmbiguousWidth = Narrow,
  clamp_max~ : Int32 = 2,
) -> Int32 {
  let mut first_cp : Int32 = -1
  let mut first_w : Int32 = 0
  let mut ri_count : Int32 = 0
  let mut has_vs15 = false
  let mut has_vs16 = false
  let mut has_zwj = false
  let mut has_emoji = false
  for ch in cluster {
    let cp = ch.to_int()
    if first_cp < 0 {
      first_cp = cp
      first_w = char_width_cp(cp, ambiguous~)
      if @ucd.is_regional_indicator_cp(cp) {
        ri_count = 1
      }
      if @ucd.is_emoji_cp(cp) || @ucd.is_extended_pictographic_cp(cp) {
        has_emoji = true
      }
      continue
    }
    if cp == 0xFE0E {
      has_vs15 = true
    } else if cp == 0xFE0F {
      has_vs16 = true
    } else if cp == 0x200D {
      has_zwj = true
    } else if @ucd.is_regional_indicator_cp(cp) {
      ri_count += 1
    }
  }
  if first_cp < 0 {
    return 0
  }
  let mut w = if ri_count >= 2 {
    2
  } else if has_vs15 && has_emoji && !has_zwj {
    1
  } else if has_vs16 && has_emoji {
    2
  } else if has_zwj && has_emoji {
    2
  } else {
    first_w
  }
  if clamp_max > 0 && w > clamp_max {
    w = clamp_max
  }
  w
}

///|
/// Computes total terminal column width of a plain Unicode string (no ANSI
/// escape stripping), summing extended grapheme cluster widths.
pub fn str_width(
  text : StringView,
  ambiguous~ : AmbiguousWidth = Narrow,
  clamp_max~ : Int32 = 2,
) -> Int32 {
  // Fast path: pure printable ASCII
  let mut total : Int32 = 0
  let mut ascii_only = true
  for i in 0..<text.length() {
    let u = text.code_unit_at(i).to_int()
    if u < 0x20 || u >= 0x7F {
      ascii_only = false
      break
    }
  }
  if ascii_only {
    return text.length()
  }
  for cluster in @segment.graphemes(text) {
    total += grapheme_width(cluster, ambiguous~, clamp_max~)
  }
  total
}
