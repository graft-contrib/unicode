# unicode

English | [简体中文](README.zh-CN.md)

Unicode 18.0.0 character database, UTR #25 mathematics, UAX #31 identifiers, and text algorithms for all MoonBit targets (`native`, `wasm-gc`, `js`). Pure MoonBit core with optional Graft helpers in `unicode/text` and `unicode/plugin`.

## Contents

- [Install](#install)
- [Packages](#packages)
- [Usage](#usage)
  - [Macros](#macros)
  - [Typed Normalization](#typed-normalization)
  - [Typography & Profiling](#typography--profiling)
- [Pure MoonBit](#pure-moonbit)

## Install

```bash
moon add graft-contrib/unicode
```

## Packages

| Package | Description |
| --- | --- |
| `graft-contrib/unicode` | Root package re-exporting primary Unicode 18.0.0 entry points |
| `graft-contrib/unicode/ucd` | Core character properties, scripts, BiDi classes, emoji, width, UTR #25 `MathClass`, `DecompositionType`, `NumericType`, `UnicodeAge`, and `Blocks` |
| `graft-contrib/unicode/math` | UTR #25 math classification, Mathematical Alphanumeric styling (`U+1D400..=U+1D7FF` + Letterlike holes), dotless `i`/`j`, accents, and script variation selectors |
| `graft-contrib/unicode/ident` | UAX #31 `ID`/`XID` identifier profiles, `Pattern_Syntax`/`Pattern_White_Space`, and runtime UTS #39 Trojan Source auditing |
| `graft-contrib/unicode/script` | UAX #24 script run resolution with paired bracket handling |
| `graft-contrib/unicode/width` | UAX #11 and terminal grapheme cluster display width |
| `graft-contrib/unicode/norm` | UAX #15 NFC, NFD, NFKC, NFKD normalization, quick-check, single-step decomposition/composition, and Stream-Safe |
| `graft-contrib/unicode/segment` | UAX #29 grapheme, word, and sentence boundary segmentation |
| `graft-contrib/unicode/linebreak` | UAX #14 line breaking rules including Unicode 18.0.0 hyphen handling |
| `graft-contrib/unicode/bidi` | UAX #9 bidirectional algorithm with isolates and paired brackets |
| `graft-contrib/unicode/case` | Full and simple Unicode case folding and locale-aware case mapping |
| `graft-contrib/unicode/dict` | Dictionary-backed word and line breaking for Thai, Lao, Khmer, and Myanmar |
| `graft-contrib/unicode/text` | Graft typed `NormStr[F]`, ambient typography contexts, `Segmenter`, and `profile_text` |
| `graft-contrib/unicode/plugin` | Compile-time macros for normalized literals (`ascii`/`nfc`/`nfd`/`nfkc`/`nfkd`), BiDi checks, character classes (including `XID_*` & `Math_*`), and widths |

## Usage

### Macros

Importing `graft-contrib/unicode` automatically exports `unicode/plugin` macros via `export_macros = "./plugin"` (or bind explicitly with `uses { "graft-contrib/unicode/plugin" @unicode, }` in `graft.pkg`) to validate and fold Unicode literals at compile time:

```gmbt
// Verified normalized and BiDi-safe literals
let ascii : @text.NormStr[@text.Ascii] = @unicode.ascii$|hello_ascii
let nfc : @text.NormStr[@text.Nfc] = @unicode.nfc$"cafe\u{0301}" // "café"
let nfd : @text.NormStr[@text.Nfd] = @unicode.nfd$|café          // "cafe\u{0301}"
let nfkc : @text.NormStr[@text.Nfkc] = @unicode.nfkc$|ﬁ²Ａ        // "fi2A"
let nfkd : @text.NormStr[@text.Nfkd] = @unicode.nfkd$|ﬁ²é        // "fi2e\u{0301}"
let safe : String = @unicode.safe_str$|Hello 世界 שלום

// Compiled character class predicates (ASCII bitmask + @ucd fallback)
let is_ident = @unicode.char_class!("XID_Start | '_'")
let is_math_delim = @unicode.char_class!("Math_Opening | Math_Closing | Math_Fence")
let non_ascii_letter = @unicode.char_class!("L & !Ascii")

// Compile-time display width folding
let w1 : Int32 = @unicode.width_const!("你好A")                    // 5
let w2 : Int32 = @unicode.width_const!("±", ambiguous="wide")      // 2
```

### Typed Normalization

`unicode/text` tracks normalization invariants in `NormStr[F]`, enforces zero-cost upcasts (`Ascii -> Nfc`, `Nfkc -> Nfc`), and preserves normalization across concatenation boundaries:

```gmbt
let left : @text.NormStr[@text.Nfc] = @text.normalize("cafe"[:])
let right : @text.NormStr[@text.Nfc] = @text.normalize("\u{0301}"[:])
let joined = @text.concat_norm(left, right) // "café" (still NFC)

// Zero-cost type-level upcast from Ascii to Nfc
guard @text.NormStr::from_ascii("hello") is Some(a) else { panic() }
let as_nfc : @text.NormStr[@text.Nfc] = @text.norm_as(a)
```

### Typography & Profiling

Thread locale, ambiguous width, line-break options, and base direction through `using`/`given`, or run single-pass compile-time-pruned multi-metric profiling with `profile_text`:

```gmbt
given locale : @case.CaseLocale = Turkish
given ambiguous : @width.AmbiguousWidth = Narrow
given lb : @linebreak.LineBreakOptions = @linebreak.LineBreakOptions::default()

let upper = @text.uppercase("istanbul"[:])                     // "İSTANBUL"
let root_upper = @text.uppercase("istanbul"[:], using locale = Root) // "ISTANBUL"

// Grapheme-safe terminal truncation and wrapping
let short = @text.truncate_display_width("你好世界"[:], 5, ellipsis="…"[:]) // "你好…"
let lines = @text.wrap_display_lines("hello world\n你好世界"[:], 6)

// Only requested metrics are compiled into the single pass
let p = @text.profile_text[
  #(width : true, graphemes : true, is_nfc : true, has_math : true, is_trojan_safe : true),
]("∑ x_i = 1"[:])
let #(width~, graphemes~, is_nfc~, has_math~, is_trojan_safe~) = p
```

## Pure MoonBit

The root `graft-contrib/unicode` package and all algorithm subpackages enforce `mbt_compat = "strict"` and work directly in standard `.mbt` with zero Graft dependency:

```mbt nocheck
// Normalization (UAX #15)

///|
let composed = @unicode.nfc("e\u{0301}") // "é"

///|
let ok = @unicode.is_nfc(composed) // true

// UTR #25 math classification & Mathematical Alphanumeric styling

///|
let cls = @unicode.math_class('∑') // Some(Large)

///|
let bb_r = @unicode.to_math_styled('R', DoubleStruck) // Some('ℝ')

///|
let accent = @unicode.decompose_accented('î', dotless=true) // Some(('ı', ['\u{0302}']))

// UAX #31 identifiers & UTS #39 Trojan Source safety

///|
let valid_id = @unicode.is_valid_xid("α_1") // true

///|
let safe_src = @unicode.is_trojan_source_safe("x + y = z") // true

// Grapheme segmentation (UAX #29)

///|
let clusters = @unicode.graphemes("e\u{0301}x") // ["e\u{0301}", "x"]

///|
let spans = @unicode.GraphemeIter::new("a\u{0301}b").iter().to_array() // [(0, 2), (2, 3)]

// Display width (UAX #11) and locale-aware casing

///|
let w = @unicode.str_width("A中") // 3

///|
let wide = @unicode.str_width("±", ambiguous=Wide) // 2

///|
let tr = @unicode.to_uppercase("i", locale=Turkish) // "İ"

// BiDi resolution (UAX #9) and line breaks (UAX #14)

///|
let bidi = @unicode.resolve_paragraph("hello שלום") // base_level=0, is_pure_ltr=false

///|
let breaks = @unicode.line_breaks("hello world")
```
