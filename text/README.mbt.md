# unicode/text

Graft typed Unicode text helpers: phantom-typed `NormStr[F]`, `using`/`given` ambient typography, associated-type `Segmenter` pipelines, and single-pass `profile_text` (including `is_nfkc`, `is_nfkd`, `has_math`, and `is_trojan_safe`).

## Usage

Import `graft-contrib/unicode/text` in `moon.pkg` and `graft.pkg` (`uses`).

```gmbt
// Type-tracked normalization with zero-cost upcasts and boundary-safe concat
let left : @text.NormStr[@text.Nfc] = @text.normalize("cafe"[:])
let right : @text.NormStr[@text.Nfc] = @text.normalize("\u{0301}"[:])
let joined = @text.concat_norm(left, right) // "café"

// Ambient typography capabilities via using/given
given locale : @case.CaseLocale = Turkish
given ambiguous : @width.AmbiguousWidth = Narrow
given lb : @linebreak.LineBreakOptions = @linebreak.LineBreakOptions::default()
given dir : @bidi.BaseDirection = Auto

let summary = @text.analyze_paragraph("I α"[:])
let short = @text.truncate_display_width("你好世界"[:], 5, ellipsis="…"[:])

// Compile-time pruned single-pass text profiler
let p = @text.profile_text[
  #(width : true, graphemes : true, is_pure_ltr : true, has_math : true, is_trojan_safe : true),
]("∑ x_i = 1"[:])

// Associated-type Segmenter pipelines (GraphemeSeg, WordSeg, SentenceSeg, LineBreakSeg)
let count = @text.count_segments(@text.GraphemeSeg::{ }, "cafe\u{0301}!"[:])
```
