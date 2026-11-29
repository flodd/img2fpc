{ img2fpc - compressione GBA/NDS: LZ77 (0x10, VRAM-safe) e RLE (0x30).
  Porting fedele di cprs_lz.cpp / cprs_rle.cpp di grit. }
unit gp_cprs;

{$mode objfpc}{$H+}{$R-}{$Q-}

interface

type
  TBytes = array of Byte;

{ Restituiscono il buffer compresso (dimensione ALIGN4, header incluso). }
function Lz77Compress(const src: TBytes; srcS: Integer): TBytes;
function RleCompress(const src: TBytes; srcS: Integer): TBytes;

implementation

const
  RING_MAX = 4096;
  FRAME_MAX = 18;
  THRESHOLD = 2;
  NIL_ = RING_MAX;
  NMASK = RING_MAX - 1;

var
  text_buf: array[0..RING_MAX + FRAME_MAX - 2] of Byte;
  match_position, match_length: Integer;
  lson: array[0..RING_MAX] of Integer;
  rson: array[0..RING_MAX + 256] of Integer;
  dad: array[0..RING_MAX] of Integer;

procedure InitTree;
var
  i: Integer;
begin
  for i := RING_MAX + 1 to RING_MAX + 256 do rson[i] := NIL_;
  for i := 0 to RING_MAX - 1 do dad[i] := NIL_;
end;

procedure InsertNode(r: Integer);
var
  i, p, cmp: Integer;
begin
  cmp := 1;
  p := RING_MAX + 1 + text_buf[r];
  rson[r] := NIL_; lson[r] := NIL_;
  match_length := 0;
  while True do
  begin
    if cmp >= 0 then
    begin
      if rson[p] <> NIL_ then p := rson[p]
      else begin rson[p] := r; dad[r] := p; Exit; end;
    end
    else
    begin
      if lson[p] <> NIL_ then p := lson[p]
      else begin lson[p] := r; dad[r] := p; Exit; end;
    end;
    i := 1;
    while i < FRAME_MAX do
    begin
      cmp := text_buf[r + i] - text_buf[p + i];
      if cmp <> 0 then Break;
      Inc(i);
    end;
    if i > match_length then
    begin
      if p <> ((r - 1) and NMASK) then
      begin
        match_length := i;
        match_position := p;
      end;
      if match_length >= FRAME_MAX then Break;
    end;
  end;
  dad[r] := dad[p];
  lson[r] := lson[p];
  rson[r] := rson[p];
  dad[lson[p]] := r;
  dad[rson[p]] := r;
  if rson[dad[p]] = p then rson[dad[p]] := r
  else lson[dad[p]] := r;
  dad[p] := NIL_;
end;

procedure DeleteNode(p: Integer);
var
  q: Integer;
begin
  if dad[p] = NIL_ then Exit;
  if rson[p] = NIL_ then q := lson[p]
  else if lson[p] = NIL_ then q := rson[p]
  else
  begin
    q := lson[p];
    if rson[q] <> NIL_ then
    begin
      repeat
        q := rson[q];
      until rson[q] = NIL_;
      rson[dad[q]] := lson[q];
      dad[lson[q]] := dad[q];
      lson[q] := lson[p];
      dad[lson[p]] := q;
    end;
    rson[q] := rson[p];
    dad[rson[p]] := q;
  end;
  dad[q] := dad[p];
  if rson[dad[p]] = p then rson[dad[p]] := q
  else lson[dad[p]] := q;
  dad[p] := NIL_;
end;

function Lz77Compress(const src: TBytes; srcS: Integer): TBytes;
var
  i, c, len, r, s, last_match_length, code_buf_ptr, inOfs, outS: Integer;
  code_buf: array[0..16] of Byte;
  mask: Integer;
  curmatch, savematch: LongWord;
  outB: TBytes;

  function InChar: Integer; inline;
  begin
    if inOfs < srcS then
    begin
      Result := src[inOfs]; Inc(inOfs);
    end
    else
      Result := -1;
  end;

begin
  SetLength(outB, srcS + srcS div 8 + 16 + 4);
  FillChar(outB[0], Length(outB), 0);
  outS := 4;
  inOfs := 0;
  match_position := RING_MAX - FRAME_MAX;
  curmatch := RING_MAX - FRAME_MAX;
  InitTree;
  code_buf[0] := 0;
  code_buf_ptr := 1;
  s := 0; r := RING_MAX - FRAME_MAX;
  for i := s to r - 1 do text_buf[i] := 0;
  len := 0;
  while len < FRAME_MAX do
  begin
    c := InChar;
    if c = -1 then Break;
    text_buf[r + len] := c;
    Inc(len);
  end;
  if len > 0 then
  begin
    InsertNode(r);
    mask := $80;
    repeat
      if match_length > len then match_length := len;
      if match_length <= THRESHOLD then
      begin
        match_length := 1;
        code_buf[code_buf_ptr] := text_buf[r]; Inc(code_buf_ptr);
      end
      else
      begin
        code_buf[0] := code_buf[0] or mask;
        savematch := ((curmatch - LongWord(match_position)) and NMASK) - 1;
        code_buf[code_buf_ptr] := Byte(((savematch shr 8) and $F) or LongWord((match_length - (THRESHOLD + 1)) shl 4));
        Inc(code_buf_ptr);
        code_buf[code_buf_ptr] := Byte(savematch); Inc(code_buf_ptr);
      end;
      curmatch := (curmatch + LongWord(match_length)) and NMASK;
      mask := mask shr 1;
      if mask = 0 then
      begin
        for i := 0 to code_buf_ptr - 1 do
        begin
          outB[outS] := code_buf[i]; Inc(outS);
        end;
        code_buf[0] := 0;
        code_buf_ptr := 1;
        mask := $80;
      end;
      last_match_length := match_length;
      i := 0;
      while i < last_match_length do
      begin
        c := InChar;
        if c = -1 then Break;
        DeleteNode(s);
        text_buf[s] := c;
        if s < FRAME_MAX - 1 then text_buf[s + RING_MAX] := c;
        s := (s + 1) and NMASK;
        r := (r + 1) and NMASK;
        InsertNode(r);
        Inc(i);
      end;
      while i < last_match_length do
      begin
        Inc(i);
        DeleteNode(s);
        s := (s + 1) and NMASK;
        r := (r + 1) and NMASK;
        Dec(len);
        if len <> 0 then InsertNode(r);
      end;
    until len <= 0;
    if code_buf_ptr > 1 then
      for i := 0 to code_buf_ptr - 1 do
      begin
        outB[outS] := code_buf[i]; Inc(outS);
      end;
  end;
  outB[0] := $10;
  outB[1] := srcS and $FF;
  outB[2] := (srcS shr 8) and $FF;
  outB[3] := (srcS shr 16) and $FF;
  outS := (outS + 3) and not 3;
  SetLength(outB, outS);
  Result := outB;
end;

function RleCompress(const src: TBytes; srcS: Integer): TBytes;
var
  ii, rle, non, o, dstS: Integer;
  curr, prev: Byte;
  dst: TBytes;
begin
  SetLength(dst, 8 + 2 * srcS + 4);
  FillChar(dst[0], Length(dst), 0);
  o := 0;
  curr := 0;
  if srcS > 0 then prev := src[0] else prev := 0;
  rle := 1; non := 1;
  for ii := 1 to srcS do
  begin
    if ii <> srcS then curr := src[ii];
    if (rle = $82) or (ii = srcS) then prev := not curr;
    if (rle < 3) and ((non + rle > $80) or (ii = srcS)) then
    begin
      Inc(non, rle);
      dst[o] := non - 2;
      Move(src[ii - non + 1], dst[o + 1], non - 1);
      Inc(o, non);
      non := 1; rle := 1;
    end
    else if curr = prev then
    begin
      Inc(rle);
      if (rle = 3) and (non > 1) then
      begin
        dst[o] := non - 2;
        Move(src[ii - non - 1], dst[o + 1], non - 1);
        Inc(o, non);
        non := 1;
      end;
    end
    else
    begin
      if rle >= 3 then
      begin
        dst[o] := $80 or (rle - 3);
        dst[o + 1] := src[ii - 1];
        Inc(o, 2);
        non := 0;
        rle := 1;
      end;
      Inc(non, rle);
      rle := 1;
    end;
    prev := curr;
  end;
  dstS := ((o + 3) and not 3) + 4;
  SetLength(Result, dstS);
  FillChar(Result[0], dstS, 0);
  Result[0] := $30;
  Result[1] := srcS and $FF;
  Result[2] := (srcS shr 8) and $FF;
  Result[3] := (srcS shr 16) and $FF;
  Move(dst[0], Result[4], dstS - 4);
end;

end.
