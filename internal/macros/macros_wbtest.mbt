///|
fn mk_struct_site(
  name : String,
  struct_name : String,
  raw_args : String,
) -> @elab.DeclSite {
  let target : @elab.DeclView = Struct({
    name: struct_name,
    pkg: "graft-contrib/unicode/segment",
    vis: PubAll,
    type_params: [],
    fields: [],
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  })
  Attr(
    macro_alias="uni_gen",
    name~,
    target~,
    args=@elab.Syntax::from_raw(
      raw_args,
      kind=AttrArgs,
      span=@elab.Span::new(Empty, 0, raw_args.length()),
    ),
    span=@elab.Span::empty(),
  )
}

///|
fn mk_fn_site(
  name : String,
  fn_name : String,
  raw_args : String,
) -> @elab.DeclSite {
  let target : @elab.DeclView = Fn({
    name: fn_name,
    owner: None,
    pkg: "graft-contrib/unicode/ucd",
    vis: Private,
    type_params: [],
    params: [],
    ret_ty: Prim(Int),
    err: NoRaise,
    is_async: false,
    is_nocancel: false,
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  })
  Attr(
    macro_alias="uni_gen",
    name~,
    target~,
    args=@elab.Syntax::from_raw(
      raw_args,
      kind=AttrArgs,
      span=@elab.Span::new(Empty, 0, raw_args.length()),
    ),
    span=@elab.Span::empty(),
  )
}

///|
fn expect_err(
  f : () -> @elab.DeclOut raise @elab.ElabFail,
  needle : String,
) -> Unit raise {
  let msg = try {
    let _ = f()
    ""
  } catch {
    @elab.ElabFail::Failed(d) => d.message
    _ => ""
  }
  assert_true(!msg.is_empty())
  assert_true(msg.contains(needle))
}

///|
test "ucd_flag_bits rejects bit collisions, out-of-range bits, and gaps" {
  let ctx = @elab.DeclCtx::mock(pkg_name="graft-contrib/unicode/ucd")

  expect_err(
    () => {
      expand_ucd_flag_bits(
        ctx,
        mk_fn_site(
          "ucd_flag_bits", "flags_cp", "entries=\"bit|3|a|both|flag a;bit|3|b|both|flag b\"",
        ),
      )
    },
    "bit 3 collision",
  )

  expect_err(
    () => {
      expand_ucd_flag_bits(
        ctx,
        mk_fn_site(
          "ucd_flag_bits", "flags_cp", "entries=\"enum|11|2|incb|IndicConjunctBreak|both|incb;bit|12|bad|both|bad\"",
        ),
      )
    },
    "bit 12 collision",
  )

  expect_err(
    () => {
      expand_ucd_flag_bits(
        ctx,
        mk_fn_site(
          "ucd_flag_bits", "flags_cp", "width=16, entries=\"bit|16|too_high|both|bad\"",
        ),
      )
    },
    "out of range",
  )

  expect_err(
    () => {
      expand_ucd_flag_bits(
        ctx,
        mk_fn_site(
          "ucd_flag_bits", "flags_cp", "width=16, entries=\"bit|-1|neg|both|bad\"",
        ),
      )
    },
    "out of range",
  )

  expect_err(
    () => {
      expand_ucd_flag_bits(
        ctx,
        mk_fn_site(
          "ucd_flag_bits", "flags_cp", "width=4, exhaustive=true, entries=\"bit|0|a|cp|a;bit|2|c|cp|c\"",
        ),
      )
    },
    "bit 1 is unassigned",
  )

  let ok = expand_ucd_flag_bits(
    ctx,
    mk_fn_site(
      "ucd_flag_bits", "flags_cp", "width=4, exhaustive=true, entries=\"bit|0|a|both|flag a;enum|1|2|e|E|both|enum e;bit|3|d|cp|flag d\"",
    ),
  )
  let code = decl_out_debug(ok)
  assert_true(code.contains("pub fn a_cp(cp : Int32) -> Bool"))
  assert_true(code.contains("pub fn a(ch : Char) -> Bool"))
  assert_true(code.contains("E::from_code((flags_cp(cp) >> 1) & 3)"))
  assert_true(!code.contains("pub fn d(ch : Char)"))
}

///|
fn decl_out_debug(out : @elab.DeclOut) -> String {
  match out {
    Items(items~, ..) | Replace(items) => items.render_debug()
  }
}

///|
test "ucd_trie_accessors validates duplicates and emits cp + char docs" {
  let ctx = @elab.DeclCtx::mock(pkg_name="graft-contrib/unicode/ucd")

  expect_err(
    () => {
      expand_ucd_trie_accessors(
        ctx,
        mk_fn_site(
          "ucd_trie_accessors", "trie_u8", "entries=\"foo|gc|GeneralCategory|gc;foo|bc|BidiClass|bc\"",
        ),
      )
    },
    "duplicate accessor",
  )

  let ok = expand_ucd_trie_accessors(
    ctx,
    mk_fn_site(
      "ucd_trie_accessors", "trie_u8", "entries=\"combining_class|ccc|Int32|CCC;script|script|Script|Script\"",
    ),
  )
  let code = decl_out_debug(ok)
  assert_true(code.contains("trie_u8(ccc_stage1, ccc_stage2, cp)"))
  assert_true(
    code.contains(
      "Script::from_code(trie_u8(script_stage1, script_stage2, cp))",
    ),
  )
  assert_true(code.contains("/// Returns Script for `ch`."))
}

///|
test "segment_iter emits streaming and buffered iterator + collector code" {
  let ctx = @elab.DeclCtx::mock(pkg_name="graft-contrib/unicode/segment")

  let st = expand_segment_iter(
    ctx,
    mk_struct_site(
      "segment_iter", "GraphemeIter", "mode=\"streaming\", next_boundary=\"next_grapheme_boundary\", noun=\"grapheme cluster\"",
    ),
  )
  let st_code = decl_out_debug(st)
  assert_true(st_code.contains("pub fn GraphemeIter::offset"))
  assert_true(st_code.contains("pub fn GraphemeIter::next_slice"))
  assert_true(st_code.contains("pub fn GraphemeIter::iter"))

  let buf = expand_segment_iter(
    ctx,
    mk_struct_site(
      "segment_iter", "WordIter", "mode=\"buffered\", breaks_fn=\"word_breaks_cps\", slices_fn=\"words\", boundaries_fn=\"word_boundaries\", noun=\"word segment\"",
    ),
  )
  let buf_code = decl_out_debug(buf)
  assert_true(buf_code.contains("pub fn words(text : StringView)"))
  assert_true(buf_code.contains("pub fn word_boundaries(text : StringView)"))
  assert_true(buf_code.contains("pub fn WordIter::new(text : StringView)"))
  assert_true(buf_code.contains("pub fn WordIter::next_slice"))
}
