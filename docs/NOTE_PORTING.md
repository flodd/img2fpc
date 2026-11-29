# Note di porting

img2fpc è un porting in Free Pascal della parte di grit (grit_fpc) usata dagli esempi di fpc4nds.
L'obiettivo è un output `.s`/`.inc` byte-identico a quello di grit_fpc (riga `Time-stamp` esclusa).

## Verifica
- `tests/cases/<id>/golden/`: output di grit_fpc per le 28 immagini degli esempi fpc4nds; `make test` li confronta.
- Test differenziale contro grit_fpc (fatto durante lo sviluppo): 228 combinazioni opzioni/immagini sintetiche,
  68 PNG interlacciati, 30 formati `-mB`. Tutto identico, tranne il riempimento finale dei dati LZ77/RLE:
  in grit sono byte di `malloc` non inizializzati, img2fpc scrive zeri (il decompressore li ignora).

## Dettagli riprodotti fedelmente
- **CLI**: match per prefisso sul primo argomento che inizia con la chiave; valori numerici con semantica `strtoul(...,0)`.
- **File .grit**: `#` commenti, token prima del primo `-` = file aggiuntivi, gli altri accodati agli argomenti.
- **Wu quantizer** (cldib_wu.cpp, da FreeImage): istogramma 33³, aritmetica float a precisione singola
  passo per passo, palette = media dei box, voci non usate a 0.
- **Riduzione tile** (cldib_tmap.cpp): tile 0 vuoto, scansione row-major, ricerca diretta → H → HV → V;
  pbank a 8 bpp con maschera 0x0F. img2fpc usa una hash table (i tile nel set sono unici, quindi il risultato
  coincide con la ricerca lineare di grit).
- **LZ77**: LZSS di Okumura (ring 4096, frame 18), VRAM-safe (escluso il match a distanza 1).
- **RLE**: formato BIOS 0x30.
- **Loader (comportamento FreeImage)**:
  - voci di palette oltre PLTE/clrUsed = rampa di grigi `i*255/(2^bpp-1)`;
  - PNG a 2 bit → 8 bpp (grigio: valori ×85);
  - PNG palettizzato con tRNS sotto 8 bit → 8 bpp;
  - BMP 16 bpp mantenuto grezzo.

## Differenze volute
- PNG a 16 bit per canale: grit non li legge, img2fpc tiene il byte alto.
- `-mB` con voci a 24/32 bit: rifiutato (grit produce dati in parte non inizializzati).

## Non supportato
Huffman, texture NDS a3i5/a5i3/4x4, GRF/RIFF (`-fr`, `-ftr`), file C/bin/gbfs (`-ftc`, ...),
modalità condivise/multi-file (`-fx`, `-gS`, `-pS`, `-O`, `-S`), formati immagine diversi da BMP/PNG.
