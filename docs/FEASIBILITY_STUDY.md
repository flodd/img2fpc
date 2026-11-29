# Feasibility study — `img2fpc`: a Free Pascal replacement for grit_fpc

*Date: 2026-11-29 · Source analysed: https://github.com/flodd/grit_fpc (commit 6a547b1, grit 0.9.2 + Pascal output `-fp`)*

## 1. Verdict

**Feasible, low risk.** A converter written entirely in Free Pascal, limited to what the fpc4nds examples need, takes about **2,000–2,500 lines** versus the ~15,900 lines of C++ in grit_fpc. It has no external dependencies (FreeImage goes away) and builds with `fpc` on Linux, Windows and macOS as a single static executable.
Estimate: **10–14 person-days** to byte-identical output on all examples, plus 2–3 days for the optional "Pascal only" mode.

## 2. What grit_fpc does today

Pipeline (in `libgrit/` + `cldib/`):

1. **Image loading** with FreeImage (any format) or the internal loaders (BMP, PCX, TGA, PNG).
2. **Work DIB**: area crop (`-al/-at/-ar/-ab`) and conversion to 8 bpp (**Wu** quantization for true-color sources) or to 16 bpp BGR555 (+ NDS alpha bit) for `-gB16` bitmaps.
3. **Transparency**: `-gT` (color) / `-pT` (index), swapping with index 0.
4. **Tiling**: rearrangement into 8×8 tiles (or `-tw/-th`), metatiles (`-Mw/-Mh`), screenblock or affine layout.
5. **Map**: tile reduction (unique / flipped / per palette bank), packing of map entries (GBA text or affine format, or custom with `-mB`).
6. **Bit-packing** to 1/2/4/8 bpp, pixel offset (`-ga/-gA`), A3I5/A5I3 texture formats.
7. **Compression**: LZ77 (VRAM-safe), Huffman, RLE.
8. **Export**: `.c`, `.s`, `.bin`, GBFS, GRF (RIFF), `.h` header or Pascal `.inc` (`-fp`), append mode (`-fa`), data shared between files (`-fx -gS -pS -O -S`).

## 3. How the fpc4nds examples actually use it

Analysis of `/usr/share/fpcsrc/3.2.2/packages/libndsfpc/examples`:

- **78 Makefile.fpc** files with a **single** invocation, always the same:
  ```make
  $(GRIT_FPC) $(GFX)/$(@) -fp -fts -ff $(GFX)/$(basename $(@)).grit -o$(BUILD)/$(@)
  $(AS) -o $(BUILD)/$(basename $(@)).o $(BUILD)/$(basename $(@)).s
  $(MV) -f $(BUILD)/$(basename $(@)).inc $(INC)/$(basename $(@)).inc
  ```
  The Pascal source then does `{$L build/foo.o}` + `{$include inc/foo.inc}`.
- **Output used**: only `.s` (GNU as) + `.inc`. Never C, bin, GBFS, GRF, append or shared data.
- **Input**: 15 BMP (4, 8 and 16 bpp) and 12 PNG (4- and 8-bit indexed, RGB and RGBA at 8 bits per channel). No PCX/TGA goes through grit (`Mud.pcx` uses `bin2s`).
- **27 `.grit` files**, with these options overall:

| Option | Use |
|---|---|
| `-gb` / `-gt` | bitmap / tiles |
| `-gB4`, `-gB8`, `-gB16` | color depth |
| `-g`, `-p`, `-p!`, `-m`, `-m!` | include/exclude gfx, palette, map |
| `-mR!`, `-mR8` | tile reduction |
| `-mp 12` | force palette bank in the map |
| `-Mw4 -Mh4` | metatiles (32×32 sprites) |
| `-gT!` | 16 bpp bitmap with alpha always set |
| `-gzl` | LZ77 compression |
| `-W3` | log level (no effect on output) |
| `-pw16` | **does not exist**: grit silently ignores it (custom_font) |

The RGB/RGBA images converted with `-gB8` (drunkenlogo, devkitlogo, anya…) make the **Wu quantizer necessary**, because the output must stay identical.

## 4. What to keep and what to drop

| Feature | Decision | Reason |
|---|---|---|
| `.s` + Pascal `.inc` output | **Keep** (only format) | The only one used |
| C / `.h` / bin / GBFS / GRF-RIFF output | Drop | Never used in Pascal |
| Append `-fa`, `{%REGION}` regions | Drop (regions can stay as comments) | Never used |
| Multi-file and shared data `-fx -gS -pS -O -S` | Drop | Never used; the most convoluted part of the code ("thoroughly fucked up", says the author himself) |
| FreeImage, PCX, TGA | Drop | Dedicated BMP and PNG loaders |
| BMP loader (1/4/8/16/24/32 bpp, RLE4/8) | **Keep** (rewritten) | 15 files |
| PNG loader (all color types, 1–16 bits; interlace optional) | **Keep** (rewritten with `paszlib`) | 12 files |
| Wu quantizer | **Keep** (faithful port) | Needed for RGB → 8 bpp |
| 16 bpp bitmaps, `-gT`, `-gT!`, `-pT` | Keep | Used or trivial |
| Tiles, metatiles, `t/f/p` reduction, `-mL f/s/a` layouts | Keep | The core of grit |
| `-mp`, `-ma`, area `-a*`, `-U`, `-Z`, `-gu/-mu/-pu`, `-ps/-pe/-pn` | Keep | A few lines each |
| VRAM-safe LZ77, RLE | Keep | LZ77 is used; RLE costs ~60 lines |
| Huffman | Drop (explicit error) | Never used; the author calls it "might be buggy" |
| `-mB` (custom map format), `-tc` (column-major), `-ga/-gA`, `-MRp` | Phase 2, on request only | Never used in the examples |
| Textures `-gx`, A3I5/A5I3 | Phase 2 | Useful for NDS 3D, but no example uses them |
| Leveled logging `-W` | Accepted, reduced to `-q`/verbose | Does not affect output |

## 5. Proposed architecture

```
img2fpc.lpr        CLI, .grit reading, orchestration               ~250 lines
gp_types.pas       TImage8/TImage16, palette, data records         ~100
gp_bmp.pas         BMP decoder                                     ~200
gp_png.pas         PNG decoder (paszlib inflate, filters, CRC)     ~350
gp_quant.pas       Wu quantizer (1:1 port of cldib_wu.cpp)         ~350
gp_prep.pas        work image, transparency, tiling, metatiles     ~300
gp_map.pas         hash-based tile reduction, map packing          ~300
gp_cprs.pas        LZ77 (VRAM-safe), RLE                           ~200
gp_export.pas      buffered .s and .inc writing                    ~200
                                                         Total ≈ 2,250
```

All in standard RTL/FCL units (`classes`, `sysutils`, `paszlib`): no DLLs and no system packages.

**Why not `fcl-image` for PNG?** `TFPReaderPNG` decodes into `TFPColor` (64 bits per pixel) through a slow abstraction. It would also need checking that it preserves the **original palette order** of indexed PNGs, on which the exported indices and palette depend. A dedicated ~350-line decoder gives full control and is faster. `fcl-image` remains an option for a quick start.

### CLI semantics to replicate precisely
grit's parser (`cli.cpp`) has quirks that existing `.grit` files depend on:
- keys are matched **by prefix** and **the first occurrence wins** (`-p` also matches `-pw16`; the command line comes before the `.grit`, so it takes precedence);
- a value can be attached (`-mp12`) or in the next token (`-mp 12`), and numbers are read with `strtoul(...,0)` (so `0x` is accepted too);
- `-m` enables the map if any option starting with `-m` is present, unless `-m!` is also there;
- in the `.grit`: `#` starts a comment, tokens are separated by spaces/tabs, and tokens before the first `-` are file names (can be ignored).

## 6. Output format

**Mode A — compatible (default).** Same files and symbols as today: `foo.s` (`.section .rodata`, `.align 2`, `.global`/`.hidden`) and `foo.inc`:
```pascal
{$IFNDEF GRIT_FOO_INC}{$DEFINE GRIT_FOO_INC}
const fooTilesLen = 2048;
      fooTilesMax = 512;
var fooTiles: array [0..511] of LongWord; cvar; external;
{$ENDIF GRIT_FOO_INC}
```
It replaces the current tool without touching the Makefile rules. Just change `grit_fpc` to `img2fpc` in `tools=`, or install the executable under the name `grit_fpc` and change nothing.

**Mode B — "Pascal only" (`-fi`, optional).** A single `.inc` with the data as typed constants:
```pascal
const fooTiles: array [0..511] of LongWord = ($00000000, $11111111, ...);
```
The `$(AS)` step, `{$L ...}` and `mv` go away, and the Makefile gets simpler. Things to know before choosing it:
- alignment: always export `LongWord`/`Word`, so DMA finds 4-byte aligned data (avoid loose `Byte`s);
- with `{$WRITEABLECONST OFF}` the data goes into `.rodata`;
- on large arrays (≥256 KB) FPC compiles slower than `as`. Needs measuring.

## 7. Speed

The current C++ has two obvious bottlenecks:
1. **O(N·T) tile reduction**: `dib_find` compares each tile with all those already found and, for flips, **clones** the tile on every search. In Pascal: a 64-bit hash of each tile, with the three flipped variants computed once, in an open hash table. That gives **O(N)**, with byte-by-byte comparison only on collisions.
2. **Text output** with one `fprintf` per byte. In Pascal: an in-memory buffer, a precomputed hex table and a single file write.

Also: no intermediate DIB copies (grit does clone, copy, convert and redim in sequence), no FreeImage loading at startup, a small executable with near-instant startup. On typical images (256×256) the time is dominated by process startup. The real gain shows on large maps and when building many examples in a row.

## 8. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Wu not bit-identical (float arithmetic, box order) | Different palette and indices on RGB → 8 bpp | Line-by-line port, `Double` as in C, regression tests on the 6 true-color images |
| grit quirks (576 threshold for the transparent color search, `palEnd` rules, ALIGN4 padding, metatile order, leading empty tile) | Different output | Golden tests: byte-by-byte diff against grit_fpc on all examples |
| Exotic PNGs (16-bit, interlaced, tRNS) | Load error | Support all color types; tRNS → alpha; Adam7 in phase 2 with a clear error meanwhile |
| Removed options used by external projects | Breakage | Unknown or removed option → explicit error naming the option (except cases grit ignores, like `-pw16`) |

## 9. Work plan

| Phase | Content | Days |
|---|---|---|
| 0 | Build reference grit_fpc (needs `libfreeimage-dev`); generate "golden" output for the 27 `.grit` files plus synthetic cases | 1 |
| 1 | CLI and `.grit` parser, BMP and PNG decoders, types | 2–3 |
| 2 | Work image, 16 bpp, transparency, bit-packing, palette | 2 |
| 3 | Tiling, metatiles, hash-based reduction, `f/s/a` layouts, `-mp/-ma` | 2–3 |
| 4 | Wu port | 1–2 |
| 5 | LZ77 and RLE (checked with a decompressor included in the tests) | 1 |
| 6 | `.s` and `.inc` export, golden tests, building the examples with ppcrossarm | 1–2 |
| 7 (opt.) | Pascal-only `-fi` mode, `-mB`, textures, `-tc` | 2–3 |

**Acceptance criterion:** for all libndsfpc examples, `.s` and `.inc` identical to grit_fpc's (except for the version comment line), and identical compiled `.nds` files.

## 10. Recommendation

Go with **mode A** as the primary goal: drop-in, verifiable by direct comparison with the current tool. Mode B should be evaluated after measuring FPC compile times on the largest data.
