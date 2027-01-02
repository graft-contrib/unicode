///|
/// UAX #24 script run resolution with `Script_Extensions` and paired bracket
/// stack handling (following UAX #24 §5 script itemization rules).
///
/// Returns one resolved `Script` per Unicode scalar value in `cps`.
/// `Common` and `Inherited` characters inherit from the surrounding resolved
/// script (or compatible `Script_Extensions`), and closing paired brackets
/// match the resolved script of their opening bracket.
fn resolve_scripts_cps(cps : ArrayView[Int32]) -> Array[@ucd.Script] {
  let n = cps.length()
  let out : Array[@ucd.Script] = Array::make(n, @ucd.Script::Common)
  if n == 0 {
    return out
  }
  let bracket_stack : Array[(Int32, @ucd.Script)] = []
  let mut last_script : @ucd.Script = @ucd.Script::Common
  let mut last_specific_idx : Int32 = -1
  let mut pending_scx : Array[Int32] = []
  for i in 0..<n {
    let cp = cps[i]
    let mut sc = @ucd.script_cp(cp)
    // Paired bracket handling per UAX #24 §5.2
    let btype = @ucd.bidi_bracket_type_cp(cp)
    match btype {
      Open => {
        match @ucd.bidi_paired_bracket_cp(cp) {
          Some(close_cp) =>
            if bracket_stack.length() < 64 {
              bracket_stack.push((close_cp, last_script))
            }
          None => ()
        }
        sc = if last_script == @ucd.Script::Common {
          @ucd.Script::Common
        } else {
          last_script
        }
        out[i] = sc
        if sc == @ucd.Script::Common {
          pending_scx.push(i)
        }
        continue
      }
      Close => {
        let mut matched : @ucd.Script? = None
        let mut j = bracket_stack.length() - 1
        while j >= 0 {
          if bracket_stack[j].0 == cp {
            matched = Some(bracket_stack[j].1)
            while bracket_stack.length() > j {
              let _ = bracket_stack.pop()
            }
            break
          }
          j -= 1
        }
        match matched {
          Some(msc) =>
            if msc != @ucd.Script::Common && msc != @ucd.Script::Inherited {
              out[i] = msc
              last_script = msc
              continue
            }
          None => ()
        }
      }
      None => ()
    }
    if sc != @ucd.Script::Common &&
      sc != @ucd.Script::Inherited &&
      sc != @ucd.Script::Unknown {
      // Backfill earlier Common/Inherited chars if compatible with scx
      if last_specific_idx < 0 || !pending_scx.is_empty() {
        for pidx in pending_scx {
          if @ucd.has_script_extension_cp(cps[pidx], sc) ||
            !@ucd.has_explicit_scx_cp(cps[pidx]) {
            out[pidx] = sc
          }
        }
        pending_scx = []
      }
      out[i] = sc
      last_script = sc
      last_specific_idx = i
      // Update any open brackets whose script was still Common
      for k in 0..<bracket_stack.length() {
        if bracket_stack[k].1 == @ucd.Script::Common {
          bracket_stack[k] = (bracket_stack[k].0, sc)
        }
      }
    } else if sc == @ucd.Script::Inherited || sc == @ucd.Script::Common {
      if last_script != @ucd.Script::Common &&
        last_script != @ucd.Script::Inherited &&
        (
          !@ucd.has_explicit_scx_cp(cp) ||
          @ucd.has_script_extension_cp(cp, last_script)
        ) {
        out[i] = last_script
      } else {
        out[i] = sc
        pending_scx.push(i)
      }
    } else {
      out[i] = sc
    }
  }
  out
}

///|
/// UAX #24 script run resolution with `Script_Extensions` and paired bracket
/// stack handling (following UAX #24 §5 script itemization rules).
///
/// Returns one resolved `Script` per Unicode scalar value in `chars`.
/// `Common` and `Inherited` characters inherit from the surrounding resolved
/// script (or compatible `Script_Extensions`), and closing paired brackets
/// match the resolved script of their opening bracket.
pub fn resolve_scripts_chars(chars : ArrayView[Char]) -> Array[@ucd.Script] {
  let cps : Array[Int32] = Array(capacity=chars.length())
  for ch in chars {
    cps.push(ch.to_int())
  }
  resolve_scripts_cps(cps[:])
}

///|
/// Resolves UAX #24 scripts for a `StringView`, returning one `Script` per
/// Unicode scalar value.
pub fn resolve_scripts(text : StringView) -> Array[@ucd.Script] {
  let cps : Array[Int32] = Array(capacity=text.length())
  for ch in text {
    cps.push(ch.to_int())
  }
  resolve_scripts_cps(cps[:])
}

///|
/// Groups contiguous scalar indices sharing the same resolved script into
/// `(start_utf16, end_utf16, script)` runs.
pub fn script_runs(text : StringView) -> Array[(Int32, Int32, @ucd.Script)] {
  let cps : Array[Int32] = Array(capacity=text.length())
  let starts : Array[Int32] = Array(capacity=text.length())
  let mut off = 0
  for ch in text {
    let cp = ch.to_int()
    starts.push(off)
    cps.push(cp)
    off += if cp > 0xFFFF { 2 } else { 1 }
  }
  let n = cps.length()
  if n == 0 {
    return []
  }
  let resolved = resolve_scripts_cps(cps[:])
  let runs : Array[(Int32, Int32, @ucd.Script)] = []
  let mut cur_start = starts[0]
  let mut cur_sc = resolved[0]
  for i in 1..<n {
    if resolved[i] != cur_sc {
      runs.push((cur_start, starts[i], cur_sc))
      cur_start = starts[i]
      cur_sc = resolved[i]
    }
  }
  runs.push((cur_start, off, cur_sc))
  runs
}
