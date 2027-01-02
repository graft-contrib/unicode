///|
/// Re-exports primary entrypoints from `graft-contrib/unicode` subpackages.
/// Note: `graft-contrib/unicode/dict` stays strictly opt-in and is intentionally
/// not re-exported here.
pub using @ucd {
  type GeneralCategory,
  type BidiClass,
  type BidiBracketType,
  type EastAsianWidth,
  type JoiningType,
  type IndicConjunctBreak,
  type VerticalOrientation,
  type DecompositionType,
  type NumericType,
  type MathClass,
  type UnicodeAge,
  type Script,
  general_category,
  combining_class,
  bidi_class,
  east_asian_width,
  joining_type,
  script,
  script_extensions,
  indic_conjunct_break,
  vertical_orientation,
  decomposition_type,
  numeric_type,
  decimal_digit,
  digit_value,
  unicode_age,
  block,
  math_class,
  is_emoji,
  is_emoji_presentation,
  is_extended_pictographic,
  is_default_ignorable,
  is_variation_selector,
  is_white_space,
  is_cased,
  is_case_ignorable,
  is_soft_dotted,
  is_math,
  is_alphabetic,
  is_lowercase,
  is_uppercase,
  is_id_start,
  is_id_continue,
  is_xid_start,
  is_xid_continue,
  is_pattern_syntax,
  is_pattern_white_space,
  is_diacritic,
  is_dash,
  is_quotation_mark,
  is_hex_digit,
  is_ascii_hex_digit,
  is_deprecated,
  is_noncharacter,
  is_bidi_control,
  is_join_control,
  bidi_paired_bracket,
  bidi_mirroring_glyph,
}

///|
pub using @script {resolve_scripts, script_runs}

///|
pub using @width {type AmbiguousWidth, char_width, grapheme_width, str_width}

///|
pub using @norm {
  type QuickCheck,
  nfc,
  nfd,
  nfkc,
  nfkd,
  is_nfc,
  is_nfd,
  is_nfkc,
  is_nfkd,
  stream_safe,
  canonical_decomposition,
  compose_char_pair,
}

///|
pub using @segment {
  type GraphemeIter,
  type WordIter,
  type SentenceIter,
  graphemes,
  grapheme_boundaries,
  grapheme_neighbors_window,
  next_grapheme_boundary,
  prev_grapheme_boundary,
  is_grapheme_boundary,
  words,
  word_boundaries,
  next_word_boundary,
  prev_word_boundary,
  sentences,
  sentence_boundaries,
}

///|
pub using @linebreak {
  type BreakKind,
  type LineBreakStrictness,
  type WordBreak,
  type LineBreakOptions,
  type LineBreakIter,
  line_breaks,
  line_breaks_with_sa_breaker,
}

///|
pub using @bidi {
  type BaseDirection,
  type VisualRun,
  type ParagraphBidi,
  is_pure_ltr_str,
  resolve_paragraph,
  mirror_if_rtl,
}

///|
pub using @case {
  type CaseLocale,
  to_casefold,
  to_casefold_simple,
  to_lowercase,
  to_uppercase,
  to_titlecase,
  caseless_eq,
}

///|
pub using @math {
  type MathVariant,
  to_math_styled,
  from_math_styled,
  base_math_char,
  restyle_math_char,
  to_math_styled_str,
  to_dotless,
  from_dotless,
  accent_to_combining,
  accent_to_spacing,
  decompose_accented,
  math_paired_delimiter,
  math_mirror,
}

///|
pub using @ident {
  type IdentifierProfile,
  is_valid_xid,
  is_valid_id,
  is_valid_identifier,
  is_trojan_source_safe,
  find_bidi_controls,
}
