# img2fpc

Convertitore di immagini per **Nintendo DS / GBA** pensato per **Free Pascal** (fpc4nds).
Legge BMP e PNG e produce i dati grafici (tile, mappe, bitmap, palette) come sorgente assembler GNU (`.s`)
più un include Pascal (`.inc`) con le dichiarazioni `cvar; external;`.

È un sostituto di [grit_fpc](https://github.com/flodd/grit_fpc) ridotto all'essenziale per Pascal:
stesse opzioni, stessi file `.grit`, **stesso output byte per byte**, ma senza dipendenze
(niente FreeImage, niente C++): un solo eseguibile statico di circa 300 KB, scritto in Free Pascal.

## Compilazione

Serve Free Pascal 3.2 o successivo.

```sh
make            # crea bin/img2fpc
make test       # confronta l'output con quello di grit_fpc sulle immagini degli esempi fpc4nds
make install    # installa in /usr/local/bin (PREFIX=... per cambiare)
```

Senza make: `fpc -O2 -FUbuild -obin/img2fpc src/img2fpc.lpr`.

## Uso

```sh
img2fpc <immagine.png|bmp> [opzioni] [-ff<file.grit>]
```

Le opzioni sono quelle di grit. Se esiste `<immagine>.grit` (o il file indicato con `-ff`) le opzioni
vengono lette anche da lì. Esempio tipico negli esempi fpc4nds:

```sh
img2fpc drunkenlogo.png -fp -fts -ff drunkenlogo.grit -obuild/drunkenlogo
# -> build/drunkenlogo.s  e  build/drunkenlogo.inc  (la directory build deve esistere)
```

```pascal
{$include drunkenlogo.inc}
...
// bitmap 16 bpp compresso LZ77 (-gB16 -gzl nel .grit)
decompress(@drunkenlogoBitmap, bgGetGfxPtr(bg), LZ77Vram);
```

Per passare da grit_fpc a img2fpc basta sostituire il nome dell'eseguibile nei Makefile/script di build.

### Opzioni supportate

| Gruppo | Opzioni |
|---|---|
| Grafica | `-g` `-g!` `-gt` `-gb` `-gB{1,2,4,8,16}` `-gT{colore\|!}` `-ga{n}` `-gA{n}` `-gu{8,16,32}` `-gz{!,l,r,0}` |
| Palette | `-p` `-p!` `-ps{n}` `-pe{n}` `-pn{n}` `-pT{n}` `-pu{8,16,32}` `-pz{!,l,r,0}` |
| Mappa | `-m` `-m!` `-mR{!,4,8,a,t,f,p}` `-mL{f,s,a}` `-mB{formato}` `-ma{n}` `-mp{n}` `-mu{8,16,32}` `-mz{!,l,r,0}` |
| Meta-tile | `-Mw{n}` `-Mh{n}` `-MRp` |
| Area | `-al` `-ar` `-aw` `-at` `-ab` `-ah` |
| Tile | `-tw{n}` `-th{n}` `-tc` |
| Globali | `-U{8,16,32}` `-Z{!,l,r,0}` |
| File | `-fts` `-ft!` `-fh!` `-fp` `-o{nome}` `-s{simbolo}` `-ff{file}` |

Compressione: `l` = LZ77 (compatibile BIOS, VRAM-safe), `r` = RLE, `0` = solo header, `!` = nessuna.

L'header Pascal viene sempre generato (salvo `-fh!`); `-fp` è accettato per compatibilità.

### Non supportato

Compressione Huffman, texture NDS `a3i5`/`a5i3`/`4x4`, formato GRF/RIFF, output C/binario/GBFS,
modalità multi-file/condivise (`-fx`, `-gS`, `-pS`, `-O`, `-S`), formati immagine diversi da BMP e PNG.
Nessuna di queste funzioni è usata dagli esempi di fpc4nds; img2fpc le ignora o le rifiuta.

## Compatibilità con grit_fpc

- Le 28 immagini degli esempi fpc4nds (`tests/cases`) producono output identico a grit_fpc
  (esclusa la riga `Time-stamp` nel commento d'intestazione).
- Durante lo sviluppo img2fpc è stato confrontato con grit_fpc su oltre 300 combinazioni di opzioni e
  immagini (palette a 1/2/4/8 bit, truecolor, alfa, PNG interlacciati, mappe ridotte, meta-tile, compressione…).
  L'unica differenza è il riempimento finale dei dati compressi LZ77/RLE: grit vi lascia byte di memoria
  non inizializzata, img2fpc scrive zeri (il decompressore li ignora).
- Il comportamento del loader di FreeImage è riprodotto dove influisce sull'output (rampa di grigi
  nelle voci di palette non definite, PNG a 2 bit portati a 8 bpp, ecc.).

Dettagli in [docs/NOTE_PORTING.md](docs/NOTE_PORTING.md); studio di fattibilità iniziale in
[docs/STUDIO_FATTIBILITA.md](docs/STUDIO_FATTIBILITA.md).

## Struttura

```
src/img2fpc.lpr   programma principale, lettura argomenti e file .grit
src/gp_grit.pas   opzioni, validazione, preparazione dati (tile, mappe, palette), export .s/.inc
src/gp_dib.pas    immagine in memoria, conversioni di formato, quantizzatore di Wu
src/gp_load.pas   loader BMP e PNG
src/gp_cprs.pas   compressione LZ77 e RLE
tests/            immagini degli esempi fpc4nds con l'output di riferimento di grit_fpc
```

## Licenza

MIT, come grit. Vedi [LICENSE](LICENSE).
Basato su grit di Jasper Vijn (Cearn) e sulla variante grit_fpc.
