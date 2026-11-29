# img2fpc

Image converter for **Nintendo DS / GBA** designed for **Free Pascal** (fpc4nds).
It reads BMP and PNG files and produces the graphics data (tiles, maps, bitmaps, palettes) as GNU assembler
source (`.s`) plus a Pascal include (`.inc`) with the `cvar; external;` declarations.

It is a replacement for [grit_fpc](https://github.com/flodd/grit_fpc) trimmed down to what Pascal needs:
same options, same `.grit` files, **same output byte for byte**, but with no dependencies
(no FreeImage, no C++): a single static executable of about 300 KB, written in Free Pascal.

## Building

Requires Free Pascal 3.2 or later.

```sh
make            # builds bin/img2fpc
make test       # compares the output with grit_fpc's on the images of the fpc4nds examples
make install    # installs to /usr/local/bin (set PREFIX=... to change)
```

Without make: `fpc -O2 -FUbuild -obin/img2fpc src/img2fpc.lpr`.

## Usage

```sh
img2fpc <image.png|bmp> [options] [-ff<file.grit>]
```

The options are grit's. If `<image>.grit` exists (or the file given with `-ff`), options are
also read from it. Typical use in the fpc4nds examples:

```sh
img2fpc drunkenlogo.png -fp -fts -ff drunkenlogo.grit -obuild/drunkenlogo
# -> build/drunkenlogo.s  and  build/drunkenlogo.inc  (the build directory must exist)
```

```pascal
{$include drunkenlogo.inc}
...
// 16 bpp bitmap, LZ77 compressed (-gB16 -gzl in the .grit)
decompress(@drunkenlogoBitmap, bgGetGfxPtr(bg), LZ77Vram);
```

To switch from grit_fpc to img2fpc, just replace the executable name in your Makefiles/build scripts.

### Supported options

| Group | Options |
|---|---|
| Graphics | `-g` `-g!` `-gt` `-gb` `-gB{1,2,4,8,16}` `-gT{color\|!}` `-ga{n}` `-gA{n}` `-gu{8,16,32}` `-gz{!,l,r,0}` |
| Palette | `-p` `-p!` `-ps{n}` `-pe{n}` `-pn{n}` `-pT{n}` `-pu{8,16,32}` `-pz{!,l,r,0}` |
| Map | `-m` `-m!` `-mR{!,4,8,a,t,f,p}` `-mL{f,s,a}` `-mB{format}` `-ma{n}` `-mp{n}` `-mu{8,16,32}` `-mz{!,l,r,0}` |
| Metatiles | `-Mw{n}` `-Mh{n}` `-MRp` |
| Area | `-al` `-ar` `-aw` `-at` `-ab` `-ah` |
| Tiles | `-tw{n}` `-th{n}` `-tc` |
| Global | `-U{8,16,32}` `-Z{!,l,r,0}` |
| Files | `-fts` `-ft!` `-fh!` `-fp` `-o{name}` `-s{symbol}` `-ff{file}` |

Compression: `l` = LZ77 (BIOS compatible, VRAM-safe), `r` = RLE, `0` = header only, `!` = none.

The Pascal header is always generated (unless `-fh!`); `-fp` is accepted for compatibility.

### Not supported

Huffman compression, NDS `a3i5`/`a5i3`/`4x4` textures, GRF/RIFF format, C/binary/GBFS output,
multi-file/shared modes (`-fx`, `-gS`, `-pS`, `-O`, `-S`), image formats other than BMP and PNG.
None of these is used by the fpc4nds examples; img2fpc ignores or rejects them.

## Compatibility with grit_fpc

- The 28 images of the fpc4nds examples (`tests/cases`) produce output identical to grit_fpc
  (except the `Time-stamp` line in the header comment).
- During development img2fpc was compared with grit_fpc on more than 300 combinations of options and
  images (1/2/4/8-bit palettes, truecolor, alpha, interlaced PNGs, reduced maps, metatiles, compression…).
  The only difference is the trailing padding of LZ77/RLE compressed data: grit leaves uninitialized
  memory there, img2fpc writes zeros (the decompressor ignores them).
- FreeImage loader behaviour is reproduced where it affects the output (grey ramp in undefined
  palette entries, 2-bit PNGs promoted to 8 bpp, etc.).

Details in [docs/PORTING_NOTES.md](docs/PORTING_NOTES.md); initial feasibility study in
[docs/FEASIBILITY_STUDY.md](docs/FEASIBILITY_STUDY.md).

## Layout

```
src/img2fpc.lpr   main program, argument and .grit file parsing
src/gp_grit.pas   options, validation, data preparation (tiles, maps, palettes), .s/.inc export
src/gp_dib.pas    in-memory image, format conversions, Wu quantizer
src/gp_load.pas   BMP and PNG loaders
src/gp_cprs.pas   LZ77 and RLE compression
tests/            images from the fpc4nds examples with grit_fpc reference output
```

## License

MIT, like grit. See [LICENSE](LICENSE).
Based on grit by Jasper Vijn (Cearn) and its grit_fpc variant.
