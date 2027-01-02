# unicode

[English](README.md) | 简体中文

面向全目标平台（`native`、`wasm-gc`、`js`）的 Unicode 18.0.0 字符数据库、UTR #25 数学支持、UAX #31 标识符与文本算法库。核心包支持纯 MoonBit 直接使用，Graft 扩展位于 `unicode/text` 与 `unicode/plugin`。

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
| `graft-contrib/unicode` | 根包，重新导出 Unicode 18.0.0 主要入口 |
| `graft-contrib/unicode/ucd` | 核心字符属性、脚本、BiDi 分类、emoji、宽度表、UTR #25 `MathClass`、`DecompositionType`、`NumericType`、`UnicodeAge` 与 `Blocks` |
| `graft-contrib/unicode/math` | UTR #25 数学分类、数学字母数字符号样式映射（`U+1D400..=U+1D7FF` 及 Letterlike 空洞）、无点 `i`/`j`、重音与脚本变体选择器 |
| `graft-contrib/unicode/ident` | UAX #31 `ID`/`XID` 标识符校验、`Pattern_Syntax`/`Pattern_White_Space` 与运行时 UTS #39 Trojan Source 安全审计 |
| `graft-contrib/unicode/script` | UAX #24 脚本分段解析（含成对括号处理） |
| `graft-contrib/unicode/width` | UAX #11 与终端 grapheme cluster 显示宽度计算 |
| `graft-contrib/unicode/norm` | UAX #15 NFC/NFD/NFKC/NFKD 规范化、quick-check、单步分解/组合与 Stream-Safe |
| `graft-contrib/unicode/segment` | UAX #29 grapheme、词与句子边界切分 |
| `graft-contrib/unicode/linebreak` | UAX #14 断行算法（含 Unicode 18.0.0 连字符规则） |
| `graft-contrib/unicode/bidi` | UAX #9 双向文本算法（含 isolate 与成对括号） |
| `graft-contrib/unicode/case` | 完整/简单 Unicode case folding 与区域感知大小写映射 |
| `graft-contrib/unicode/dict` | 面向泰语、老挝语、高棉语与缅甸语的词典分词与断行 |
| `graft-contrib/unicode/text` | Graft 强类型 `NormStr[F]`、环境排版上下文、`Segmenter` 与 `profile_text` |
| `graft-contrib/unicode/plugin` | 编译期规范化字面量（`ascii`/`nfc`/`nfd`/`nfkc`/`nfkd`）、BiDi 安全校验、字符类（含 `XID_*` 与 `Math_*`）及宽度折叠 macro |

## Usage

### Macros

导入 `graft-contrib/unicode` 会通过 `export_macros = "./plugin"` 自动导出 `unicode/plugin` 宏（或在 `graft.pkg` 中显式注册 `uses { "graft-contrib/unicode/plugin" @unicode, }`），即可在编译期校验并折叠 Unicode 字面量：

```gmbt
// 编译期校验的规范化与 BiDi 安全字面量
let ascii : @text.NormStr[@text.Ascii] = @unicode.ascii$|hello_ascii
let nfc : @text.NormStr[@text.Nfc] = @unicode.nfc$"cafe\u{0301}" // "café"
let nfd : @text.NormStr[@text.Nfd] = @unicode.nfd$|café          // "cafe\u{0301}"
let nfkc : @text.NormStr[@text.Nfkc] = @unicode.nfkc$|ﬁ²Ａ        // "fi2A"
let nfkd : @text.NormStr[@text.Nfkd] = @unicode.nfkd$|ﬁ²é        // "fi2e\u{0301}"
let safe : String = @unicode.safe_str$|Hello 世界 שלום

// 编译期生成字符类谓词（ASCII 位掩码 + @ucd 查表）
let is_ident = @unicode.char_class!("XID_Start | '_'")
let is_math_delim = @unicode.char_class!("Math_Opening | Math_Closing | Math_Fence")
let non_ascii_letter = @unicode.char_class!("L & !Ascii")

// 编译期折叠终端显示宽度
let w1 : Int32 = @unicode.width_const!("你好A")                    // 5
let w2 : Int32 = @unicode.width_const!("±", ambiguous="wide")      // 2
```

### Typed Normalization

`unicode/text` 用 `NormStr[F]` 在类型级跟踪规范化形式，支持零开销 upcast（`Ascii -> Nfc`、`Nfkc -> Nfc`），并在拼接边界处保持规范化不变量：

```gmbt
let left : @text.NormStr[@text.Nfc] = @text.normalize("cafe"[:])
let right : @text.NormStr[@text.Nfc] = @text.normalize("\u{0301}"[:])
let joined = @text.concat_norm(left, right) // "café"（保持 NFC）

// Ascii 到 Nfc 的零开销类型级 upcast
guard @text.NormStr::from_ascii("hello") is Some(a) else { panic() }
let as_nfc : @text.NormStr[@text.Nfc] = @text.norm_as(a)
```

### Typography & Profiling

通过 `using`/`given` 隐式传递区域设置、模糊字符宽度、断行选项与基准方向，或用 `profile_text` 执行编译期裁剪的单趟多指标分析：

```gmbt
given locale : @case.CaseLocale = Turkish
given ambiguous : @width.AmbiguousWidth = Narrow
given lb : @linebreak.LineBreakOptions = @linebreak.LineBreakOptions::default()

let upper = @text.uppercase("istanbul"[:])                     // "İSTANBUL"
let root_upper = @text.uppercase("istanbul"[:], using locale = Root) // "ISTANBUL"

// 不拆断 grapheme cluster 的终端截断与换行
let short = @text.truncate_display_width("你好世界"[:], 5, ellipsis="…"[:]) // "你好…"
let lines = @text.wrap_display_lines("hello world\n你好世界"[:], 6)

// 仅将启用的指标编译进单趟扫描
let p = @text.profile_text[
  #(width : true, graphemes : true, is_nfc : true, has_math : true, is_trojan_safe : true),
]("∑ x_i = 1"[:])
let #(width~, graphemes~, is_nfc~, has_math~, is_trojan_safe~) = p
```

## Pure MoonBit

根包 `graft-contrib/unicode` 与所有算法子包均启用了 `mbt_compat = "strict"`，可直接在标准 `.mbt` 中使用，零 Graft 依赖：

```mbt
// 规范化（UAX #15）
let composed = @unicode.nfc("e\u{0301}") // "é"
let ok = @unicode.is_nfc(composed)       // true

// UTR #25 数学分类与数学字母数字符号样式
let cls = @unicode.math_class('∑')                          // Some(Large)
let bb_r = @unicode.to_math_styled('R', DoubleStruck)       // Some('ℝ')
let accent = @unicode.decompose_accented('î', dotless=true) // Some(('ı', ['\u{0302}']))

// UAX #31 标识符与 UTS #39 Trojan Source 安全检查
let valid_id = @unicode.is_valid_xid("α_1")                 // true
let safe_src = @unicode.is_trojan_source_safe("x + y = z")  // true

// Grapheme 切分（UAX #29）
let clusters = @unicode.graphemes("e\u{0301}x") // ["e\u{0301}", "x"]
let spans = @unicode.GraphemeIter::new("a\u{0301}b").iter().to_array() // [(0, 2), (2, 3)]

// 显示宽度（UAX #11）与区域感知大小写
let w = @unicode.str_width("A中")                   // 3
let wide = @unicode.str_width("±", ambiguous=Wide) // 2
let tr = @unicode.to_uppercase("i", locale=Turkish) // "İ"

// BiDi 解析（UAX #9）与断行（UAX #14）
let bidi = @unicode.resolve_paragraph("hello שלום") // base_level=0, is_pure_ltr=false
let breaks = @unicode.line_breaks("hello world")
```
