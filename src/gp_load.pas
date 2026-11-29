{ img2fpc - loader BMP e PNG (senza FreeImage).
  Riproduce il risultato di FreeImage + fi2dib di grit: DIB top-down,
  palette con le voci del file e il resto a zero. }
unit gp_load;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

uses
  gp_dib;

function LoadImage(const fname: string; out err: string): TDib;

implementation

uses
  SysUtils, Classes, zbase, paszlib;

function RdU16(const b: array of Byte; o: Integer): LongWord; inline;
begin
  Result := b[o] or (b[o + 1] shl 8);
end;

function RdU32(const b: array of Byte; o: Integer): LongWord; inline;
begin
  Result := b[o] or (b[o + 1] shl 8) or (b[o + 2] shl 16) or (LongWord(b[o + 3]) shl 24);
end;

function RdBE32(const b: array of Byte; o: Integer): LongWord; inline;
begin
  Result := (LongWord(b[o]) shl 24) or (b[o + 1] shl 16) or (b[o + 2] shl 8) or b[o + 3];
end;

function ReadFileBytes(const fname: string; out buf: TBytes): Boolean;
var
  fs: TFileStream;
begin
  Result := False;
  try
    fs := TFileStream.Create(fname, fmOpenRead or fmShareDenyNone);
    try
      SetLength(buf, fs.Size);
      if fs.Size > 0 then fs.ReadBuffer(buf[0], fs.Size);
      Result := True;
    finally
      fs.Free;
    end;
  except
    Result := False;
  end;
end;

{ --------------------------------------------------------------- BMP }

function MaskShift(m: LongWord; out bits: Integer): Integer;
begin
  Result := 0; bits := 0;
  if m = 0 then Exit;
  while (m and 1) = 0 do begin m := m shr 1; Inc(Result); end;
  while (m and 1) = 1 do begin m := m shr 1; Inc(bits); end;
end;

function Expand(v: LongWord; bits: Integer): Byte;
begin
  if bits = 0 then Exit(0);
  if bits >= 8 then Exit(Byte(v shr (bits - 8)));
  Result := Byte(v * 255 div ((1 shl bits) - 1));
end;

procedure DecodeRLE(const buf: TBytes; ofs: Integer; d: TDib; bottomUp, rle4: Boolean);
var
  x, y, n, i, c, yy: Integer;
  p: Integer;

  procedure Put(v: Integer);
  begin
    if (x < d.W) and (y < d.H) then
    begin
      if bottomUp then yy := d.H - 1 - y else yy := y;
      if rle4 then
      begin
        if x and 1 = 0 then
          d.Data[yy * d.Pitch + x shr 1] := (d.Data[yy * d.Pitch + x shr 1] and $0F) or (v shl 4)
        else
          d.Data[yy * d.Pitch + x shr 1] := (d.Data[yy * d.Pitch + x shr 1] and $F0) or (v and $0F);
      end
      else
        d.Data[yy * d.Pitch + x] := v;
    end;
    Inc(x);
  end;

begin
  x := 0; y := 0; p := ofs;
  while p + 1 < Length(buf) do
  begin
    n := buf[p]; c := buf[p + 1]; Inc(p, 2);
    if n > 0 then
    begin
      for i := 0 to n - 1 do
        if rle4 then
        begin
          if i and 1 = 0 then Put(c shr 4) else Put(c and 15);
        end
        else
          Put(c);
    end
    else
      case c of
        0: begin x := 0; Inc(y); end;
        1: Break;
        2: begin
             if p + 1 >= Length(buf) then Break;
             Inc(x, buf[p]); Inc(y, buf[p + 1]); Inc(p, 2);
           end;
      else
        for i := 0 to c - 1 do
        begin
          if rle4 then
          begin
            if i and 1 = 0 then Put(buf[p + i shr 1] shr 4) else Put(buf[p + i shr 1] and 15);
          end
          else
            Put(buf[p + i]);
        end;
        if rle4 then n := (c + 1) shr 1 else n := c;
        Inc(p, (n + 1) and not 1);
      end;
  end;
end;

function LoadBMP(const buf: TBytes; out err: string): TDib;
var
  offBits, hsize, w, h, bpp, compr, clrUsed, palOfs, palEnt, ncol, i, y, x: Integer;
  srcPitch, sy: Integer;
  bottomUp, core: Boolean;
  rm, gm, bm, rs, gs, bs, rb, gb, bb: LongWord;
  rsI, gsI, bsI, rbI, gbI, bbI: Integer;
  v: LongWord;
  s, d: PByte;
begin
  Result := nil;
  err := 'BMP non valido';
  if Length(buf) < 26 then Exit;
  offBits := RdU32(buf, 10);
  hsize := RdU32(buf, 14);
  core := hsize = 12;
  if core then
  begin
    w := RdU16(buf, 18); h := SmallInt(RdU16(buf, 20)); bpp := RdU16(buf, 24);
    compr := 0; clrUsed := 0; palEnt := 3;
  end
  else
  begin
    if Length(buf) < 54 then Exit;
    w := LongInt(RdU32(buf, 18)); h := LongInt(RdU32(buf, 22));
    bpp := RdU16(buf, 28); compr := RdU32(buf, 30); clrUsed := RdU32(buf, 46);
    palEnt := 4;
  end;
  bottomUp := h > 0;
  if h < 0 then h := -h;
  if (w <= 0) or (h <= 0) then Exit;
  if not (bpp in [1, 4, 8, 16, 24, 32]) then
  begin
    err := Format('BMP a %d bpp non supportato', [bpp]); Exit;
  end;
  palOfs := 14 + hsize;
  // maschere
  rm := 0; gm := 0; bm := 0;
  if bpp = 16 then begin rm := $7C00; gm := $03E0; bm := $001F; end
  else if bpp = 32 then begin rm := $FF0000; gm := $FF00; bm := $FF; end;
  if compr = 3 then
  begin
    if hsize >= 52 then
    begin
      rm := RdU32(buf, 54); gm := RdU32(buf, 58); bm := RdU32(buf, 62);
    end
    else
    begin
      rm := RdU32(buf, palOfs); gm := RdU32(buf, palOfs + 4); bm := RdU32(buf, palOfs + 8);
      Inc(palOfs, 12);
    end;
  end
  else if not (compr in [0, 1, 2]) then
  begin
    err := 'compressione BMP non supportata'; Exit;
  end;
  // a 16 bpp FreeImage tiene i dati grezzi (RGB555 o RGB565)
  Result := TDib.Create(w, h, bpp);
  FillChar(Result.Pal, SizeOf(Result.Pal), 0);
  if bpp <= 8 then
  begin
    if clrUsed = 0 then ncol := 1 shl bpp else ncol := clrUsed;
    if ncol > 1 shl bpp then ncol := 1 shl bpp;
    // voci oltre clrUsed: rampa di grigi di FreeImage_Allocate
    for i := ncol to (1 shl bpp) - 1 do
    begin
      v := i * 255 div ((1 shl bpp) - 1);
      Result.Pal[i].R := v; Result.Pal[i].G := v; Result.Pal[i].B := v;
    end;
    for i := 0 to ncol - 1 do
      if palOfs + i * palEnt + 2 < Length(buf) then
      begin
        Result.Pal[i].B := buf[palOfs + i * palEnt];
        Result.Pal[i].G := buf[palOfs + i * palEnt + 1];
        Result.Pal[i].R := buf[palOfs + i * palEnt + 2];
        if palEnt = 4 then Result.Pal[i].A := buf[palOfs + i * palEnt + 3];
      end;
  end;
  if compr in [1, 2] then
  begin
    DecodeRLE(buf, offBits, Result, bottomUp, compr = 2);
    err := ''; Exit;
  end;
  srcPitch := DibAlign(w, bpp);
  if offBits + srcPitch * h > Length(buf) then
  begin
    FreeAndNil(Result); err := 'BMP troncato'; Exit;
  end;
  rsI := MaskShift(rm, rbI); gsI := MaskShift(gm, gbI); bsI := MaskShift(bm, bbI);
  for y := 0 to h - 1 do
  begin
    if bottomUp then sy := h - 1 - y else sy := y;
    s := @buf[offBits + sy * srcPitch];
    d := Result.Row(y);
    if (bpp = 32) and ((rm <> $FF0000) or (gm <> $FF00) or (bm <> $FF)) then
      for x := 0 to w - 1 do
      begin
        v := RdU32(buf, offBits + sy * srcPitch + x * 4);
        d[x * 4 + 2] := Expand((v and rm) shr rsI, rbI);
        d[x * 4 + 1] := Expand((v and gm) shr gsI, gbI);
        d[x * 4 + 0] := Expand((v and bm) shr bsI, bbI);
      end
    else
      Move(s^, d^, srcPitch);
  end;
  err := '';
end;

{ --------------------------------------------------------------- PNG }

function Paeth(a, b, c: Integer): Integer; inline;
var
  p, pa, pb, pc: Integer;
begin
  p := a + b - c;
  pa := Abs(p - a); pb := Abs(p - b); pc := Abs(p - c);
  if (pa <= pb) and (pa <= pc) then Result := a
  else if pb <= pc then Result := b
  else Result := c;
end;

const
  ADAM_SX: array[0..6] of Integer = (0, 4, 0, 2, 0, 1, 0);
  ADAM_SY: array[0..6] of Integer = (0, 0, 4, 0, 2, 0, 1);
  ADAM_DX: array[0..6] of Integer = (8, 8, 4, 4, 2, 2, 1);
  ADAM_DY: array[0..6] of Integer = (8, 8, 8, 4, 4, 2, 2);

procedure AdamDims(pass, w, h: Integer; out pw, ph: Integer);
begin
  if w > ADAM_SX[pass] then pw := (w - ADAM_SX[pass] + ADAM_DX[pass] - 1) div ADAM_DX[pass] else pw := 0;
  if h > ADAM_SY[pass] then ph := (h - ADAM_SY[pass] + ADAM_DY[pass] - 1) div ADAM_DY[pass] else ph := 0;
end;

{ De-filtraggio PNG sul posto di hh righe da rb byte (+1 di tipo filtro), da ofs. }
procedure DefilterRows(var raw: TBytes; ofs, rb, hh, bppB: Integer);
var
  x, y, a, b, c: Integer;
  cur, prv: PByte;
  zero: TBytes;
begin
  SetLength(zero, rb + 1);
  FillChar(zero[0], rb + 1, 0);
  for y := 0 to hh - 1 do
  begin
    cur := @raw[ofs + y * (rb + 1) + 1];
    if y > 0 then prv := @raw[ofs + (y - 1) * (rb + 1) + 1] else prv := @zero[0];
    for x := 0 to rb - 1 do
    begin
      if x >= bppB then a := cur[x - bppB] else a := 0;
      b := prv[x];
      if x >= bppB then c := prv[x - bppB] else c := 0;
      case raw[ofs + y * (rb + 1)] of
        1: cur[x] := Byte(cur[x] + a);
        2: cur[x] := Byte(cur[x] + b);
        3: cur[x] := Byte(cur[x] + (a + b) shr 1);
        4: cur[x] := Byte(cur[x] + Paeth(a, b, c));
      end;
    end;
  end;
end;

function LoadPNG(const buf: TBytes; out err: string): TDib;
var
  p, len, w, h, depth, ctype, interlace, i, x, y, bpp, chans, rowB, bppB, ncol: Integer;
  ctypeS: string;
  idat, raw: TBytes;
  idatLen: Integer;
  plte: array[0..255] of TRGBQuad;
  rawLen: LongWord;
  ft, a, b, c: Integer;
  cur, prv, d: PByte;
  prevRow: TBytes;
  v: Integer;
  hasTrns: Boolean;
  ilc: TBytes;
  pass, pw, ph, prb, o, px, py, sb, db, total: Integer;
begin
  Result := nil;
  hasTrns := False;
  err := 'PNG non valido';
  if (Length(buf) < 33) or (buf[1] <> Ord('P')) or (buf[2] <> Ord('N')) then Exit;
  p := 8; w := 0; h := 0; depth := 0; ctype := 0; interlace := 0; ncol := 0;
  idatLen := 0; SetLength(idat, 0);
  FillChar(plte, SizeOf(plte), 0);
  while p + 8 <= Length(buf) do
  begin
    len := RdBE32(buf, p);
    SetString(ctypeS, PAnsiChar(@buf[p + 4]), 4);
    if p + 12 + len > Length(buf) then Break;
    if ctypeS = 'IHDR' then
    begin
      w := RdBE32(buf, p + 8); h := RdBE32(buf, p + 12);
      depth := buf[p + 16]; ctype := buf[p + 17]; interlace := buf[p + 20];
    end
    else if ctypeS = 'PLTE' then
    begin
      ncol := len div 3;
      if ncol > 256 then ncol := 256;
      for i := 0 to ncol - 1 do
      begin
        plte[i].R := buf[p + 8 + i * 3];
        plte[i].G := buf[p + 9 + i * 3];
        plte[i].B := buf[p + 10 + i * 3];
      end;
    end
    else if ctypeS = 'IDAT' then
    begin
      if idatLen + len > Length(idat) then SetLength(idat, (idatLen + len) * 2);
      if len > 0 then Move(buf[p + 8], idat[idatLen], len);
      Inc(idatLen, len);
    end
    else if ctypeS = 'tRNS' then
      hasTrns := True
    else if ctypeS = 'IEND' then
      Break;
    Inc(p, 12 + len);
  end;
  if (w <= 0) or (h <= 0) or (idatLen = 0) then Exit;
  case ctype of
    0: chans := 1;
    2: chans := 3;
    3: chans := 1;
    4: chans := 2;
    6: chans := 4;
  else
    Exit;
  end;
  bpp := chans * depth;                 // bit per pixel nel file
  rowB := (w * bpp + 7) div 8;
  bppB := (bpp + 7) div 8;
  if interlace = 0 then
  begin
    rawLen := (rowB + 1) * h;
    SetLength(raw, rawLen);
    if uncompress(PChar(@raw[0]), rawLen, PChar(@idat[0]), idatLen) <> Z_OK then
    begin
      err := 'PNG: errore di decompressione'; Exit;
    end;
    DefilterRows(raw, 0, rowB, h, bppB);
  end
  else
  begin
    // Adam7: 7 sottoimmagini, de-filtrate una per una e poi ricomposte
    total := 0;
    for pass := 0 to 6 do
    begin
      AdamDims(pass, w, h, pw, ph);
      if (pw > 0) and (ph > 0) then Inc(total, ((pw * bpp + 7) div 8 + 1) * ph);
    end;
    SetLength(ilc, total + 1);
    rawLen := total;
    if (total = 0) or (uncompress(PChar(@ilc[0]), rawLen, PChar(@idat[0]), idatLen) <> Z_OK) then
    begin
      err := 'PNG: errore di decompressione'; Exit;
    end;
    SetLength(raw, (rowB + 1) * h);
    FillChar(raw[0], Length(raw), 0);
    o := 0;
    for pass := 0 to 6 do
    begin
      AdamDims(pass, w, h, pw, ph);
      if (pw = 0) or (ph = 0) then Continue;
      prb := (pw * bpp + 7) div 8;
      DefilterRows(ilc, o, prb, ph, bppB);
      for py := 0 to ph - 1 do
      begin
        cur := @ilc[o + py * (prb + 1) + 1];
        d := @raw[(ADAM_SY[pass] + py * ADAM_DY[pass]) * (rowB + 1) + 1];
        for px := 0 to pw - 1 do
        begin
          x := ADAM_SX[pass] + px * ADAM_DX[pass];
          if bpp >= 8 then
            Move(cur[px * bppB], d[x * bppB], bppB)
          else
          begin
            sb := px * bpp; db := x * bpp;
            v := (cur[sb shr 3] shr (8 - bpp - (sb and 7))) and ((1 shl bpp) - 1);
            d[db shr 3] := d[db shr 3] or (v shl (8 - bpp - (db and 7)));
          end;
        end;
      end;
      Inc(o, (prb + 1) * ph);
    end;
  end;
  // conversione nel formato FreeImage
  if (ctype = 3) or ((ctype = 0) and (depth <= 8)) then
  begin
    if (depth = 2) or ((ctype = 3) and hasTrns and (depth < 8)) then
    begin
      // FreeImage: 2 bit, o palettizzata con tRNS sotto 8 bit -> espansa a 8 bpp
      Result := TDib.Create(w, h, 8);
      for y := 0 to h - 1 do
        for x := 0 to w - 1 do
        begin
          v := (raw[y * (rowB + 1) + 1 + (x * depth) shr 3] shr (8 - depth - (x * depth) and 7)) and ((1 shl depth) - 1);
          // grigio a 2 bit: FreeImage espande i valori a 8 bit (0,85,170,255)
          if ctype = 0 then v := v * 85;
          Result.Data[y * Result.Pitch + x] := v;
        end;
    end
    else
    begin
      Result := TDib.Create(w, h, depth);
      FillChar(Result.Pal, SizeOf(Result.Pal), 0);
      for y := 0 to h - 1 do
        Move(raw[y * (rowB + 1) + 1], Result.Data[y * Result.Pitch], rowB);
    end;
    if ctype = 3 then
    begin
      // voci oltre PLTE: rampa di grigi di FreeImage_Allocate
      for i := ncol to (1 shl Result.Bpp) - 1 do
      begin
        v := i * 255 div ((1 shl Result.Bpp) - 1);
        Result.Pal[i].R := v; Result.Pal[i].G := v; Result.Pal[i].B := v; Result.Pal[i].A := 0;
      end;
      Move(plte, Result.Pal, ncol * 4);
    end
    else
      for i := 0 to (1 shl depth) - 1 do
      begin
        v := i * 255 div ((1 shl depth) - 1);
        Result.Pal[i].R := v; Result.Pal[i].G := v; Result.Pal[i].B := v;
      end;
    if (depth = 2) and (ctype = 0) then
      for i := 0 to 255 do
      begin
        v := i;
        Result.Pal[i].R := v; Result.Pal[i].G := v; Result.Pal[i].B := v;
      end;
  end
  else
  begin
    // truecolor: 24 bpp (RGB) o 32 bpp (con alfa), ordine BGR(A)
    if (ctype = 4) or (ctype = 6) then Result := TDib.Create(w, h, 32)
    else Result := TDib.Create(w, h, 24);
    for y := 0 to h - 1 do
    begin
      cur := @raw[y * (rowB + 1) + 1];
      d := Result.Row(y);
      for x := 0 to w - 1 do
      begin
        if depth = 16 then
        begin
          // si tiene il byte alto di ogni canale
          case ctype of
            0: begin d[0] := cur[0]; d[1] := cur[0]; d[2] := cur[0]; Inc(cur, 2); end;
            2: begin d[2] := cur[0]; d[1] := cur[2]; d[0] := cur[4]; Inc(cur, 6); end;
            4: begin d[0] := cur[0]; d[1] := cur[0]; d[2] := cur[0]; d[3] := cur[2]; Inc(cur, 4); end;
            6: begin d[2] := cur[0]; d[1] := cur[2]; d[0] := cur[4]; d[3] := cur[6]; Inc(cur, 8); end;
          end;
        end
        else
          case ctype of
            2: begin d[2] := cur[0]; d[1] := cur[1]; d[0] := cur[2]; Inc(cur, 3); end;
            4: begin d[0] := cur[0]; d[1] := cur[0]; d[2] := cur[0]; d[3] := cur[1]; Inc(cur, 2); end;
            6: begin d[2] := cur[0]; d[1] := cur[1]; d[0] := cur[2]; d[3] := cur[3]; Inc(cur, 4); end;
          end;
        Inc(d, Result.Bpp shr 3);
      end;
    end;
  end;
  err := '';
end;

function LoadImage(const fname: string; out err: string): TDib;
var
  buf: TBytes;
begin
  Result := nil;
  if not ReadFileBytes(fname, buf) then
  begin
    err := 'impossibile leggere ' + fname; Exit;
  end;
  if (Length(buf) >= 8) and (buf[0] = $89) and (buf[1] = Ord('P')) then
    Result := LoadPNG(buf, err)
  else if (Length(buf) >= 2) and (buf[0] = Ord('B')) and (buf[1] = Ord('M')) then
    Result := LoadBMP(buf, err)
  else
    err := 'formato non supportato (solo BMP e PNG): ' + fname;
end;

end.
