///|
/// Pure Unicode/escaping codec helpers for `graft-contrib/unicode/plugin`
/// (retains strict `\b` and `\uXXXX` escape decoding not provided by `std/elab`).

///|
fn hex_nibble_upper(v : Int32) -> Char {
  let n = v & 0x0F
  if n < 10 {
    (0x30 + n).unsafe_to_char()
  } else {
    (0x41 + (n - 10)).unsafe_to_char()
  }
}

///|
fn hex_nibble_lower(v : Int32) -> Char {
  let n = v & 0x0F
  if n < 10 {
    (0x30 + n).unsafe_to_char()
  } else {
    (0x61 + (n - 10)).unsafe_to_char()
  }
}

///|
fn hex_digit_val(cu : Int32) -> Int32? {
  if cu >= 0x30 && cu <= 0x39 {
    Some(cu - 0x30)
  } else if cu >= 0x61 && cu <= 0x66 {
    Some(10 + (cu - 0x61))
  } else if cu >= 0x41 && cu <= 0x46 {
    Some(10 + (cu - 0x41))
  } else {
    None
  }
}

///|
/// Formats a Unicode scalar value in canonical `U+XXXX` (4–6 uppercase hex digits) notation.
fn format_code_point(cp : Int32) -> String {
  let sb = StringBuilder()
  sb.write_string("U+")
  if cp > 0xFFFF {
    if cp > 0xFFFFF {
      sb.write_char(hex_nibble_upper(cp >> 20))
    }
    sb.write_char(hex_nibble_upper(cp >> 16))
  }
  sb.write_char(hex_nibble_upper(cp >> 12))
  sb.write_char(hex_nibble_upper(cp >> 8))
  sb.write_char(hex_nibble_upper(cp >> 4))
  sb.write_char(hex_nibble_upper(cp))
  sb.to_string()
}

///|
/// Formats a `UInt64` as a 16-digit lowercase hexadecimal MoonBit literal (`0x...UL`).
fn format_u64_hex_lit(v : UInt64) -> String {
  let sb = StringBuilder()
  sb.write_string("0x")
  for i in 0..<16 {
    let shift = (15 - i) * 4
    let nib = ((v >> shift) & 0xFUL).to_int()
    sb.write_char(hex_nibble_lower(nib))
  }
  sb.write_string("UL")
  sb.to_string()
}

///|
/// Decodes one Unicode scalar value at UTF-16 offset `off`.
/// Returns `(scalar, next_off)`. Unpaired surrogates return their raw code unit and advance by 1.
fn decode_scalar_at(s : String, off : Int32) -> (Int32, Int32) {
  let u1 = s.code_unit_at(off).to_int()
  if u1 >= 0xD800 && u1 <= 0xDBFF && off + 1 < s.length() {
    let u2 = s.code_unit_at(off + 1).to_int()
    if u2 >= 0xDC00 && u2 <= 0xDFFF {
      let cp = 0x10000 + ((u1 - 0xD800) << 10) + (u2 - 0xDC00)
      return (cp, off + 2)
    }
  }
  (u1, off + 1)
}

///|
/// Escapes an arbitrary MoonBit `String` as a valid double-quoted MoonBit string literal.
fn escape_mbt_string(s : String) -> String {
  let buf = StringBuilder()
  buf.write_char('"')
  let len = s.length()
  let mut i = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    match cu {
      0x22 => {
        buf.write_string("\\\"")
        i += 1
      }
      0x5C => {
        buf.write_string("\\\\")
        i += 1
      }
      0x0A => {
        buf.write_string("\\n")
        i += 1
      }
      0x0D => {
        buf.write_string("\\r")
        i += 1
      }
      0x09 => {
        buf.write_string("\\t")
        i += 1
      }
      0x00 => {
        buf.write_string("\\u{0}")
        i += 1
      }
      _ =>
        if cu < 0x20 || cu == 0x7F {
          buf.write_string("\\u{")
          buf.write_char(hex_nibble_lower(cu >> 4))
          buf.write_char(hex_nibble_lower(cu))
          buf.write_char('}')
          i += 1
        } else if cu >= 0xD800 && cu <= 0xDBFF && i + 1 < len {
          let lo = s.code_unit_at(i + 1).to_int()
          if lo >= 0xDC00 && lo <= 0xDFFF {
            let cp = 0x10000 + ((cu - 0xD800) << 10) + (lo - 0xDC00)
            buf.write_char(cp.unsafe_to_char())
            i += 2
          } else {
            buf.write_string("\\u{")
            buf.write_char(hex_nibble_lower(cu >> 12))
            buf.write_char(hex_nibble_lower(cu >> 8))
            buf.write_char(hex_nibble_lower(cu >> 4))
            buf.write_char(hex_nibble_lower(cu))
            buf.write_char('}')
            i += 1
          }
        } else if cu >= 0xD800 && cu <= 0xDFFF {
          buf.write_string("\\u{")
          buf.write_char(hex_nibble_lower(cu >> 12))
          buf.write_char(hex_nibble_lower(cu >> 8))
          buf.write_char(hex_nibble_lower(cu >> 4))
          buf.write_char(hex_nibble_lower(cu))
          buf.write_char('}')
          i += 1
        } else {
          buf.write_char(cu.unsafe_to_char())
          i += 1
        }
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
/// Unescapes a MoonBit double-quoted string literal (`"..."`), returning `None`
/// if malformed or not a double-quoted string literal.
fn unescape_mbt_string(raw : String) -> String? {
  let s = raw.trim().to_owned()
  let len = s.length()
  if len < 2 ||
    s.code_unit_at(0).to_int() != 0x22 ||
    s.code_unit_at(len - 1).to_int() != 0x22 {
    return None
  }
  let buf = StringBuilder()
  let mut i = 1
  let end = len - 1
  while i < end {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0x22 {
      return None
    }
    if cu == 0x5C {
      if i + 1 >= end {
        return None
      }
      let next = s.code_unit_at(i + 1).to_int()
      match next {
        0x22 => {
          buf.write_char('"')
          i += 2
        }
        0x27 => {
          buf.write_char('\'')
          i += 2
        }
        0x5C => {
          buf.write_char('\\')
          i += 2
        }
        0x6E => {
          buf.write_char('\n')
          i += 2
        }
        0x72 => {
          buf.write_char('\r')
          i += 2
        }
        0x74 => {
          buf.write_char('\t')
          i += 2
        }
        0x62 => {
          buf.write_char((0x08).unsafe_to_char())
          i += 2
        }
        0x30 => {
          buf.write_char('\u{0}')
          i += 2
        }
        0x78 => {
          if i + 3 >= end {
            return None
          }
          guard hex_digit_val(s.code_unit_at(i + 2).to_int()) is Some(hi) else {
            return None
          }
          guard hex_digit_val(s.code_unit_at(i + 3).to_int()) is Some(lo) else {
            return None
          }
          buf.write_char(((hi << 4) | lo).unsafe_to_char())
          i += 4
        }
        0x75 =>
          if i + 2 < end && s.code_unit_at(i + 2).to_int() == 0x7B {
            let mut j = i + 3
            let mut code = 0
            let mut digits = 0
            while j < end && s.code_unit_at(j).to_int() != 0x7D {
              guard hex_digit_val(s.code_unit_at(j).to_int()) is Some(d) else {
                return None
              }
              if digits >= 6 {
                return None
              }
              code = (code << 4) | d
              digits += 1
              j += 1
            }
            if j >= end ||
              digits == 0 ||
              code > 0x10FFFF ||
              (code >= 0xD800 && code <= 0xDFFF) {
              return None
            }
            buf.write_char(code.unsafe_to_char())
            i = j + 1
          } else {
            if i + 5 >= end {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 2).to_int()) is Some(d0) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 3).to_int()) is Some(d1) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 4).to_int()) is Some(d2) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 5).to_int()) is Some(d3) else {
              return None
            }
            let code = (d0 << 12) | (d1 << 8) | (d2 << 4) | d3
            if code >= 0xD800 && code <= 0xDFFF {
              return None
            }
            buf.write_char(code.unsafe_to_char())
            i += 6
          }
        _ => return None
      }
    } else {
      let (cp, next_i) = decode_scalar_at(s, i)
      if cp >= 0xD800 && cp <= 0xDFFF {
        buf.write_char('\u{FFFD}')
      } else {
        buf.write_char(cp.unsafe_to_char())
      }
      i = next_i
    }
  }
  Some(buf.to_string())
}

///|
/// Unescapes the content of a tagged string body when the delimiter is a quoted
/// literal (`"` or `$"`) rather than a raw multiline literal (`#|` or `$|`).
fn decode_tag_literal(
  alias_name : String,
  name : String,
  delim : String,
  parts : Array[@elab.TextPart],
  splices : Array[@elab.Syntax],
  raw_body~ : String = "",
) -> Result[String, String] {
  if !splices.is_empty() || parts.length() > 1 {
    return Err(
      "unicode: @\{alias_name}.\{name} only accepts static string literals without \\{...} interpolation",
    )
  }
  let raw = if parts.length() == 1 { parts[0].text } else { raw_body }
  if delim == "\"" || delim == "$\"" {
    match unescape_mbt_string("\"\{raw}\"") {
      Some(s) => Ok(s)
      None =>
        Err(
          "unicode: @\{alias_name}.\{name} contains an invalid escape sequence in quoted string literal",
        )
    }
  } else {
    Ok(raw)
  }
}
