///|
/// UAX #31 Unicode Identifier and Pattern Syntax + UTS #39 Trojan Source
/// BiDi control auditing.
pub using @ucd {
  is_id_start,
  is_id_start_cp,
  is_id_continue,
  is_id_continue_cp,
  is_xid_start,
  is_xid_start_cp,
  is_xid_continue,
  is_xid_continue_cp,
  is_pattern_syntax,
  is_pattern_syntax_cp,
  is_pattern_white_space,
  is_pattern_white_space_cp,
  is_bidi_control,
  is_bidi_control_cp,
}

///|
/// Identifier syntax profile for `is_valid_identifier`.
#derive(Eq, Hash, @debug.Debug)
pub(all) enum IdentifierProfile {
  /// Strict UAX #31 Default Identifier: `XID_Start XID_Continue*`
  Default
  /// Programming language profile (Rust/MoonBit/Graft style):
  /// `(XID_Start | '_') XID_Continue*`, rejecting a lone `"_"` only when
  /// `allow_lone_underscore=false` (default `true`).
  Programming
  /// Hyphenated identifier profile (Typst / CSS / Lisp style):
  /// `(XID_Start | '_') (XID_Continue | '-')*`
  Hyphenated
}

///|
/// Returns `true` iff `text` is a non-empty strict UAX #31 Default Identifier
/// (`XID_Start XID_Continue*`).
pub fn is_valid_xid(text : StringView) -> Bool {
  let mut first = true
  for ch in text {
    let cp = ch.to_int()
    if first {
      if !@ucd.is_xid_start_cp(cp) {
        return false
      }
      first = false
    } else if !@ucd.is_xid_continue_cp(cp) {
      return false
    }
  }
  !first
}

///|
/// Returns `true` iff `text` is a non-empty UAX #31 `ID_Start ID_Continue*`
/// identifier.
pub fn is_valid_id(text : StringView) -> Bool {
  let mut first = true
  for ch in text {
    let cp = ch.to_int()
    if first {
      if !@ucd.is_id_start_cp(cp) {
        return false
      }
      first = false
    } else if !@ucd.is_id_continue_cp(cp) {
      return false
    }
  }
  !first
}

///|
/// Returns `true` iff `text` is a valid non-empty identifier under `profile`.
pub fn is_valid_identifier(
  text : StringView,
  profile~ : IdentifierProfile = Default,
) -> Bool {
  let mut first = true
  for ch in text {
    let cp = ch.to_int()
    if first {
      let ok = match profile {
        Default => @ucd.is_xid_start_cp(cp)
        Programming | Hyphenated => cp == 0x5F || @ucd.is_xid_start_cp(cp)
      }
      if !ok {
        return false
      }
      first = false
    } else {
      let ok = match profile {
        Default | Programming => @ucd.is_xid_continue_cp(cp)
        Hyphenated => cp == 0x2D || @ucd.is_xid_continue_cp(cp)
      }
      if !ok {
        return false
      }
    }
  }
  !first
}

///|
/// Runtime UTS #39 / Trojan Source audit: returns `true` iff `text` contains no
/// Unicode `Bidi_Control` scalars (`U+061C`, `U+200E..U+200F`, `U+202A..U+202E`,
/// `U+2066..U+2069`).
pub fn is_trojan_source_safe(text : StringView) -> Bool {
  for ch in text {
    if @ucd.is_bidi_control_cp(ch.to_int()) {
      return false
    }
  }
  true
}

///|
/// Finds all `Bidi_Control` scalars in `text`, returning `(utf16_offset, char)`
/// pairs in order.
pub fn find_bidi_controls(text : StringView) -> Array[(Int32, Char)] {
  let out : Array[(Int32, Char)] = []
  let mut off = 0
  for ch in text {
    let cp = ch.to_int()
    if @ucd.is_bidi_control_cp(cp) {
      out.push((off, ch))
    }
    off += if cp > 0xFFFF { 2 } else { 1 }
  }
  out
}
