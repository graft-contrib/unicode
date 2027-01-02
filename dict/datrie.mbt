///|
const ALPHA_MAGIC : UInt32 = 0xD9FCD9FCU

///|
const DA_MAGIC : UInt32 = 0xDAFCDAFCU

///|
const TAIL_MAGIC : UInt32 = 0xDFFCDFFCU

///|
const DA_ROOT : Int32 = 2

///|
fn be_u16(b : Bytes, off : Int32) -> Int32 {
  (b[off].to_int() << 8) | b[off + 1].to_int()
}

///|
fn be_u32(b : Bytes, off : Int32) -> UInt32 {
  (b[off].to_int().reinterpret_as_uint() << 24) |
  (b[off + 1].to_int().reinterpret_as_uint() << 16) |
  (b[off + 2].to_int().reinterpret_as_uint() << 8) |
  b[off + 3].to_int().reinterpret_as_uint()
}

///|
fn be_i32(b : Bytes, off : Int32) -> Int32 {
  be_u32(b, off).reinterpret_as_int()
}

///|
priv struct AlphaRange {
  begin : Int32
  end : Int32
  code_base : Int32
}

///|
/// Zero-copy reader for binary `libdatrie` `.tri` dictionaries (big-endian
/// AlphaMap + Double-Array + Tail format, e.g. `/usr/share/libthai/thbrk.tri`).
priv struct DaTrie {
  data : Bytes
  ranges : Array[AlphaRange]
  da_cells_off : Int32
  num_cells : Int32
  tail_offs : FixedArray[Int32]
  tail_lens : FixedArray[Int32]
}

///|
fn DaTrie::parse(data : Bytes) -> DaTrie? {
  let total = data.length()
  if total < 24 {
    return None
  }
  let mut pos = 0
  // AlphaMap section
  if be_u32(data, pos) != ALPHA_MAGIC {
    return None
  }
  pos += 4
  let total_ranges = be_u32(data, pos).reinterpret_as_int()
  pos += 4
  if total_ranges < 0 || total_ranges > 65536 {
    return None
  }
  if pos + total_ranges * 8 > total {
    return None
  }
  let ranges : Array[AlphaRange] = Array(capacity=total_ranges)
  let mut code_base = 1
  for _ in 0..<total_ranges {
    let begin = be_i32(data, pos)
    let end = be_i32(data, pos + 4)
    pos += 8
    if begin < 0 || end < begin {
      return None
    }
    ranges.push({ begin, end, code_base, })
    code_base += end - begin + 1
    if code_base > 256 {
      // libdatrie AlphaChar is stored as 1-byte unsigned suffix elements
      return None
    }
  }
  // Double-Array section (cells 1 .. num_cells - 1 stored on disk; cell 0 is virtual)
  if pos + 8 > total || be_u32(data, pos) != DA_MAGIC {
    return None
  }
  pos += 4
  let num_cells = be_u32(data, pos).reinterpret_as_int()
  pos += 4
  if num_cells < 3 {
    return None
  }
  let stored_cells = num_cells - 1
  let da_bytes = stored_cells * 8
  if da_bytes < 0 || pos + da_bytes > total {
    return None
  }
  let da_cells_off = pos
  pos += da_bytes
  // Tail section
  if pos + 12 > total || be_u32(data, pos) != TAIL_MAGIC {
    return None
  }
  pos += 4
  let _first_free = be_i32(data, pos)
  pos += 4
  let num_tails = be_u32(data, pos).reinterpret_as_int()
  pos += 4
  if num_tails < 0 || num_tails > 10_000_000 {
    return None
  }
  let tail_offs = FixedArray::make(num_tails, 0)
  let tail_lens = FixedArray::make(num_tails, 0)
  for i in 0..<num_tails {
    if pos + 10 > total {
      return None
    }
    let _next_free = be_i32(data, pos)
    let _val = be_i32(data, pos + 4)
    let slen = be_u16(data, pos + 8)
    pos += 10
    if pos + slen > total {
      return None
    }
    tail_offs[i] = pos
    tail_lens[i] = slen
    pos += slen
  }
  Some({ data, ranges, da_cells_off, num_cells, tail_offs, tail_lens, })
}

///|
fn DaTrie::map_alpha(self : DaTrie, cp : Int32) -> Int32 {
  for r in self.ranges {
    if cp < r.begin {
      return -1
    }
    if cp <= r.end {
      return r.code_base + (cp - r.begin)
    }
  }
  -1
}

///|
fn DaTrie::da_base(self : DaTrie, state : Int32) -> Int32 {
  if state < 1 || state >= self.num_cells {
    return 0
  }
  be_i32(self.data, self.da_cells_off + (state - 1) * 8)
}

///|
fn DaTrie::da_check(self : DaTrie, state : Int32) -> Int32 {
  if state < 1 || state >= self.num_cells {
    return -1
  }
  be_i32(self.data, self.da_cells_off + (state - 1) * 8 + 4)
}

///|
fn DaTrie::da_walk(self : DaTrie, state : Int32, alpha : Int32) -> Int32 {
  let b = self.da_base(state)
  if b <= 0 {
    return -1
  }
  let next = b + alpha
  if next < 1 || next >= self.num_cells {
    return -1
  }
  if self.da_check(next) == state {
    next
  } else {
    -1
  }
}

///|
/// Calls `on_match(end_idx, weight)` for every dictionary entry matching a
/// prefix of `cps[start..limit]`. Zero heap allocations.
fn DaTrie::match_all(
  self : DaTrie,
  cps : ArrayView[Int32],
  start : Int32,
  limit : Int32,
  on_match : (Int32, Int32) -> Unit,
) -> Unit {
  let mut state = DA_ROOT
  let mut pos = start
  while pos < limit {
    let alpha = self.map_alpha(cps[pos])
    if alpha <= 0 {
      return
    }
    let next = self.da_walk(state, alpha)
    if next < 0 {
      return
    }
    pos += 1
    let nb = self.da_base(next)
    if nb < 0 {
      // Entered Tail suffix: match remaining bytes directly
      let tidx = -nb - 1
      if tidx < 0 || tidx >= self.tail_offs.length() {
        return
      }
      let soff = self.tail_offs[tidx]
      let slen = self.tail_lens[tidx]
      let mut k = 0
      while k < slen {
        let sb = self.data[soff + k].to_int()
        if sb == 0 {
          // Terminated key inside tail
          on_match(pos, 1)
          return
        }
        if pos >= limit {
          return
        }
        let a = self.map_alpha(cps[pos])
        if a != sb {
          return
        }
        pos += 1
        k += 1
      }
      on_match(pos, 1)
      return
    }
    // Check terminator transition (alpha == 0)
    if self.da_walk(next, 0) >= 0 {
      on_match(pos, 1)
    }
    state = next
  }
}
