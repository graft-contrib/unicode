///|
async test "libdatrie parses real /usr/share/libthai/thbrk.tri and segments Thai" {
  let bytes = @fs.read_binary("/usr/share/libthai/thbrk.tri") catch {
    _ => return
  }
  let dict = @dict.WordDict::from_datrie(bytes).unwrap()
  assert_true(dict.contains("ภาษา"))
  assert_true(dict.contains("ไทย"))
  assert_true(dict.contains("ประเทศ"))
  assert_true(dict.contains("สวัสดี"))
  assert_true(dict.contains("คอมพิวเตอร์"))
  let s = "ภาษาไทยคอมพิวเตอร์"
  let breaks = @dict.line_breaks_with_dict(s, Some(dict))
  let offsets : Array[Int32] = []
  for p in breaks {
    if p.1 == Allowed {
      offsets.push(p.0)
    }
  }
  // ภาษา (4) | ไทย (3) | คอมพิวเตอร์ (11)
  assert_true(offsets.contains(4))
  assert_true(offsets.contains(7))
}
