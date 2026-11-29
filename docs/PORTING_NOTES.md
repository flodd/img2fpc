# Porting notes

img2fpc is a Free Pascal port of the part of grit (grit_fpc) used by the fpc4nds examples.
The goal is `.s`/`.inc` output byte-identical to grit_fpc's (`Time-stamp` line excluded).

## Verification
- `tests/cases/<id>/golden/`: grit_fpc output for the 28 images of the fpc4nds examples; `make test` compares against them.
- Differential testing against grit_fpc (done during development): 228 option/synthetic image combinations,
  68 interlaced PNGs, 30 `-mB` formats. All identical, except the trailing padding of LZ77/RLE data:
  in grit those are uninitialized `malloc` bytes, img2fpc writes zeros (the decompressor ignores them).

## Details reproduced faithfully
- **CLI**: prefix match on the first argument starting with the key; numeric values with `strtoul(...,0)` semantics.
- **.grit file**: `#` comments, tokens before the first `-` = extra files, the rest appended to the arguments.
- **Wu quantizer** (cldib_wu.cpp, from FreeImage): 33³ histogram, single-precision float arithmetic
  step by step, palette = box averages, unused entries set to 0.
- **Tile reduction** (cldib_tmap.cpp): empty tile 0, row-major scan, search order direct → H → HV → V;
  pbank at 8 bpp with mask 0x0F. img2fpc uses a hash table (tiles in the set are unique, so the result
  matches grit's linear search).
- **LZ77**: Okumura's LZSS (4096 ring, 18 frame), VRAM-safe (distance-1 match excluded).
- **RLE**: BIOS format 0x30.
- **Loader (FreeImage behaviour)**:
  - palette entries beyond PLTE/clrUsed = grey ramp `i*255/(2^bpp-1)`;
  - 2-bit PNG → 8 bpp (grey: values ×85);
  - paletted PNG with tRNS below 8 bits → 8 bpp;
  - 16 bpp BMP kept raw.

## Intentional differences
- 16-bit-per-channel PNG: grit cannot read them, img2fpc keeps the high byte.
- `-mB` with 24/32-bit entries: rejected (grit produces partly uninitialized data).

## Not supported
Huffman, NDS a3i5/a5i3/4x4 textures, GRF/RIFF (`-fr`, `-ftr`), C/bin/gbfs files (`-ftc`, ...),
shared/multi-file modes (`-fx`, `-gS`, `-pS`, `-O`, `-S`), image formats other than BMP/PNG.
