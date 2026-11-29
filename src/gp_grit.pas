{ img2fpc - opzioni, validazione, preparazione dati ed export .s/.inc.
  Porting fedele della parte di grit usata dagli esempi Pascal (fpc4nds). }
unit gp_grit;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses
  SysUtils, gp_dib, gp_cprs;

const
  EXCLUDE = 0; EXPORT_ = 2;
  GFX_TILE = 0; GFX_BMP = 1; GFX_BMP_A = 2;
  CPRS_OFF = 0; CPRS_LZ77 = 1; CPRS_HUFF = 2; CPRS_RLE = 3; CPRS_HEADER = 4;
  RDX_OFF = 0; RDX_TILE = 1; RDX_FLIP = 4; RDX_PBANK = 8; META_PAL = $10;
  MAP_FLAT = 0; MAP_REG = 1; MAP_AFFINE = 2;

type
  TMapselFmt = record
    base: LongWord;
    bitDepth, idShift, idLen, hfShift, hfLen, vfShift, vfLen, pbShift, pbLen: Integer;
  end;

  TRec = record
    data: TBytes;          // buffer allineato a 4
    size: Integer;         // dimensione logica (rec_size)
  end;

  TGrit = record
    srcPath, dstPath, symName: string;
    bExport, bHeader: Boolean;
    areaLeft, areaTop, areaRight, areaBottom: Integer;
    gfxProcMode, gfxDataType, gfxCompression, gfxMode, gfxBpp, gfxOffset: Integer;
    gfxHasAlpha, gfxIsOffsetOnZero: Boolean;
    gfxAlphaColor: TRGBQuad;
    mapProcMode, mapDataType, mapCompression, mapRedux, mapLayout: Integer;
    msFormat: TMapselFmt;
    tileWidth, tileHeight, metaWidth, metaHeight: Integer;
    bColMajor: Boolean;
    palProcMode, palDataType, palCompression, palAlphaId, palStart, palEnd: Integer;
    palHasAlpha, palEndSet: Boolean;
    srcDib, dib: TDib;
    gfxRec, mapRec, metaRec, palRec: TRec;
  end;

  TArgs = array of string;

var
  ErrMsg: string;
  Quiet: Boolean = True;

procedure GritInit(var gr: TGrit);
procedure GritInitFromDib(var gr: TGrit);
function GritParse(var gr: TGrit; const args: TArgs): Boolean;
function GritValidate(var gr: TGrit): Boolean;
function GritPrep(var gr: TGrit): Boolean;
function GritExport(var gr: TGrit): Boolean;
procedure GritFree(var gr: TGrit);

{ CLI in stile grit: match per prefisso sul primo argomento (da indice 1). }
function CliFind(const key: string; const args: TArgs): Integer;
function CliBool(const key: string; const args: TArgs): Boolean;
function CliInt(const key: string; const args: TArgs; dflt: Integer): Integer;
function CliStr(const key: string; const args: TArgs; const dflt: string; out found: Boolean): string;

implementation

const
  c_mapselGbaText: TMapselFmt = (base: 0; bitDepth: 16; idShift: 0; idLen: 10;
    hfShift: 10; hfLen: 1; vfShift: 11; vfLen: 1; pbShift: 12; pbLen: 4);
  c_mapselGbaAffine: TMapselFmt = (base: 0; bitDepth: 8; idShift: 0; idLen: 8;
    hfShift: 10; hfLen: 0; vfShift: 11; vfLen: 0; pbShift: 12; pbLen: 0);
  CprsNames: array[0..4] of string = ('not', 'lz77', 'huf', 'rle', 'fake');
  PasTypes: array[0..4] of string = ('', 'Byte', 'Word', '', 'LongWord');
  GasTypes: array[0..4] of string = ('', '.byte', '.hword', '', '.word');

{ ---------------------------------------------------------------- CLI }

function CStrToUL(const s: string): LongInt;
var
  i, base, d: Integer;
  neg: Boolean;
  v: QWord;
begin
  i := 1;
  while (i <= Length(s)) and (s[i] in [' ', #9, #10, #13]) do Inc(i);
  neg := False;
  if (i <= Length(s)) and (s[i] in ['+', '-']) then
  begin
    neg := s[i] = '-'; Inc(i);
  end;
  base := 10;
  if (i <= Length(s)) and (s[i] = '0') then
  begin
    if (i < Length(s)) and (s[i + 1] in ['x', 'X']) and (i + 1 < Length(s)) and
       (s[i + 2] in ['0'..'9', 'a'..'f', 'A'..'F']) then
    begin
      base := 16; Inc(i, 2);
    end
    else
      base := 8;
  end;
  v := 0;
  while i <= Length(s) do
  begin
    case s[i] of
      '0'..'9': d := Ord(s[i]) - 48;
      'a'..'z': d := Ord(s[i]) - 87;
      'A'..'Z': d := Ord(s[i]) - 55;
    else
      Break;
    end;
    if d >= base then Break;
    v := v * QWord(base) + QWord(d);
    Inc(i);
  end;
  if neg then v := QWord(-Int64(v));
  Result := LongInt(LongWord(v));
end;

function CliFind(const key: string; const args: TArgs): Integer;
var
  i: Integer;
begin
  for i := 1 to High(args) do
    if Copy(args[i], 1, Length(key)) = key then Exit(i);
  Result := Length(args);
end;

function CliBool(const key: string; const args: TArgs): Boolean;
begin
  Result := CliFind(key, args) < Length(args);
end;

function CliStr(const key: string; const args: TArgs; const dflt: string; out found: Boolean): string;
var
  pos: Integer;
begin
  found := False;
  pos := CliFind(key, args);
  if pos >= Length(args) then Exit(dflt);
  Result := Copy(args[pos], Length(key) + 1, MaxInt);
  if Result <> '' then begin found := True; Exit; end;
  if pos = High(args) then Exit(dflt);
  found := True;
  Result := args[pos + 1];
end;

function CliInt(const key: string; const args: TArgs; dflt: Integer): Integer;
var
  s: string;
  f: Boolean;
begin
  s := CliStr(key, args, '', f);
  if not f then Exit(dflt);
  Result := CStrToUL(s);
end;

function Str2Rgb(const s: string): TRGBQuad;
var
  clr: LongWord;
  n: Integer;
  t: string;
begin
  t := s;
  if (Length(t) > 1) and (t[2] in ['x', 'X']) then n := Length(t) - 2 else n := Length(t);
  if (Length(t) > 1) and (t[1] = '0') and (t[2] in ['x', 'X']) then Delete(t, 1, 2);
  clr := LongWord(CStrToUL('0x' + t));
  Result.A := 0;
  if n <= 4 then
  begin
    Result.R := (clr and 31) * 255 div 31;
    Result.G := ((clr shr 5) and 31) * 255 div 31;
    Result.B := ((clr shr 10) and 31) * 255 div 31;
  end
  else
  begin
    Result.R := (clr shr 16) and 255;
    Result.G := (clr shr 8) and 255;
    Result.B := clr and 255;
  end;
end;

{ ------------------------------------------------------------- path }

function PathGetExtPos(const p: string): Integer;   // indice dopo il '.', 0 se assente
var
  i, s: Integer;
begin
  s := LastDelimiter('/', p);
  Result := 0;
  for i := Length(p) downto s + 1 do
    if p[i] = '.' then Exit(i + 1);
end;

function PathReplExt(const p, ext: string): string;
var
  e: Integer;
begin
  e := PathGetExtPos(p);
  if e > 0 then Result := Copy(p, 1, e - 1) + ext
  else Result := p + '.' + ext;
end;

function PathGetTitle(const p: string): string;
var
  i: Integer;
begin
  Result := Copy(p, LastDelimiter('/', p) + 1, MaxInt);
  for i := Length(Result) downto 1 do
    if Result[i] = '.' then
    begin
      SetLength(Result, i - 1); Break;
    end;
end;

function StrFixIdent(const s: string): string;
var
  i: Integer;
begin
  Result := s;
  if Result = '' then Exit('_');
  if not (Result[1] in ['a'..'z', 'A'..'Z']) then Result[1] := '_';
  for i := 2 to Length(Result) do
    if not (Result[i] in ['a'..'z', 'A'..'Z', '0'..'9', '_']) then Result[i] := '_';
end;

{ ------------------------------------------------------- init/parse }

procedure GritInit(var gr: TGrit);
begin
  gr.bExport := True; gr.bHeader := True;
  gr.areaLeft := 0; gr.areaTop := 0; gr.areaRight := 0; gr.areaBottom := 0;
  gr.gfxProcMode := EXPORT_; gr.gfxDataType := 2; gr.gfxCompression := CPRS_OFF;
  gr.gfxMode := GFX_TILE; gr.gfxHasAlpha := False;
  gr.gfxAlphaColor.R := 255; gr.gfxAlphaColor.G := 0; gr.gfxAlphaColor.B := 255; gr.gfxAlphaColor.A := 0;
  gr.gfxBpp := 8; gr.gfxOffset := 0; gr.gfxIsOffsetOnZero := False;
  gr.mapProcMode := EXCLUDE; gr.mapDataType := 1; gr.mapCompression := CPRS_OFF;
  gr.mapRedux := RDX_TILE or RDX_FLIP; gr.mapLayout := MAP_FLAT;
  gr.msFormat := c_mapselGbaText;
  gr.tileWidth := 0; gr.tileHeight := 0; gr.metaWidth := 1; gr.metaHeight := 1;
  gr.bColMajor := False;
  gr.palProcMode := EXPORT_; gr.palDataType := 1; gr.palCompression := CPRS_OFF;
  gr.palHasAlpha := False; gr.palAlphaId := 0; gr.palStart := 0; gr.palEnd := 256;
  gr.palEndSet := False;
end;

procedure GritInitFromDib(var gr: TGrit);
begin
  if gr.srcDib.NClrs <> 0 then gr.palEnd := gr.srcDib.NClrs else gr.palEnd := 256;
  if gr.srcDib.Bpp > 8 then gr.gfxBpp := 16 else gr.gfxBpp := gr.srcDib.Bpp;
  gr.areaRight := gr.srcDib.W;
  gr.areaBottom := gr.srcDib.H;
end;

function ParseCprs(const key: string; const args: TArgs): Integer;
var
  s: string;
  f: Boolean;
begin
  s := CliStr(key, args, '', f);
  if s = '' then Exit(-1);
  case s[1] of
    'h': Result := CPRS_HUFF;
    'l': Result := CPRS_LZ77;
    'r': Result := CPRS_RLE;
    '!': Result := CPRS_OFF;
    '0': Result := CPRS_HEADER;
  else
    Result := -1;
  end;
end;

procedure BfSet(var y: LongWord; x: LongWord; shift, len: Integer);
var
  m: LongWord;
begin
  m := (LongWord(1) shl len) - 1;
  y := (y and not (m shl shift)) or ((x and m) shl shift);
end;

{ Formato voci mappa "((\d):)?([iphv_]\d*)+", campi big-endian allineati a destra
  (grit_parse_mapsel_format). }
procedure ParseMapselFormat(const key: string; out mf: TMapselFmt);
var
  i, c, val, nBits, pos: Integer;

  function ReadNum: Integer;
  var
    st: Integer;
  begin
    st := i;
    if (i <= Length(key)) and (key[i] in ['+', '-']) then Inc(i);
    if (i < Length(key)) and (key[i] = '0') and (key[i + 1] in ['x', 'X']) then Inc(i, 2);
    while (i <= Length(key)) and (key[i] in ['0'..'9', 'a'..'f', 'A'..'F']) do
    begin
      if (key[i] in ['a'..'f', 'A'..'F']) and not ((st + 1 < i) and (key[st] = '0') and (key[st + 1] in ['x', 'X'])) then Break;
      Inc(i);
    end;
    Result := CStrToUL(Copy(key, st, i - st));
    if i = st then Result := 0;
  end;

begin
  FillChar(mf, SizeOf(mf), 0);
  i := 1;
  nBits := ReadNum;
  if (i <= Length(key)) and (key[i] = ':') then Inc(i);
  pos := 0;
  while i <= Length(key) do
  begin
    c := Ord(key[i]); Inc(i);
    val := ReadNum;
    if val < 1 then val := 1;
    case Chr(c) of
      'i': begin mf.idShift := pos; mf.idLen := val; end;
      'p': begin mf.pbShift := pos; mf.pbLen := val; end;
      'h': begin mf.hfShift := pos; mf.hfLen := val; end;
      'v': begin mf.vfShift := pos; mf.vfLen := val; end;
      '_': ;
    else
      WriteLn(StdErr, 'img2fpc: opzione mapsel sconosciuta ', Chr(c));
      val := 0;
    end;
    Inc(pos, val);
  end;
  mf.idShift := pos - mf.idLen - mf.idShift;
  mf.pbShift := pos - mf.pbLen - mf.pbShift;
  mf.hfShift := pos - mf.hfLen - mf.hfShift;
  mf.vfShift := pos - mf.vfLen - mf.vfShift;
  // come grit su x86_64: sizeof(long) = 8, quindi nBits > 8 viene ignorato
  if (nBits < pos) or (nBits > 8) then nBits := pos;
  if nBits < 8 then
  begin
    val := 1;
    while val < nBits do val := val * 2;
    mf.bitDepth := val;
  end
  else
    mf.bitDepth := (nBits + 7) div 8 * 8;
end;

function GritParse(var gr: TGrit; const args: TArgs): Boolean;
var
  val: Integer;
  s: string;
  f: Boolean;
  mf: TMapselFmt;
begin
  Result := True;
  val := CliInt('-U', args, 0);
  if val <> 0 then
  begin
    val := val shr 4;
    gr.palDataType := val; gr.gfxDataType := val; gr.mapDataType := val;
  end;
  val := ParseCprs('-Z', args);
  if val <> -1 then
  begin
    gr.palCompression := val; gr.gfxCompression := val; gr.mapCompression := val;
  end;
  // --- palette
  if not CliBool('-p!', args) then
  begin
    gr.palProcMode := EXPORT_;
    gr.palDataType := CliInt('-pu', args, 16) shr 4;
    val := ParseCprs('-pz', args);
    if val <> -1 then gr.palCompression := val;
    gr.palStart := CliInt('-ps', args, 0);
    val := CliInt('-pn', args, -1);
    if val >= 0 then
    begin
      gr.palEnd := gr.palStart + val; gr.palEndSet := True;
    end
    else
    begin
      val := CliInt('-pe', args, -1);
      if val >= 0 then gr.palEnd := val;
    end;
  end
  else
    gr.palProcMode := EXCLUDE;
  val := CliInt('-pT', args, -1);
  if val >= 0 then
  begin
    gr.palHasAlpha := True; gr.palAlphaId := val;
  end;
  // --- grafica
  if not CliBool('-g!', args) then
  begin
    gr.gfxProcMode := EXPORT_;
    gr.gfxDataType := CliInt('-gu', args, 32) shr 4;
    val := ParseCprs('-gz', args);
    if val <> -1 then gr.gfxCompression := val;
    gr.gfxOffset := CliInt('-gA', args, 0);
    gr.gfxIsOffsetOnZero := gr.gfxOffset <> 0;
    if gr.gfxOffset = 0 then gr.gfxOffset := CliInt('-ga', args, 0);
  end
  else
    gr.gfxProcMode := EXCLUDE;
  if CliBool('-gb', args) then gr.gfxMode := GFX_BMP
  else gr.gfxMode := GFX_TILE;
  s := CliStr('-gB', args, '', f);
  if f then
  begin
    if SameText(s, 'a3i5') or SameText(s, 'a5i3') or SameText(s, '4x4') then
    begin
      ErrMsg := 'i formati texture (-gB' + s + ') non sono supportati';
      Exit(False);
    end;
    val := CliInt('-gB', args, 0);
    if val <> 0 then gr.gfxBpp := val;
  end;
  if CliBool('-gT', args) then
  begin
    s := CliStr('-gT', args, 'FF00FF', f);
    if (s = '') or (s[1] <> '!') then
    begin
      gr.gfxAlphaColor := Str2Rgb(s);
      gr.gfxHasAlpha := True;
    end
    else
      gr.gfxMode := GFX_BMP_A;
  end;
  // --- mappa
  if (not CliBool('-m', args)) or CliBool('-m!', args) then
    gr.mapProcMode := EXCLUDE
  else
  begin
    gr.mapProcMode := EXPORT_;
    gr.mapDataType := CliInt('-mu', args, 16) shr 4;
    val := ParseCprs('-mz', args);
    if val <> -1 then gr.mapCompression := val;
    s := CliStr('-mR', args, '', f);
    if s <> '' then
      case s[1] of
        '!': gr.mapRedux := RDX_OFF;
        '4': gr.mapRedux := RDX_TILE or RDX_FLIP or RDX_PBANK;
        '8': gr.mapRedux := RDX_TILE or RDX_FLIP;
        'a': gr.mapRedux := RDX_TILE;
      else
        gr.mapRedux := RDX_TILE;
        if Pos('f', s) > 0 then gr.mapRedux := gr.mapRedux or RDX_FLIP;
        if Pos('p', s) > 0 then gr.mapRedux := gr.mapRedux or RDX_PBANK;
      end;
    s := CliStr('-mL', args, '', f);
    if s <> '' then
      case s[1] of
        'f': gr.mapLayout := MAP_FLAT;
        's': gr.mapLayout := MAP_REG;
        'a': gr.mapLayout := MAP_AFFINE;
      end;
    if gr.mapLayout = MAP_AFFINE then mf := c_mapselGbaAffine else mf := c_mapselGbaText;
    s := CliStr('-mB', args, '', f);
    if s <> '' then
    begin
      ParseMapselFormat(s, mf);
      if not (mf.bitDepth in [8, 16]) then
      begin
        ErrMsg := Format('-mB%s: voci di mappa a %d bit non supportate (solo 8 o 16)', [s, mf.bitDepth]);
        Exit(False);
      end;
    end;
    mf.base := LongWord(CliInt('-ma', args, 0));
    val := CliInt('-mp', args, -1);
    if val >= 0 then
    begin
      BfSet(mf.base, LongWord(val), mf.pbShift, mf.pbLen);
      gr.mapRedux := gr.mapRedux and not RDX_PBANK;
    end;
    gr.msFormat := mf;
  end;
  // --- area
  gr.areaLeft := CliInt('-al', args, 0);
  val := CliInt('-aw', args, -1);
  if val <> -1 then gr.areaRight := gr.areaLeft + val
  else
  begin
    val := CliInt('-ar', args, -1);
    if val <> -1 then gr.areaRight := val;
  end;
  gr.areaTop := CliInt('-at', args, 0);
  val := CliInt('-ah', args, -1);
  if val <> -1 then gr.areaBottom := gr.areaTop + val
  else
  begin
    val := CliInt('-ab', args, -1);
    if val <> -1 then gr.areaBottom := val;
  end;
  // --- tile
  gr.bColMajor := CliBool('-tc', args);
  if CliBool('-gb', args) then
  begin
    gr.tileWidth := CliInt('-tw', args, 1); gr.tileHeight := CliInt('-th', args, 1);
  end
  else
  begin
    gr.tileWidth := CliInt('-tw', args, 8); gr.tileHeight := CliInt('-th', args, 8);
  end;
  gr.metaWidth := CliInt('-Mw', args, 1);
  gr.metaHeight := CliInt('-Mh', args, 1);
  if CliBool('-MRp', args) then gr.mapRedux := gr.mapRedux or META_PAL;
  // --- file
  gr.bHeader := not CliBool('-fh!', args);
  s := CliStr('-ft', args, '', f);
  if s <> '' then
    case s[1] of
      '!': gr.bExport := False;
      's': ;
    else
      ErrMsg := 'tipo di file -ft' + s + ' non supportato (solo -fts)';
      Exit(False);
    end;
  if CliBool('-fr', args) then
  begin
    ErrMsg := 'formato GRF (-fr) non supportato';
    Exit(False);
  end;
  gr.symName := CliStr('-s', args, '', f);
  s := CliStr('-o', args, '', f);
  if s <> '' then gr.dstPath := StringReplace(s, '\', '/', [rfReplaceAll]);
end;

{ ---------------------------------------------------------- validate }

function GritValidate(var gr: TGrit): Boolean;
var
  tmp, nclrs, al, at, ar, ab, aw, ah, bw, bh: Integer;
begin
  Result := False;
  if gr.bExport then
  begin
    if (gr.srcPath = '') and (gr.dstPath = '') then
    begin
      ErrMsg := 'nessun percorso'; Exit;
    end;
    if gr.dstPath = '' then
      gr.dstPath := Copy(gr.srcPath, LastDelimiter('/', gr.srcPath) + 1, MaxInt);
    gr.dstPath := PathReplExt(gr.dstPath, 's');
    if gr.symName = '' then gr.symName := PathGetTitle(gr.dstPath);
    gr.symName := StrFixIdent(gr.symName);
  end;
  case gr.gfxBpp of
    0: gr.gfxBpp := 8;
    1, 2, 4, 8: ;
    16, 24, 32:
      begin
        gr.gfxBpp := 16;
        gr.mapProcMode := EXCLUDE;
        gr.palProcMode := EXCLUDE;
      end;
  else
    ErrMsg := Format('bpp non valido: %d', [gr.gfxBpp]); Exit;
  end;
  if gr.palProcMode <> EXCLUDE then
  begin
    if gr.palStart > gr.palEnd then
    begin
      tmp := gr.palStart; gr.palStart := gr.palEnd; gr.palEnd := tmp;
    end;
    if gr.palStart < 0 then gr.palStart := 0;
    nclrs := gr.srcDib.NClrs;
    if (nclrs <> 0) and (gr.palEnd > gr.palStart + nclrs) then
      gr.palEnd := gr.palStart + nclrs;
  end;
  // area
  if (gr.gfxProcMode <> EXCLUDE) or (gr.mapProcMode <> EXCLUDE) then
  begin
    al := gr.areaLeft; at := gr.areaTop; ar := gr.areaRight; ab := gr.areaBottom;
    if al > ar then begin tmp := al; al := ar; ar := tmp; end;
    if at > ab then begin tmp := at; at := ab; ab := tmp; end;
    if ar = 0 then ar := gr.srcDib.W;
    if ab = 0 then ab := gr.srcDib.H;
    aw := ar - al; ah := ab - at;
    if gr.metaWidth < 1 then gr.metaWidth := 1;
    if gr.metaHeight < 1 then gr.metaHeight := 1;
    if gr.gfxMode = GFX_TILE then
    begin
      if gr.tileWidth < 4 then gr.tileWidth := 8;
      if gr.tileHeight < 4 then gr.tileHeight := 8;
    end
    else
    begin
      if gr.tileWidth < 1 then gr.tileWidth := 1;
      if gr.tileHeight < 1 then gr.tileHeight := 1;
    end;
    if not ((gr.mapProcMode = EXPORT_) and (gr.mapLayout = MAP_REG)) then
    begin
      bw := gr.metaWidth * gr.tileWidth; bh := gr.metaHeight * gr.tileHeight;
    end
    else
    begin
      bw := 256; bh := 256;
    end;
    if aw mod bw <> 0 then aw := (aw + bw - 1) div bw * bw;
    if ah mod bh <> 0 then ah := (ah + bh - 1) div bh * bh;
    gr.areaLeft := al; gr.areaTop := at;
    gr.areaRight := al + aw; gr.areaBottom := at + ah;
  end;
  Result := True;
end;

{ ------------------------------------------------------------ tilemap }

type
  TMapsel = record
    index, hf, vf, pb: Integer;
  end;
  TMapselArr = array of TMapsel;

  TTilemap = record
    width, height: Integer;
    data: TMapselArr;
    tiles: TDib;
  end;

const
  TMAP_TILE = 1; TMAP_FLIP = 2; TMAP_PBANK = 4; TMAP_COLMAJOR = $80;

{ Riduzione dei tile. Equivalente a tmap_init_from_dib + dib_find di cldib,
  ma con ricerca via hash: i tile nel set sono unici (a meno della maschera),
  quindi il primo match per indice coincide con l'unico match. }
function TmapInitFromDib(dib: TDib; tileW, tileH, flags: Integer): TTilemap;
var
  mapW, mapH, mapN, nb, tmpP, tileS, rowB, rdxN, hsize, hmask: Integer;
  rdx: array of Byte;
  htab: array of Integer;
  tmp, flp: array of Byte;
  mask: array of Byte;
  tx, ty, iy, i, n: Integer;
  me: TMapsel;
  usePb, found: Boolean;

  function HashOf(const t: array of Byte): LongWord;
  var
    y, x: Integer;
    h: LongWord;
  begin
    h := 2166136261;
    for y := 0 to tileH - 1 do
      for x := 0 to rowB - 1 do
        h := (h xor (t[y * tmpP + x] and mask[x])) * 16777619;
    Result := h;
  end;

  function Equal(const t: array of Byte; id: Integer): Boolean;
  var
    y, x, o: Integer;
  begin
    o := id * tileS;
    for y := 0 to tileH - 1 do
      for x := 0 to rowB - 1 do
        if ((t[y * tmpP + x] xor rdx[o + y * tmpP + x]) and mask[x]) <> 0 then Exit(False);
    Result := True;
  end;

  function Lookup(const t: array of Byte): Integer;
  var
    h: LongWord;
  begin
    h := HashOf(t) and LongWord(hmask);
    while htab[h] >= 0 do
    begin
      if Equal(t, htab[h]) then Exit(htab[h]);
      h := (h + 1) and LongWord(hmask);
    end;
    Result := -1;
  end;

  procedure Insert(id: Integer);
  var
    h: LongWord;
  begin
    h := HashOf(rdx[id * tileS]) and LongWord(hmask);
    while htab[h] >= 0 do h := (h + 1) and LongWord(hmask);
    htab[h] := id;
  end;

  procedure HFlipT(var t: array of Byte);
  var
    y, x, k: Integer;
    b: Byte;
  begin
    for y := 0 to tileH - 1 do
      for x := 0 to tileW div 2 - 1 do
        for k := 0 to nb - 1 do
        begin
          b := t[y * tmpP + x * nb + k];
          t[y * tmpP + x * nb + k] := t[y * tmpP + (tileW - 1 - x) * nb + k];
          t[y * tmpP + (tileW - 1 - x) * nb + k] := b;
        end;
  end;

  procedure VFlipT(var t: array of Byte);
  var
    y, x: Integer;
    b: Byte;
  begin
    for y := 0 to tileH div 2 - 1 do
      for x := 0 to tmpP - 1 do
      begin
        b := t[y * tmpP + x];
        t[y * tmpP + x] := t[(tileH - 1 - y) * tmpP + x];
        t[(tileH - 1 - y) * tmpP + x] := b;
      end;
  end;

  procedure DoTile;
  var
    y, x, o, cnt: Integer;
  begin
    for y := 0 to tileH - 1 do
    begin
      o := (ty * tileH + y) * dib.Pitch + tx * tileW * nb;
      cnt := tmpP;
      if o + cnt > Length(dib.Data) then cnt := Length(dib.Data) - o;
      FillChar(tmp[y * tmpP], tmpP, 0);
      if cnt > 0 then Move(dib.Data[o], tmp[y * tmpP], cnt);
    end;
    // dib_find
    me.index := rdxN; me.hf := 0; me.vf := 0; me.pb := 0;
    if usePb then
    begin
      for y := 0 to tileH - 1 do
      begin
        for x := 0 to tileW - 1 do
          if tmp[y * tmpP + x] and $0F <> 0 then
          begin
            me.pb := (tmp[y * tmpP + x] shr 4) and $0F;
            Break;
          end;
        if x < tileW - 1 then Break;
        if tmp[y * tmpP + tileW - 1] and $0F <> 0 then Break;
      end;
    end;
    found := False;
    if flags and TMAP_TILE <> 0 then
    begin
      i := Lookup(tmp);
      if i >= 0 then
      begin
        me.index := i; found := True;
      end
      else if flags and TMAP_FLIP <> 0 then
      begin
        Move(tmp[0], flp[0], tileS);
        HFlipT(flp);
        i := Lookup(flp);
        if i >= 0 then begin me.index := i; me.hf := 1; found := True; end
        else
        begin
          VFlipT(flp);
          i := Lookup(flp);
          if i >= 0 then begin me.index := i; me.hf := 1; me.vf := 1; found := True; end
          else
          begin
            HFlipT(flp);
            i := Lookup(flp);
            if i >= 0 then begin me.index := i; me.vf := 1; found := True; end;
          end;
        end;
      end;
    end;
    if not found then
    begin
      Move(tmp[0], rdx[rdxN * tileS], tileS);
      if flags and TMAP_TILE <> 0 then Insert(rdxN);
      Inc(rdxN);
    end;
    me.index := me.index and $FFFF;
  end;

begin
  mapW := dib.W div tileW; mapH := dib.H div tileH; mapN := mapW * mapH;
  nb := dib.Bpp shr 3;
  tmpP := DibAlign(tileW, dib.Bpp);
  tileS := tmpP * tileH;
  rowB := tileW * nb;
  SetLength(rdx, (mapN + 1) * tileS);
  FillChar(rdx[0], Length(rdx), 0);
  SetLength(tmp, tileS); SetLength(flp, tileS);
  usePb := (dib.Bpp = 8) and (flags and TMAP_PBANK <> 0);
  SetLength(mask, rowB);
  for i := 0 to rowB - 1 do
    if usePb then mask[i] := $0F else mask[i] := $FF;
  hsize := 1;
  while hsize < 2 * (mapN + 1) do hsize := hsize * 2;
  hmask := hsize - 1;
  SetLength(htab, hsize);
  for i := 0 to hsize - 1 do htab[i] := -1;
  rdxN := 1;
  if flags and TMAP_TILE <> 0 then Insert(0);
  SetLength(Result.data, mapN);
  if flags and TMAP_COLMAJOR <> 0 then
  begin
    for tx := 0 to mapW - 1 do
      for ty := 0 to mapH - 1 do
      begin
        DoTile;
        Result.data[tx * mapH + ty] := me;
      end;
    n := mapW; mapW := mapH; mapH := n;
  end
  else
    for ty := 0 to mapH - 1 do
      for tx := 0 to mapW - 1 do
      begin
        DoTile;
        Result.data[ty * mapW + tx] := me;
      end;
  Result.width := mapW; Result.height := mapH;
  Result.tiles := TDib.Create(tileW, rdxN * tileH, dib.Bpp);
  Result.tiles.NClrs := dib.NClrs;
  Result.tiles.Pal := dib.Pal;
  Move(rdx[0], Result.tiles.Data[0], rdxN * tileS);
end;

function TmapPack(const tm: TTilemap; const mf: TMapselFmt): TRec;
var
  i: Integer;
  res: LongWord;
  w: Word;
begin
  Result.size := tm.width * tm.height * (mf.bitDepth div 8);
  SetLength(Result.data, Align4(Result.size));
  if Length(Result.data) > 0 then FillChar(Result.data[0], Length(Result.data), 0);
  for i := 0 to tm.width * tm.height - 1 do
    if mf.bitDepth = 8 then
      Result.data[i] := tm.data[i].index and $FF
    else
    begin
      res := 0;
      if mf.idLen <> 0 then BfSet(res, tm.data[i].index, mf.idShift, mf.idLen);
      if mf.hfLen <> 0 then BfSet(res, tm.data[i].hf, mf.hfShift, mf.hfLen);
      if mf.vfLen <> 0 then BfSet(res, tm.data[i].vf, mf.vfShift, mf.vfLen);
      if mf.pbLen <> 0 then BfSet(res, tm.data[i].pb, mf.pbShift, mf.pbLen);
      w := Word(res + mf.base);
      Result.data[i * 2] := w and $FF;
      Result.data[i * 2 + 1] := w shr 8;
    end;
end;

{ -------------------------------------------------------- compressione }

function GritCompress(var rec: TRec; mode: Integer): Boolean;
var
  d: TBytes;
begin
  Result := True;
  case mode of
    CPRS_OFF: ;
    CPRS_LZ77: begin d := Lz77Compress(rec.data, rec.size); rec.data := d; rec.size := Length(d); end;
    CPRS_RLE: begin d := RleCompress(rec.data, rec.size); rec.data := d; rec.size := Length(d); end;
    CPRS_HEADER:
      begin
        SetLength(d, Align4(rec.size) + 4);
        FillChar(d[0], Length(d), 0);
        d[0] := $00; d[1] := rec.size and $FF; d[2] := (rec.size shr 8) and $FF;
        d[3] := (rec.size shr 16) and $FF;
        if rec.size > 0 then Move(rec.data[0], d[4], rec.size);
        rec.data := d; rec.size := Length(d);
      end;
  else
    ErrMsg := 'compressione Huffman non supportata';
    Result := False;
  end;
end;

{ ---------------------------------------------------------------- prep }

function RgbDist(const a, b: TRGBQuad): LongWord;
begin
  Result := LongWord(Sqr(Integer(a.R) - b.R) + Sqr(Integer(a.G) - b.G) + Sqr(Integer(a.B) - b.B));
end;

function PrepWorkDib(var gr: TGrit): Boolean;
var
  d, d2: TDib;
  i, n, iimin: Integer;
  clr, wd: Word;
  dist, distMin: LongWord;
  t: TRGBQuad;
  p: PByte;
begin
  Result := False;
  d := DibCopy(gr.srcDib, gr.areaLeft, gr.areaTop, gr.areaRight, gr.areaBottom);
  if (gr.gfxBpp = 16) and (gr.gfxMode <> GFX_TILE) then
  begin
    if d.Bpp <> 16 then
    begin
      d2 := DibConvertCopy(d, 16);
      if (d.Bpp <= 8) and gr.palHasAlpha and not gr.gfxHasAlpha then
      begin
        gr.gfxHasAlpha := True;
        gr.gfxAlphaColor := d.Pal[gr.palAlphaId];
      end;
      d.Free;
      if d2 = nil then begin ErrMsg := 'conversione bpp fallita'; Exit; end;
      d := d2;
    end;
    n := d.SizeImg div 2;
    p := @d.Data[0];
    if gr.gfxHasAlpha then
    begin
      clr := RGB16(gr.gfxAlphaColor.B, gr.gfxAlphaColor.G, gr.gfxAlphaColor.R);
      for i := 0 to n - 1 do
      begin
        wd := SwapRGB16(p[2 * i] or (p[2 * i + 1] shl 8));
        if wd <> clr then wd := wd or $8000;
        p[2 * i] := wd and $FF; p[2 * i + 1] := wd shr 8;
      end;
    end
    else
      for i := 0 to n - 1 do
      begin
        wd := SwapRGB16(p[2 * i] or (p[2 * i + 1] shl 8));
        if gr.gfxMode = GFX_BMP_A then wd := wd or $8000;
        p[2 * i] := wd and $FF; p[2 * i + 1] := wd shr 8;
      end;
  end
  else if d.Bpp <> 8 then
  begin
    if not DibConvert(d, 8) then
    begin
      d.Free; ErrMsg := 'conversione bpp fallita'; Exit;
    end;
  end;
  if d.Bpp = 8 then
  begin
    if gr.gfxHasAlpha and not gr.palHasAlpha then
    begin
      iimin := 0;
      distMin := RgbDist(gr.gfxAlphaColor, d.Pal[0]);
      for i := 1 to 255 do
      begin
        dist := RgbDist(gr.gfxAlphaColor, d.Pal[i]);
        if dist < distMin then begin iimin := i; distMin := dist; end;
      end;
      if distMin < 576 then
      begin
        gr.palHasAlpha := True; gr.palAlphaId := iimin;
      end;
    end;
    if gr.palHasAlpha then
    begin
      for i := 0 to d.SizeImg - 1 do
        if d.Data[i] = 0 then d.Data[i] := gr.palAlphaId
        else if d.Data[i] = gr.palAlphaId then d.Data[i] := 0;
      t := d.Pal[0]; d.Pal[0] := d.Pal[gr.palAlphaId and 255]; d.Pal[gr.palAlphaId and 255] := t;
    end;
  end;
  gr.dib := d;
  Result := True;
end;

function PrepTiles(var gr: TGrit): Boolean;
var
  tileW, tileH, frameW, frameH, lastH, t: Integer;
  bMeta, bTile: Boolean;
begin
  tileW := gr.tileWidth; tileH := gr.tileHeight;
  frameW := tileW * gr.metaWidth; frameH := tileH * gr.metaHeight;
  bMeta := gr.metaWidth * gr.metaHeight > 1;
  bTile := tileW * tileH > 1;
  if gr.bColMajor then
  begin
    lastH := gr.dib.H;
    if bMeta then begin t := frameH; frameH := lastH; lastH := t; end;
    if bTile then begin t := tileH; tileH := lastH; lastH := t; end;
  end;
  Result := True;
  if bMeta and not DibRedim(gr.dib, frameW, frameH, 0) then
  begin
    ErrMsg := 'meta-tiling fallito'; Exit(False);
  end;
  if bTile and not DibRedim(gr.dib, tileW, tileH, 0) then
  begin
    ErrMsg := 'tiling fallito'; Exit(False);
  end;
end;

function PrepMap(var gr: TGrit): Boolean;
var
  work: TDib;
  meta, map: TTilemap;
  flags, bw, bh: Integer;
begin
  Result := True;
  if gr.dib.Bpp < 8 then Exit;     // come grit: niente mappa sotto 8 bpp
  work := gr.dib;
  if gr.mapLayout = MAP_REG then
  begin
    bw := 256; bh := 256;
    if gr.bColMajor then
    begin
      bw := work.W; bh := work.H;
      DibRedim(work, 256, bh, 0);
    end;
    if not DibRedim(work, bw, bh, 0) then
    begin
      gr.dib := work; ErrMsg := 'tiling SBB fallito'; Exit(False);
    end;
  end;
  if gr.metaWidth * gr.metaHeight > 1 then
  begin
    flags := TMAP_TILE;
    if gr.mapRedux and META_PAL <> 0 then flags := flags or TMAP_PBANK;
    if gr.bColMajor then flags := flags or TMAP_COLMAJOR;
    meta := TmapInitFromDib(work, gr.metaWidth * gr.tileWidth, gr.metaHeight * gr.tileHeight, flags);
    gr.metaRec := TmapPack(meta, c_mapselGbaText);
    work.Free;
    if gr.bColMajor then
    begin
      work := meta.tiles;
      DibRedim(work, (meta.tiles.H div (gr.metaHeight * gr.tileHeight)) * gr.metaWidth * gr.tileWidth,
        gr.metaHeight * gr.tileHeight, 0);
    end
    else
      work := meta.tiles;
  end;
  flags := 0;
  if gr.mapRedux and RDX_TILE <> 0 then flags := flags or TMAP_TILE;
  if gr.mapRedux and RDX_FLIP <> 0 then flags := flags or TMAP_FLIP;
  if gr.mapRedux and RDX_PBANK <> 0 then flags := flags or TMAP_PBANK;
  if gr.bColMajor then flags := flags or TMAP_COLMAJOR;
  map := TmapInitFromDib(work, gr.tileWidth, gr.tileHeight, flags);
  gr.mapRec := TmapPack(map, gr.msFormat);
  if not GritCompress(gr.mapRec, gr.mapCompression) then Exit(False);
  work.Free;
  gr.dib := map.tiles;
end;

function PrepGfx(var gr: TGrit): Boolean;
var
  srcB, srcS, dstB, dstS, i, sh, base, tmp, dmask, o: Integer;
  base0: Boolean;
  src: PByte;
  rec: TRec;
  buf: LongWord;
begin
  srcB := gr.dib.Bpp;
  srcS := gr.dib.SizeImg;
  src := @gr.dib.Data[0];
  dstB := gr.gfxBpp;
  dstS := Align4(DibAlign(srcS * 8 div srcB, dstB));
  SetLength(rec.data, dstS);
  if dstS > 0 then FillChar(rec.data[0], dstS, 0);
  rec.size := dstS;
  if (srcB = 8) and (dstB <> 8) then
  begin
    // data_bit_pack, ordine little-endian (pixel 0 nei bit bassi)
    base := gr.gfxOffset; base0 := gr.gfxIsOffsetOnZero;
    dmask := (1 shl dstB) - 1;
    buf := 0; sh := 0; o := 0;
    for i := 0 to srcS - 1 do
    begin
      tmp := src[i];
      if (tmp <> 0) or base0 then tmp := tmp - base;
      buf := buf or (LongWord(tmp and dmask) shl sh);
      Inc(sh, dstB);
      if sh >= 32 then
      begin
        if o + 3 < dstS then
        begin
          rec.data[o] := buf and $FF; rec.data[o + 1] := (buf shr 8) and $FF;
          rec.data[o + 2] := (buf shr 16) and $FF; rec.data[o + 3] := buf shr 24;
        end;
        Inc(o, 4); buf := 0; sh := 0;
      end;
    end;
    if (sh <> 0) and (o + 3 < dstS) then
    begin
      rec.data[o] := buf and $FF; rec.data[o + 1] := (buf shr 8) and $FF;
      rec.data[o + 2] := (buf shr 16) and $FF; rec.data[o + 3] := buf shr 24;
    end;
  end
  else
    for i := 0 to dstS - 1 do
    begin
      if i < srcS then tmp := src[i] else tmp := 0;
      if (tmp <> 0) or gr.gfxIsOffsetOnZero then
        rec.data[i] := Byte(tmp + gr.gfxOffset)
      else
        rec.data[i] := tmp;
    end;
  if not GritCompress(rec, gr.gfxCompression) then Exit(False);
  gr.gfxRec := rec;
  Result := True;
end;

function PrepPal(var gr: TGrit): Boolean;
var
  nclrs, i: Integer;
  q: TRGBQuad;
  c: Word;
begin
  nclrs := gr.palEnd - gr.palStart;
  if (gr.dib.NClrs < nclrs) and (nclrs <> 0) then nclrs := gr.dib.NClrs;
  if nclrs < 0 then nclrs := 0;
  gr.palRec.size := nclrs * 2;
  SetLength(gr.palRec.data, Align4(gr.palRec.size));
  if Length(gr.palRec.data) > 0 then FillChar(gr.palRec.data[0], Length(gr.palRec.data), 0);
  for i := 0 to nclrs - 1 do
  begin
    q := gr.dib.Pal[(gr.palStart + i) and 255];
    c := RGB16(q.B, q.G, q.R);
    gr.palRec.data[2 * i] := c and $FF;
    gr.palRec.data[2 * i + 1] := c shr 8;
  end;
  Result := GritCompress(gr.palRec, gr.palCompression);
end;

function GritPrep(var gr: TGrit): Boolean;
begin
  Result := False;
  if not PrepWorkDib(gr) then Exit;
  if gr.gfxMode = GFX_TILE then
  begin
    if gr.mapProcMode <> EXCLUDE then
    begin
      if not PrepMap(gr) then Exit;
    end
    else if not PrepTiles(gr) then Exit;
  end;
  if (gr.gfxProcMode <> EXCLUDE) and not PrepGfx(gr) then Exit;
  if (gr.palProcMode <> EXCLUDE) and not PrepPal(gr) then Exit;
  Result := True;
end;

{ -------------------------------------------------------------- export }

type
  TOut = record
    s: AnsiString;
    n: Integer;
  end;

procedure Put(var o: TOut; const t: AnsiString);
var
  l: Integer;
begin
  l := Length(t);
  if l = 0 then Exit;
  if o.n + l > Length(o.s) then SetLength(o.s, (o.n + l) * 2 + 4096);
  Move(t[1], o.s[o.n + 1], l);
  Inc(o.n, l);
end;

function SaveOut(var o: TOut; const fname: string): Boolean;
var
  f: File;
begin
  Result := False;
  AssignFile(f, fname);
  {$I-}
  Rewrite(f, 1);
  if IOResult <> 0 then begin ErrMsg := 'impossibile scrivere ' + fname; Exit; end;
  if o.n > 0 then BlockWrite(f, o.s[1], o.n);
  CloseFile(f);
  {$I+}
  Result := IOResult = 0;
  if not Result then ErrMsg := 'errore di scrittura su ' + fname;
end;

type
  TItem = record
    procMode, dataType, compression: Integer;
    rec: ^TRec;
    name: string;
  end;

function PrepItem(var gr: TGrit; id: Integer): TItem;
begin
  case id of
    0: begin
         Result.procMode := gr.gfxProcMode; Result.dataType := gr.gfxDataType;
         Result.compression := gr.gfxCompression; Result.rec := @gr.gfxRec;
         if gr.gfxMode = GFX_TILE then Result.name := gr.symName + 'Tiles'
         else Result.name := gr.symName + 'Bitmap';
       end;
    1: begin
         Result.procMode := gr.mapProcMode; Result.dataType := gr.mapDataType;
         Result.compression := gr.mapCompression; Result.rec := @gr.mapRec;
         if gr.metaWidth * gr.metaHeight > 1 then Result.name := gr.symName + 'MetaTiles'
         else Result.name := gr.symName + 'Map';
       end;
    2: begin
         if gr.metaWidth * gr.metaHeight > 1 then Result.procMode := gr.mapProcMode
         else Result.procMode := EXCLUDE;
         Result.dataType := gr.mapDataType;
         Result.compression := gr.mapCompression; Result.rec := @gr.metaRec;
         Result.name := gr.symName + 'MetaMap';
       end;
  else
    Result.procMode := gr.palProcMode; Result.dataType := gr.palDataType;
    Result.compression := gr.palCompression; Result.rec := @gr.palRec;
    Result.name := gr.symName + 'Pal';
  end;
end;

procedure Preface(var gr: TGrit; var o: TOut; const cmt: string);
var
  hline, str: string;
  aw, ah, mw, mh, tmp, size: Integer;
  rgb: TRGBQuad;
begin
  hline := StringOfChar('=', 72);
  Move(cmt[1], hline[1], Length(cmt));
  hline := hline + #10;
  aw := gr.areaRight - gr.areaLeft; ah := gr.areaBottom - gr.areaTop;
  mw := gr.metaWidth; mh := gr.metaHeight;
  size := 0; str := '';
  Put(o, hline + cmt + #10);
  Put(o, Format('%s'#9'%s, %dx%d@%d, '#10, [cmt, gr.symName, aw, ah, gr.gfxBpp]));
  if gr.gfxHasAlpha then
  begin
    rgb := gr.gfxAlphaColor;
    Put(o, Format('%s'#9'Transparent color : %.2X,%.2X,%.2X'#10, [cmt, rgb.R, rgb.G, rgb.B]));
  end
  else if gr.gfxMode = GFX_BMP_A then
    Put(o, cmt + #9'Alphabit on.'#10)
  else if gr.palHasAlpha then
    Put(o, Format('%s'#9'Transparent palette entry: %d.'#10, [cmt, gr.palAlphaId]));
  if gr.palProcMode = EXPORT_ then
  begin
    tmp := gr.palRec.size;
    Put(o, Format('%s'#9'+ palette %d entries, ', [cmt, tmp div 2]));
    Put(o, CprsNames[gr.palCompression] + ' compressed'#10);
    str := str + IntToStr(tmp) + ' + ';
    Inc(size, tmp);
  end;
  if gr.gfxProcMode = EXPORT_ then
  begin
    Put(o, cmt + #9'+ ');
    if gr.gfxMode = GFX_TILE then
    begin
      tmp := gr.dib.W * gr.dib.H div 64;
      Put(o, IntToStr(tmp) + ' tiles ');
      if (gr.mapProcMode <> EXCLUDE) and (gr.mapRedux <> 0) then
      begin
        Put(o, '(t');
        if gr.mapRedux and RDX_FLIP <> 0 then Put(o, '|f');
        if gr.mapRedux and RDX_PBANK <> 0 then Put(o, '|p');
        Put(o, ' reduced) ');
      end;
      if (gr.mapProcMode <> EXPORT_) and (mw * mh > 1) then
        Put(o, Format('Metatiled by %dx%d ', [mw, mh]));
    end
    else
      Put(o, 'bitmap ');
    Put(o, CprsNames[gr.gfxCompression] + ' compressed'#10);
    tmp := gr.gfxRec.size;
    str := str + IntToStr(tmp) + ' + ';
    Inc(size, tmp);
  end;
  if gr.mapProcMode = EXPORT_ then
  begin
    Put(o, cmt + #9'+ ');
    case gr.mapLayout of
      MAP_FLAT: Put(o, 'regular map (flat), ');
      MAP_REG: Put(o, 'regular map (in SBBs), ');
      MAP_AFFINE: Put(o, 'affine map, ');
    end;
    Put(o, CprsNames[gr.mapCompression] + ' compressed, ');
    tmp := gr.mapRec.size;
    str := str + IntToStr(tmp) + ' + ';
    Inc(size, tmp);
    Put(o, Format('%dx%d '#10, [aw div mw div 8, ah div mh div 8]));
    if mw * mh > 1 then
    begin
      Put(o, Format('%s'#9'Metatiled by %dx%d'#10, [cmt, mw, mh]));
      tmp := gr.metaRec.size;
      str := str + IntToStr(tmp) + ' + ';
      Inc(size, tmp);
    end;
  end;
  if Length(str) > 2 then
  begin
    str[Length(str) - 1] := '=';
    Put(o, Format('%s'#9'Total size: %s%d'#10, [cmt, str, size]));
  end;
  Put(o, cmt + #10 + cmt + #9'Time-stamp: ' + FormatDateTime('yyyy-mm-dd, hh:nn:ss', Now) + #10);
  Put(o, cmt + #9'Exported by Cearn''s GBA Image Transmogrifier, v0.9.2'#10);
  Put(o, cmt + #9'( http://www.coranac.com/projects/#grit )'#10);
  Put(o, cmt + #10 + hline + #10);
end;

const
  HexD: array[0..15] of AnsiChar = '0123456789ABCDEF';

procedure XpDataGas(var o: TOut; const data: TBytes; len, chunk: Integer);
var
  ii, jj, cols: Integer;
  b: Byte;
  hdr: AnsiString;
  hx: array[0..8] of AnsiChar;
  tmp: AnsiString;
begin
  if chunk = 1 then cols := 16 else cols := 8;
  len := (len + chunk - 1) div chunk * chunk;
  cols := cols * chunk;
  hdr := #10#9 + GasTypes[chunk] + ' 0x';
  // capienza: ~ (2*chunk+3) caratteri per elemento
  if o.n + (len div chunk) * (2 * chunk + 4) + len div cols * 12 + 64 > Length(o.s) then
    SetLength(o.s, o.n + (len div chunk) * (2 * chunk + 4) + len div cols * 12 + 4096);
  ii := 0;
  while ii < len do
  begin
    if ii mod cols = 0 then
    begin
      if (ii mod (cols * 8) = 0) and (ii <> 0) then Put(o, #10);
      Put(o, hdr);
    end
    else
      Put(o, ',0x');
    for jj := 0 to chunk - 1 do
    begin
      if ii + chunk - 1 - jj < Length(data) then b := data[ii + chunk - 1 - jj] else b := 0;
      hx[jj * 2] := HexD[b shr 4];
      hx[jj * 2 + 1] := HexD[b and 15];
    end;
    SetString(tmp, PAnsiChar(@hx[0]), chunk * 2);
    Put(o, tmp);
    Inc(ii, chunk);
  end;
end;

function GritExport(var gr: TGrit): Boolean;
var
  o: TOut;
  id, size, dtype, count: Integer;
  it: TItem;
  up: string;
begin
  Result := False;
  // .s
  o.s := ''; o.n := 0;
  Put(o, #10'@{{BLOCK(' + gr.symName + ')'#10#10);
  Preface(gr, o, '@');
  for id := 0 to 3 do
  begin
    it := PrepItem(gr, id);
    if it.procMode <> EXPORT_ then Continue;
    size := it.rec^.size;
    Put(o, #9'.section .rodata'#10#9'.align'#9'2'#10);
    Put(o, #9'.global ' + it.name + #9#9'@ ' + IntToStr(Align4(size)) + ' unsigned chars'#10);
    Put(o, #9'.hidden ' + it.name + #10 + it.name + ':');
    XpDataGas(o, it.rec^.data, size, 1 shl it.dataType);
    Put(o, #10#10);
  end;
  Put(o, '@}}BLOCK(' + gr.symName + ')'#10);
  if not SaveOut(o, gr.dstPath) then Exit;
  // .inc
  if gr.bHeader then
  begin
    o.s := ''; o.n := 0;
    up := UpperCase(gr.symName);
    Put(o, #10'{%REGION ' + gr.symName + '}'#10#10);
    Preface(gr, o, '//');
    Put(o, '{$IFNDEF GRIT_' + up + '_INC}'#10'{$DEFINE GRIT_' + up + '_INC}'#10#10);
    for id := 0 to 3 do
    begin
      it := PrepItem(gr, id);
      if it.procMode <> EXPORT_ then Continue;
      size := it.rec^.size;
      dtype := 1 shl it.dataType;
      count := Align4(size) div dtype;
      Put(o, Format('const %sLen = %d;'#10, [it.name, size]));
      Put(o, Format('      %sMax = %d;'#10, [it.name, count]));
      Put(o, Format('var %s: array [0..%d] of %s; cvar; external;'#10#10,
        [it.name, count - 1, PasTypes[dtype]]));
    end;
    Put(o, '{$ENDIF GRIT_' + up + '_INC}'#10#10'{%ENDREGION ' + gr.symName + '}'#10);
    if not SaveOut(o, PathReplExt(gr.dstPath, 'inc')) then Exit;
  end;
  Result := True;
end;

procedure GritFree(var gr: TGrit);
begin
  if gr.dib <> gr.srcDib then FreeAndNil(gr.dib);
  FreeAndNil(gr.srcDib);
  gr.dib := nil;
end;

end.
