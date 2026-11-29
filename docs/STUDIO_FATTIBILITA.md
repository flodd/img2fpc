# Studio di fattibilità — `img2fpc`: sostituto di grit_fpc in Free Pascal

*Data: 2026-11-29 · Sorgente analizzato: https://github.com/flodd/grit_fpc (commit 6a547b1, grit 0.9.2 + output Pascal `-fp`)*

## 1. Verdetto

**Fattibile, con rischio basso.** Un convertitore scritto interamente in Free Pascal, limitato a ciò che serve agli esempi di fpc4nds, richiede circa **2.000–2.500 righe** contro le ~15.900 di C++ di grit_fpc. Non ha dipendenze esterne (sparisce FreeImage) e si compila con `fpc` su Linux, Windows e macOS come un unico eseguibile statico.
Stima: **10–14 giorni-uomo** fino a un output byte-identico su tutti gli esempi, più 2–3 giorni per la modalità opzionale "solo Pascal".

## 2. Cosa fa grit_fpc oggi

Pipeline (in `libgrit/` + `cldib/`):

1. **Lettura immagine** con FreeImage (qualsiasi formato) oppure con i loader interni (BMP, PCX, TGA, PNG).
2. **Work-DIB**: ritaglio dell'area (`-al/-at/-ar/-ab`) e conversione a 8 bpp (quantizzazione **Wu** per le sorgenti true-color) oppure a 16 bpp BGR555 (+ bit alpha NDS) per le bitmap `-gB16`.
3. **Trasparenza**: `-gT` (colore) / `-pT` (indice), con scambio dell'indice 0.
4. **Tiling**: riorganizzazione in tile 8×8 (o `-tw/-th`), metatile (`-Mw/-Mh`), layout a screenblock o affine.
5. **Mappa**: riduzione dei tile (unici / ribaltati / per banco di palette), impacchettamento delle voci di mappa (formato GBA text o affine, oppure personalizzato con `-mB`).
6. **Bit-packing** a 1/2/4/8 bpp, offset dei pixel (`-ga/-gA`), formati texture A3I5/A5I3.
7. **Compressione** LZ77 (compatibile VRAM), Huffman, RLE.
8. **Export**: `.c`, `.s`, `.bin`, GBFS, GRF (RIFF), header `.h` oppure `.inc` Pascal (`-fp`), modalità append (`-fa`), dati condivisi tra più file (`-fx -gS -pS -O -S`).

## 3. Come lo usano davvero gli esempi di fpc4nds

Analisi di `/usr/share/fpcsrc/3.2.2/packages/libndsfpc/examples`:

- **78 Makefile.fpc** con un'**unica** invocazione, sempre la stessa:
  ```make
  $(GRIT_FPC) $(GFX)/$(@) -fp -fts -ff $(GFX)/$(basename $(@)).grit -o$(BUILD)/$(@)
  $(AS) -o $(BUILD)/$(basename $(@)).o $(BUILD)/$(basename $(@)).s
  $(MV) -f $(BUILD)/$(basename $(@)).inc $(INC)/$(basename $(@)).inc
  ```
  Il sorgente Pascal poi fa `{$L build/foo.o}` + `{$include inc/foo.inc}`.
- **Output usato**: soltanto `.s` (GNU as) + `.inc`. Mai C, bin, GBFS, GRF, append o dati condivisi.
- **Input**: 15 BMP (4, 8 e 16 bpp) e 12 PNG (indicizzati a 4 e 8 bit, RGB e RGBA a 8 bit per canale). Nessun PCX/TGA passa da grit (`Mud.pcx` va con `bin2s`).
- **27 file `.grit`**, con queste opzioni in tutto:

| Opzione | Uso |
|---|---|
| `-gb` / `-gt` | bitmap / tile |
| `-gB4`, `-gB8`, `-gB16` | profondità di colore |
| `-g`, `-p`, `-p!`, `-m`, `-m!` | includi/escludi gfx, palette, mappa |
| `-mR!`, `-mR8` | riduzione dei tile |
| `-mp 12` | forza il banco di palette nella mappa |
| `-Mw4 -Mh4` | metatile (sprite 32×32) |
| `-gT!` | bitmap 16 bpp con alpha sempre a 1 |
| `-gzl` | compressione LZ77 |
| `-W3` | livello di log (ininfluente sull'output) |
| `-pw16` | **non esiste**: grit lo ignora in silenzio (custom_font) |

Le immagini RGB/RGBA convertite a `-gB8` (drunkenlogo, devkitlogo, anya…) rendono **necessario il quantizzatore Wu**, perché l'output deve restare identico.

## 4. Cosa tenere e cosa togliere

| Funzione | Decisione | Motivo |
|---|---|---|
| Output `.s` + `.inc` Pascal | **Tenere** (unico formato) | È l'unico usato |
| Output C / `.h` / bin / GBFS / GRF-RIFF | Togliere | Mai usato in Pascal |
| Append `-fa`, regioni `{%REGION}` | Togliere (le regioni si possono tenere come commento) | Mai usato |
| Multi-file e dati condivisi `-fx -gS -pS -O -S` | Togliere | Mai usato; è la parte più contorta del codice ("thoroughly fucked up", dice l'autore stesso) |
| FreeImage, PCX, TGA | Togliere | Loader dedicati per BMP e PNG |
| Loader BMP (1/4/8/16/24/32 bpp, RLE4/8) | **Tenere** (riscritto) | 15 file |
| Loader PNG (tutti i color type, 1–16 bit; interlacciato opzionale) | **Tenere** (riscritto con `paszlib`) | 12 file |
| Quantizzatore Wu | **Tenere** (port fedele) | Serve per RGB → 8 bpp |
| Bitmap 16 bpp, `-gT`, `-gT!`, `-pT` | Tenere | Usati o banali |
| Tile, metatile, riduzione `t/f/p`, layout `-mL f/s/a` | Tenere | Il cuore di grit |
| `-mp`, `-ma`, area `-a*`, `-U`, `-Z`, `-gu/-mu/-pu`, `-ps/-pe/-pn` | Tenere | Pochi righe ciascuno |
| LZ77 VRAM-safe, RLE | Tenere | LZ77 è usato; RLE costa ~60 righe |
| Huffman | Togliere (errore esplicito) | Mai usato; l'autore lo dà come "might be buggy" |
| `-mB` (formato mappa personalizzato), `-tc` (column-major), `-ga/-gA`, `-MRp` | Fase 2, solo su richiesta | Mai usati negli esempi |
| Texture `-gx`, A3I5/A5I3 | Fase 2 | Utili per il 3D NDS, ma nessun esempio li usa |
| Log a livelli `-W` | Accettato, ridotto a `-q`/verbose | Non tocca l'output |

## 5. Architettura proposta

```
img2fpc.lpr        CLI, lettura del .grit, orchestrazione          ~250 righe
gp_types.pas       TImage8/TImage16, palette, record dei dati      ~100
gp_bmp.pas         decoder BMP                                     ~200
gp_png.pas         decoder PNG (inflate di paszlib, filtri, CRC)   ~350
gp_quant.pas       quantizzatore Wu (port 1:1 di cldib_wu.cpp)     ~350
gp_prep.pas        work image, trasparenze, tiling, metatile       ~300
gp_map.pas         riduzione dei tile con hash, packing mappa      ~300
gp_cprs.pas        LZ77 (VRAM-safe), RLE                           ~200
gp_export.pas      scrittura .s e .inc con buffer                  ~200
                                                         Totale ≈ 2.250
```

Tutto in unit della RTL/FCL standard (`classes`, `sysutils`, `paszlib`): nessuna DLL e nessun pacchetto di sistema.

**Perché non `fcl-image` per il PNG?** `TFPReaderPNG` decodifica in `TFPColor` (64 bit per pixel) e passa da un'astrazione lenta. Va anche verificato che conservi l'**ordine originale della palette** dei PNG indicizzati, da cui dipendono indici e palette esportati. Un decoder dedicato di ~350 righe dà controllo totale ed è più veloce. `fcl-image` resta un'alternativa per partire in fretta.

### Semantica CLI da replicare con precisione
Il parser di grit (`cli.cpp`) ha delle stranezze da cui dipendono i `.grit` esistenti:
- le chiavi si confrontano **per prefisso** e **vince la prima occorrenza** (`-p` corrisponde anche a `-pw16`; la riga di comando precede il `.grit`, quindi ha la precedenza);
- un valore può essere attaccato (`-mp12`) o nel token dopo (`-mp 12`), e i numeri si leggono con `strtoul(...,0)` (quindi accetta anche `0x`);
- `-m` attiva la mappa se è presente un'opzione qualsiasi che inizia con `-m`, a meno che non ci sia anche `-m!`;
- nel `.grit`: `#` apre un commento, i token sono separati da spazi/tab, e i token prima del primo `-` sono nomi di file (si possono ignorare).

## 6. Formato di output

**Modalità A — compatibile (default).** Stessi file e stessi simboli di oggi: `foo.s` (`.section .rodata`, `.align 2`, `.global`/`.hidden`) e `foo.inc`:
```pascal
{$IFNDEF GRIT_FOO_INC}{$DEFINE GRIT_FOO_INC}
const fooTilesLen = 2048;
      fooTilesMax = 512;
var fooTiles: array [0..511] of LongWord; cvar; external;
{$ENDIF GRIT_FOO_INC}
```
Sostituisce lo strumento attuale senza toccare le regole dei Makefile. Basta cambiare `grit_fpc` in `img2fpc` in `tools=`, oppure installare l'eseguibile con il nome `grit_fpc` e non cambiare niente.

**Modalità B — "solo Pascal" (`-fi`, opzionale).** Un unico `.inc` con i dati come costanti tipizzate:
```pascal
const fooTiles: array [0..511] of LongWord = ($00000000, $11111111, ...);
```
Spariscono il passo `$(AS)`, `{$L ...}` e `mv`, e il Makefile si semplifica. Da sapere prima di sceglierla:
- allineamento: si esportano sempre `LongWord`/`Word`, così il DMA trova dati allineati a 4 byte (vanno evitati i `Byte` sciolti);
- con `{$WRITEABLECONST OFF}` i dati vanno in `.rodata`;
- su array grandi (≥256 KB) la compilazione con FPC è più lenta di `as`. Va misurato.

## 7. Velocità

Nel C++ attuale ci sono due colli di bottiglia evidenti:
1. **Riduzione dei tile O(N·T)**: `dib_find` confronta ogni tile con tutti quelli già trovati e, per i ribaltamenti, **clona** il tile a ogni ricerca. In Pascal: un hash a 64 bit di ogni tile, con le tre varianti ribaltate calcolate una sola volta, in una tabella hash aperta. Si arriva a **O(N)**, con il confronto byte per byte solo sulle collisioni.
2. **Scrittura del testo** con una `fprintf` per ogni byte. In Pascal: buffer in memoria, tabella esadecimale precalcolata e un'unica scrittura su file.

Inoltre: nessuna copia intermedia del DIB (grit fa clone, copy, convert e redim in sequenza), nessun caricamento di FreeImage all'avvio, eseguibile piccolo con avvio quasi istantaneo. Su immagini tipiche (256×256) il tempo è dominato dall'avvio del processo. Il guadagno vero si vede su mappe grandi e sulle build di molti esempi di fila.

## 8. Rischi e mitigazioni

| Rischio | Impatto | Mitigazione |
|---|---|---|
| Wu non bit-identico (aritmetica float, ordine dei box) | Palette e indici diversi su RGB → 8 bpp | Port riga per riga, `Double` come in C, test di regressione sulle 6 immagini true-color |
| Stranezze di grit (soglia 576 per la ricerca del colore trasparente, regole su `palEnd`, padding ALIGN4, ordine dei metatile, tile vuoto in testa) | Output diverso | Golden test: diff byte per byte contro grit_fpc su tutti gli esempi |
| PNG esotici (16 bit, interlacciati, tRNS) | Errore di lettura | Supportare tutti i color type; tRNS → alpha; Adam7 in fase 2 con un errore chiaro nel frattempo |
| Opzioni rimosse usate da progetti esterni | Rottura | Opzione sconosciuta o rimossa → errore esplicito con il nome dell'opzione (tranne i casi ignorati da grit, come `-pw16`) |

## 9. Piano di lavoro

| Fase | Contenuto | Giorni |
|---|---|---|
| 0 | Compilare grit_fpc di riferimento (serve `libfreeimage-dev`); generare l'output "golden" per i 27 `.grit` più casi sintetici | 1 |
| 1 | CLI e parser `.grit`, decoder BMP e PNG, tipi | 2–3 |
| 2 | Work image, 16 bpp, trasparenze, bit-packing, palette | 2 |
| 3 | Tiling, metatile, riduzione con hash, layout `f/s/a`, `-mp/-ma` | 2–3 |
| 4 | Port di Wu | 1–2 |
| 5 | LZ77 e RLE (verificati con un decompressore incluso nei test) | 1 |
| 6 | Export `.s` e `.inc`, golden test, build degli esempi con ppcrossarm | 1–2 |
| 7 (opz.) | Modalità `-fi` solo Pascal, `-mB`, texture, `-tc` | 2–3 |

**Criterio di accettazione:** per tutti gli esempi di libndsfpc, `.s` e `.inc` identici (a parte la riga di commento con la versione) a quelli di grit_fpc, e `.nds` compilati identici.

## 10. Raccomandazione

Procedere con la **modalità A** come obiettivo primario: drop-in, verificabile per confronto diretto con lo strumento attuale. La modalità B va valutata dopo aver misurato i tempi di compilazione di FPC sui dati più grandi.
