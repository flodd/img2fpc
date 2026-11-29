{ img2fpc - DIB minimale (immagine top-down) e conversioni.
  Porting fedele di cldib (core/conv/wu) da grit. }
unit gp_dib;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

type
  TRGBQuad = packed record
    B, G, R, A: Byte;
  end;
  TPal = array[0..255] of TRGBQuad;

  TDib = class
  public
    W, H, Bpp, Pitch, NClrs: Integer;
    Pal: TPal;
    Data: array of Byte;
    constructor Create(aW, aH, aBpp: Integer);
    function Clone: TDib;
    function SizeImg: Integer; inline;
    function Row(y: Integer): PByte; inline;
  end;

function DibAlign(w, b: Integer): Integer; inline;
function Align4(n: Integer): Integer; inline;
function RGB16(x, y, z: Byte): Word; inline;
function SwapRGB16(c: Word): Word; inline;

function DibCopy(src: TDib; l, t, r, b: Integer): TDib;
procedure DibHFlip(d: TDib);
procedure DibVFlip(d: TDib);
{ Restituisce una nuova DIB convertita (nil se non supportata). }
function DibConvertCopy(src: TDib; dstB: Integer): TDib;
{ Converte sul posto; False se fallisce. }
function DibConvert(var d: TDib; dstB: Integer): Boolean;
function DibRedim(var d: TDib; dstW, tileH, tileN: Integer): Boolean;

implementation

function DibAlign(w, b: Integer): Integer; inline;
begin
  Result := ((w * b + 31) shr 5) * 4;
end;

function Align4(n: Integer): Integer; inline;
begin
  Result := (n + 3) and not 3;
end;

function RGB16(x, y, z: Byte): Word; inline;
begin
  Result := Word(((x shr 3) shl 10) or ((y shr 3) shl 5) or (z shr 3));
end;

function SwapRGB16(c: Word): Word; inline;
var
  t: LongWord;
begin
  t := c and $7C1F;
  Result := Word((c and $83E0) or (t shl 10) or (t shr 10));
end;

{ ---------------------------------------------------------------- TDib }

constructor TDib.Create(aW, aH, aBpp: Integer);
var
  i: Integer;
begin
  inherited Create;
  W := aW; H := aH; Bpp := aBpp;
  Pitch := DibAlign(aW, aBpp);
  if aBpp > 8 then NClrs := 0 else NClrs := 1 shl aBpp;
  SetLength(Data, Pitch * aH);
  if Length(Data) > 0 then FillChar(Data[0], Length(Data), 0);
  FillChar(Pal, SizeOf(Pal), 0);
  for i := 0 to NClrs - 1 do
    Pal[i].R := i;            // come cldib: clr[ii] = ii<<16
end;

function TDib.Clone: TDib;
begin
  Result := TDib.Create(W, H, Bpp);
  Result.NClrs := NClrs;
  Result.Pal := Pal;
  if Length(Data) > 0 then Move(Data[0], Result.Data[0], Length(Data));
end;

function TDib.SizeImg: Integer; inline;
begin
  Result := Pitch * H;
end;

function TDib.Row(y: Integer): PByte; inline;
begin
  Result := @Data[y * Pitch];
end;

{ Pixel per bpp < 8, ordine bit big-endian (pixel 0 nei bit alti). }
function GetPx(d: TDib; x, y: Integer): Integer; inline;
var
  bit: Integer;
begin
  bit := x * d.Bpp;
  Result := (d.Data[y * d.Pitch + bit shr 3] shr (8 - d.Bpp - (bit and 7))) and ((1 shl d.Bpp) - 1);
end;

procedure SetPx(d: TDib; x, y, v: Integer); inline;
var
  bit, sh, m: Integer;
  p: PByte;
begin
  bit := x * d.Bpp;
  sh := 8 - d.Bpp - (bit and 7);
  m := ((1 shl d.Bpp) - 1) shl sh;
  p := @d.Data[y * d.Pitch + bit shr 3];
  p^ := (p^ and not m) or ((v shl sh) and m);
end;

function DibCopy(src: TDib; l, t, r, b: Integer): TDib;
var
  x0, x1, y0, y1, y, x, nb: Integer;
begin
  Result := TDib.Create(r - l, b - t, src.Bpp);
  if src.NClrs < Result.NClrs then
    Move(src.Pal, Result.Pal, src.NClrs * 4)
  else
    Move(src.Pal, Result.Pal, Result.NClrs * 4);
  if l > 0 then x0 := l else x0 := 0;
  if t > 0 then y0 := t else y0 := 0;
  if r < src.W then x1 := r else x1 := src.W;
  if b < src.H then y1 := b else y1 := src.H;
  if (x1 <= x0) or (y1 <= y0) then Exit;
  if src.Bpp >= 8 then
  begin
    nb := src.Bpp shr 3;
    for y := y0 to y1 - 1 do
      Move(src.Data[y * src.Pitch + x0 * nb],
           Result.Data[(y - t) * Result.Pitch + (x0 - l) * nb], (x1 - x0) * nb);
  end
  else
    for y := y0 to y1 - 1 do
      for x := x0 to x1 - 1 do
        SetPx(Result, x - l, y - t, GetPx(src, x, y));
end;

procedure DibHFlip(d: TDib);
var
  x, y, k, nb: Integer;
  p: PByte;
  tb: Byte;
begin
  if d.Bpp < 8 then Exit;
  nb := d.Bpp shr 3;
  for y := 0 to d.H - 1 do
  begin
    p := d.Row(y);
    for x := 0 to d.W div 2 - 1 do
      for k := 0 to nb - 1 do
      begin
        tb := p[x * nb + k];
        p[x * nb + k] := p[(d.W - 1 - x) * nb + k];
        p[(d.W - 1 - x) * nb + k] := tb;
      end;
  end;
end;

procedure DibVFlip(d: TDib);
var
  y: Integer;
  tmp: array of Byte;
begin
  SetLength(tmp, d.Pitch);
  for y := 0 to d.H div 2 - 1 do
  begin
    Move(d.Data[y * d.Pitch], tmp[0], d.Pitch);
    Move(d.Data[(d.H - 1 - y) * d.Pitch], d.Data[y * d.Pitch], d.Pitch);
    Move(tmp[0], d.Data[(d.H - 1 - y) * d.Pitch], d.Pitch);
  end;
end;

{ ---------------------------------------------------------- conversioni }

function BitUnpackCopy(src: TDib; dstB: Integer): TDib;
var
  x, y, n: Integer;
begin
  Result := TDib.Create(src.W, src.H, dstB);
  n := src.NClrs;
  if Result.NClrs < n then n := Result.NClrs;
  Move(src.Pal, Result.Pal, n * 4);
  for y := 0 to src.H - 1 do
    for x := 0 to src.W - 1 do
      if dstB = 8 then
        Result.Data[y * Result.Pitch + x] := GetPx(src, x, y)
      else
        SetPx(Result, x, y, GetPx(src, x, y));
end;

function TrueToTrue(src: TDib; dstB: Integer): TDib;
var
  x, y, sb, db: Integer;
  s, d: PByte;
  c: Word;
begin
  Result := TDib.Create(src.W, src.H, dstB);
  sb := src.Bpp shr 3; db := dstB shr 3;
  for y := 0 to src.H - 1 do
  begin
    s := src.Row(y); d := Result.Row(y);
    for x := 0 to src.W - 1 do
    begin
      if sb = 2 then
      begin
        c := s[0] or (s[1] shl 8);
        if db = 2 then
        begin
          d[0] := s[0]; d[1] := s[1];
        end
        else
        begin
          d[2] := ((c shr 10) and 31) * 255 div 31;
          d[1] := ((c shr 5) and 31) * 255 div 31;
          d[0] := (c and 31) * 255 div 31;
        end;
      end
      else if db = 2 then
      begin
        c := RGB16(s[2], s[1], s[0]);
        d[0] := c and $FF; d[1] := c shr 8;
      end
      else
      begin
        d[0] := s[0]; d[1] := s[1]; d[2] := s[2];
        if (db = 4) and (sb = 4) then d[3] := s[3];
      end;
      Inc(s, sb); Inc(d, db);
    end;
  end;
end;

function EightToTrue(src: TDib; dstB: Integer): TDib;
var
  x, y, db: Integer;
  d: PByte;
  q: TRGBQuad;
  c: Word;
begin
  Result := TDib.Create(src.W, src.H, dstB);
  db := dstB shr 3;
  for y := 0 to src.H - 1 do
  begin
    d := Result.Row(y);
    for x := 0 to src.W - 1 do
    begin
      q := src.Pal[src.Data[y * src.Pitch + x]];
      if db = 2 then
      begin
        c := RGB16(q.R, q.G, q.B);
        d[0] := c and $FF; d[1] := c shr 8;
      end
      else
      begin
        d[0] := q.B; d[1] := q.G; d[2] := q.R;
      end;
      Inc(d, db);
    end;
  end;
end;

{ ------------------------------------------------- quantizzatore di Wu }

type
  TBox = record
    r0, r1, g0, g1, b0, b1, vol: Integer;
  end;
  PBox = ^TBox;

const
  CUBE_N = 33 * 33 * 33;
  DIR_R = 2; DIR_G = 1; DIR_B = 0;

var
  wt, mr, mg, mb: array of Int64;
  gm2: array of Single;

function Idx(r, g, b: Integer): Integer; inline;
begin
  Result := r * 1089 + g * 33 + b;
end;

function Vol(const c: TBox; const m: array of Int64): Int64;
begin
  Result := m[Idx(c.r1, c.g1, c.b1)] - m[Idx(c.r1, c.g1, c.b0)]
          - m[Idx(c.r1, c.g0, c.b1)] + m[Idx(c.r1, c.g0, c.b0)]
          - m[Idx(c.r0, c.g1, c.b1)] + m[Idx(c.r0, c.g1, c.b0)]
          + m[Idx(c.r0, c.g0, c.b1)] - m[Idx(c.r0, c.g0, c.b0)];
end;

function Bottom(const c: TBox; dir: Integer; const m: array of Int64): Int64;
begin
  case dir of
    DIR_R: Result := -m[Idx(c.r0, c.g1, c.b1)] + m[Idx(c.r0, c.g1, c.b0)]
                     + m[Idx(c.r0, c.g0, c.b1)] - m[Idx(c.r0, c.g0, c.b0)];
    DIR_G: Result := -m[Idx(c.r1, c.g0, c.b1)] + m[Idx(c.r1, c.g0, c.b0)]
                     + m[Idx(c.r0, c.g0, c.b1)] - m[Idx(c.r0, c.g0, c.b0)];
  else     Result := -m[Idx(c.r1, c.g1, c.b0)] + m[Idx(c.r1, c.g0, c.b0)]
                     + m[Idx(c.r0, c.g1, c.b0)] - m[Idx(c.r0, c.g0, c.b0)];
  end;
end;

function Top(const c: TBox; dir, pos: Integer; const m: array of Int64): Int64;
begin
  case dir of
    DIR_R: Result := m[Idx(pos, c.g1, c.b1)] - m[Idx(pos, c.g1, c.b0)]
                   - m[Idx(pos, c.g0, c.b1)] + m[Idx(pos, c.g0, c.b0)];
    DIR_G: Result := m[Idx(c.r1, pos, c.b1)] - m[Idx(c.r1, pos, c.b0)]
                   - m[Idx(c.r0, pos, c.b1)] + m[Idx(c.r0, pos, c.b0)];
  else     Result := m[Idx(c.r1, c.g1, pos)] - m[Idx(c.r1, c.g0, pos)]
                   - m[Idx(c.r0, c.g1, pos)] + m[Idx(c.r0, c.g0, pos)];
  end;
end;

{ Somma di quadrati in precisione Single, passo per passo come in C. }
function SqSum(a, b, c: Int64): Single; inline;
var
  fa, fb, fc, s: Single;
begin
  fa := a; fb := b; fc := c;
  s := fa * fa;
  fa := fb * fb; s := s + fa;
  fa := fc * fc; s := s + fa;
  Result := s;
end;

function Var_(const c: TBox): Single;
var
  xx, t, fw: Single;
begin
  xx := gm2[Idx(c.r1, c.g1, c.b1)];
  xx := xx - gm2[Idx(c.r1, c.g1, c.b0)];
  xx := xx - gm2[Idx(c.r1, c.g0, c.b1)];
  xx := xx + gm2[Idx(c.r1, c.g0, c.b0)];
  xx := xx - gm2[Idx(c.r0, c.g1, c.b1)];
  xx := xx + gm2[Idx(c.r0, c.g1, c.b0)];
  xx := xx + gm2[Idx(c.r0, c.g0, c.b1)];
  xx := xx - gm2[Idx(c.r0, c.g0, c.b0)];
  t := SqSum(Vol(c, mr), Vol(c, mg), Vol(c, mb));
  fw := Vol(c, wt);
  t := t / fw;
  Result := xx - t;
end;

function Maximize(const c: TBox; dir, first, last: Integer; out cut: Integer;
  wr, wg, wb, ww: Int64): Single;
var
  i: Integer;
  br, bg, bb, bw, hr, hg, hb, hw: Int64;
  temp, mx, t, fw: Single;
begin
  mx := 0;
  br := Bottom(c, dir, mr); bg := Bottom(c, dir, mg);
  bb := Bottom(c, dir, mb); bw := Bottom(c, dir, wt);
  cut := -1;
  for i := first to last - 1 do
  begin
    hr := br + Top(c, dir, i, mr);
    hg := bg + Top(c, dir, i, mg);
    hb := bb + Top(c, dir, i, mb);
    hw := bw + Top(c, dir, i, wt);
    if hw = 0 then Continue;
    fw := hw;
    temp := SqSum(hr, hg, hb) / fw;
    hr := wr - hr; hg := wg - hg; hb := wb - hb; hw := ww - hw;
    if hw = 0 then Continue;
    fw := hw;
    t := SqSum(hr, hg, hb) / fw;
    temp := temp + t;
    if temp > mx then
    begin
      mx := temp; cut := i;
    end;
  end;
  Result := mx;
end;

function Cut(var s1, s2: TBox): Boolean;
var
  dir, cutr, cutg, cutb: Integer;
  wr, wg, wb, ww: Int64;
  maxr, maxg, maxb: Single;
begin
  wr := Vol(s1, mr); wg := Vol(s1, mg); wb := Vol(s1, mb); ww := Vol(s1, wt);
  maxr := Maximize(s1, DIR_R, s1.r0 + 1, s1.r1, cutr, wr, wg, wb, ww);
  maxg := Maximize(s1, DIR_G, s1.g0 + 1, s1.g1, cutg, wr, wg, wb, ww);
  maxb := Maximize(s1, DIR_B, s1.b0 + 1, s1.b1, cutb, wr, wg, wb, ww);
  if (maxr >= maxg) and (maxr >= maxb) then
  begin
    dir := DIR_R;
    if cutr < 0 then Exit(False);
  end
  else if (maxg >= maxr) and (maxg >= maxb) then
    dir := DIR_G
  else
    dir := DIR_B;
  s2.r1 := s1.r1; s2.g1 := s1.g1; s2.b1 := s1.b1;
  case dir of
    DIR_R: begin s1.r1 := cutr; s2.r0 := cutr; s2.g0 := s1.g0; s2.b0 := s1.b0; end;
    DIR_G: begin s1.g1 := cutg; s2.g0 := cutg; s2.r0 := s1.r0; s2.b0 := s1.b0; end;
  else     begin s1.b1 := cutb; s2.b0 := cutb; s2.r0 := s1.r0; s2.g0 := s1.g0; end;
  end;
  s1.vol := (s1.r1 - s1.r0) * (s1.g1 - s1.g0) * (s1.b1 - s1.b0);
  s2.vol := (s2.r1 - s2.r0) * (s2.g1 - s2.g0) * (s2.b1 - s2.b0);
  Result := True;
end;

{ src: DIB a 24 bpp. }
function WuQuantize(src: TDib; palSize: Integer): TDib;
var
  qadd: array of Word;
  tag: array of Byte;
  cube: array[0..255] of TBox;
  vv: array[0..255] of Single;
  x, y, i, j, ii, nxt, r, g, b, ind1, ind2: Integer;
  p: PByte;
  line, line_r, line_g, line_b: Int64;
  area, area_r, area_g, area_b: array[0..32] of Int64;
  line2, temp, f: Single;
  area2: array[0..32] of Single;
  weight: Int64;
begin
  SetLength(wt, CUBE_N); SetLength(mr, CUBE_N); SetLength(mg, CUBE_N);
  SetLength(mb, CUBE_N); SetLength(gm2, CUBE_N);
  FillChar(wt[0], CUBE_N * 8, 0); FillChar(mr[0], CUBE_N * 8, 0);
  FillChar(mg[0], CUBE_N * 8, 0); FillChar(mb[0], CUBE_N * 8, 0);
  FillChar(gm2[0], CUBE_N * 4, 0);
  SetLength(qadd, src.W * src.H);
  // Hist3D
  for y := 0 to src.H - 1 do
  begin
    p := src.Row(y);
    for x := 0 to src.W - 1 do
    begin
      r := p[2]; g := p[1]; b := p[0];
      ii := Idx(r div 8 + 1, g div 8 + 1, b div 8 + 1);
      qadd[y * src.W + x] := ii;
      Inc(wt[ii]); Inc(mr[ii], r); Inc(mg[ii], g); Inc(mb[ii], b);
      f := r * r + g * g + b * b;
      gm2[ii] := gm2[ii] + f;
      Inc(p, 3);
    end;
  end;
  // M3D
  for r := 1 to 32 do
  begin
    for i := 0 to 32 do
    begin
      area2[i] := 0; area[i] := 0; area_r[i] := 0; area_g[i] := 0; area_b[i] := 0;
    end;
    for g := 1 to 32 do
    begin
      line2 := 0; line := 0; line_r := 0; line_g := 0; line_b := 0;
      for b := 1 to 32 do
      begin
        ind1 := Idx(r, g, b);
        line := line + wt[ind1];
        line_r := line_r + mr[ind1];
        line_g := line_g + mg[ind1];
        line_b := line_b + mb[ind1];
        line2 := line2 + gm2[ind1];
        area[b] := area[b] + line;
        area_r[b] := area_r[b] + line_r;
        area_g[b] := area_g[b] + line_g;
        area_b[b] := area_b[b] + line_b;
        area2[b] := area2[b] + line2;
        ind2 := ind1 - 1089;
        wt[ind1] := wt[ind2] + area[b];
        mr[ind1] := mr[ind2] + area_r[b];
        mg[ind1] := mg[ind2] + area_g[b];
        mb[ind1] := mb[ind2] + area_b[b];
        gm2[ind1] := gm2[ind2] + area2[b];
      end;
    end;
  end;
  // partizione
  FillChar(cube, SizeOf(cube), 0);
  cube[0].r1 := 32; cube[0].g1 := 32; cube[0].b1 := 32;
  nxt := 0;
  i := 1;
  while i < palSize do
  begin
    if Cut(cube[nxt], cube[i]) then
    begin
      if cube[nxt].vol > 1 then vv[nxt] := Var_(cube[nxt]) else vv[nxt] := 0;
      if cube[i].vol > 1 then vv[i] := Var_(cube[i]) else vv[i] := 0;
    end
    else
    begin
      vv[nxt] := 0;
      Dec(i);
    end;
    nxt := 0; temp := vv[0];
    for j := 1 to i do
      if vv[j] > temp then
      begin
        temp := vv[j]; nxt := j;
      end;
    if temp <= 0 then
    begin
      palSize := i + 1;
      Break;
    end;
    Inc(i);
  end;
  Result := TDib.Create(src.W, src.H, 8);
  FillChar(Result.Pal, SizeOf(Result.Pal), 0);
  SetLength(tag, CUBE_N);
  for i := 0 to palSize - 1 do
  begin
    for r := cube[i].r0 + 1 to cube[i].r1 do
      for g := cube[i].g0 + 1 to cube[i].g1 do
        for b := cube[i].b0 + 1 to cube[i].b1 do
          tag[Idx(r, g, b)] := i;
    weight := Vol(cube[i], wt);
    if weight <> 0 then
    begin
      Result.Pal[i].R := Byte(Vol(cube[i], mr) div weight);
      Result.Pal[i].G := Byte(Vol(cube[i], mg) div weight);
      Result.Pal[i].B := Byte(Vol(cube[i], mb) div weight);
    end;
  end;
  for y := 0 to src.H - 1 do
    for x := 0 to src.W - 1 do
      Result.Data[y * Result.Pitch + x] := tag[qadd[y * src.W + x]];
  SetLength(wt, 0); SetLength(mr, 0); SetLength(mg, 0); SetLength(mb, 0);
  SetLength(gm2, 0);
end;

function TrueTo8(src: TDib; nclrs: Integer): TDib;
var
  s24: TDib;
begin
  if src.Bpp <> 24 then
  begin
    s24 := TrueToTrue(src, 24);
    Result := WuQuantize(s24, nclrs);
    s24.Free;
  end
  else
    Result := WuQuantize(src, nclrs);
end;

function DibConvertCopy(src: TDib; dstB: Integer): TDib;
var
  tmp: TDib;
begin
  Result := nil;
  if not (dstB in [1, 2, 4, 8, 16, 24, 32]) then Exit;
  if src.Bpp <= 8 then
  begin
    if dstB <= 8 then
    begin
      if dstB >= src.Bpp then Result := BitUnpackCopy(src, dstB);
    end
    else if src.Bpp < 8 then
    begin
      tmp := BitUnpackCopy(src, 8);
      Result := EightToTrue(tmp, dstB);
      tmp.Free;
    end
    else
      Result := EightToTrue(src, dstB);
  end
  else if dstB <= 8 then
  begin
    if dstB = 8 then Result := TrueTo8(src, 256);
  end
  else
    Result := TrueToTrue(src, dstB);
end;

function DibConvert(var d: TDib; dstB: Integer): Boolean;
var
  n: TDib;
begin
  if d.Bpp = dstB then Exit(True);
  n := DibConvertCopy(d, dstB);
  if n = nil then Exit(False);
  d.Free;
  d := n;
  Result := True;
end;

{ ------------------------------------------------------------ redim }

function DibRedim(var d: TDib; dstW, tileH, tileN: Integer): Boolean;
var
  srcR, dstR, srcH, dstH, ii, jj, tileW, srcU, srcV, dstU, dstV, n: Integer;
  src, dst: array of Byte;
  nd: TDib;
begin
  if d.W = dstW then Exit(True);
  if (dstW * d.Bpp) and 7 <> 0 then Exit(False);
  srcR := d.W * d.Bpp shr 3; dstR := dstW * d.Bpp shr 3;
  srcH := d.H;
  if srcH < tileH then Exit(False);
  SetLength(src, srcR * srcH);
  for ii := 0 to srcH - 1 do
    Move(d.Data[ii * d.Pitch], src[ii * srcR], srcR);
  if srcR > dstR then
  begin
    tileW := dstR;
    srcU := srcR div tileW; srcV := srcH div tileH;
    if (tileN <= 0) or (tileN > srcU * srcV) then tileN := srcU * srcV;
    dstH := tileN * tileH;
    SetLength(dst, tileN * tileW * tileH);
    n := 0;
    for ii := 0 to tileN - 1 do
      for jj := 0 to tileH - 1 do
      begin
        Move(src[(ii div srcU) * srcR * tileH + (ii mod srcU) * tileW + jj * srcR], dst[n], tileW);
        Inc(n, tileW);
      end;
  end
  else
  begin
    tileW := srcR;
    if (tileN <= 0) or (tileN * tileH > srcH) then tileN := srcH div tileH;
    dstU := dstR div tileW; dstV := (tileN + dstU - 1) div dstU;
    dstH := dstV * tileH;
    SetLength(dst, dstR * dstH);
    FillChar(dst[0], Length(dst), 0);
    n := 0;
    for ii := 0 to tileN - 1 do
      for jj := 0 to tileH - 1 do
      begin
        Move(src[n], dst[(ii div dstU) * dstR * tileH + (ii mod dstU) * tileW + jj * dstR], tileW);
        Inc(n, tileW);
      end;
  end;
  nd := TDib.Create(dstW, dstH, d.Bpp);
  // ripadding come in cldib: copia dstP byte per riga
  for ii := 0 to dstH - 1 do
  begin
    n := nd.Pitch;
    if ii * dstR + n > Length(dst) then n := Length(dst) - ii * dstR;
    if n > 0 then Move(dst[ii * dstR], nd.Data[ii * nd.Pitch], n);
  end;
  nd.NClrs := d.NClrs;
  nd.Pal := d.Pal;
  d.Free;
  d := nd;
  Result := True;
end;

end.
