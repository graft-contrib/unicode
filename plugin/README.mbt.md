# unicode/plugin

Compile-time `graft/vm` macros and `#graft.ide_elab` LSP handlers for validated Unicode literals (`ascii`, `nfc`, `nfd`, `nfkc`, `nfkd`), BiDi safety checks, compiled character classes (including UAX #31 `XID_*` and UTR #25 `Math_*`), and constant display widths.

## Setup

Importing `graft-contrib/unicode` automatically activates `unicode/plugin` via `export_macros = "./plugin"`. To bind a custom alias in `graft.pkg`:

```
uses {
  "graft-contrib/unicode/plugin" @unicode,
}
```

## Usage

```gmbt
// Normalized and BiDi-safe literals validated at compile time
let a : @text.NormStr[@text.Ascii] = @unicode.ascii$|hello_ascii
let c : @text.NormStr[@text.Nfc] = @unicode.nfc$"cafe\u{0301}" // "café"
let d : @text.NormStr[@text.Nfd] = @unicode.nfd$|café          // "cafe\u{0301}"
let k : @text.NormStr[@text.Nfkc] = @unicode.nfkc$|ﬁ²Ａ        // "fi2A"
let kd : @text.NormStr[@text.Nfkd] = @unicode.nfkd$|ﬁ²é        // "fi2e\u{0301}"
let s : String = @unicode.safe_str$|Hello 世界 שלום

// Compile character class expressions into ASCII bitmasks + @ucd checks
let is_hex = @unicode.char_class!("ASCII_Hex_Digit")
let is_ident = @unicode.char_class!("XID_Start | '_'")
let is_math_delim = @unicode.char_class!("Math_Opening | Math_Closing | Math_Fence")
let non_ascii_letter = @unicode.char_class!("L & !Ascii")

// Fold grapheme-aware display width to an Int32 constant
let w1 : Int32 = @unicode.width_const!("你好A")               // 5
let w2 : Int32 = @unicode.width_const!("±", ambiguous="wide") // 2
```
