{ img2fpc - convertitore immagini per fpc4nds (sottoinsieme Pascal di grit).
  Uso: img2fpc <immagine> [opzioni grit] [-ff<file.grit>]
  Output: <dst>.s (GNU as) + <dst>.inc (header Pascal). }
program img2fpc;

{$mode objfpc}{$H+}

uses
  SysUtils, gp_dib, gp_load, gp_grit;

function ReplExt(const p, ext: string): string;
var
  i, s: Integer;
begin
  s := LastDelimiter('/', p);
  for i := Length(p) downto s + 1 do
    if p[i] = '.' then Exit(Copy(p, 1, i) + ext);
  Result := p + '.' + ext;
end;

procedure GatherArgs(out args: TArgs);
var
  i, n: Integer;
  fn, line, tok: string;
  f: TextFile;
  found, hasFiles: Boolean;
  files: TArgs;
  p, q: Integer;

  procedure Add(var a: TArgs; const s: string);
  begin
    SetLength(a, Length(a) + 1);
    a[High(a)] := s;
  end;

begin
  args := nil; files := nil;
  for i := 0 to ParamCount do Add(args, ParamStr(i));
  if ParamCount >= 1 then fn := ReplExt(ParamStr(1), 'grit') else fn := '';
  fn := CliStr('-ff', args, fn, found);
  if (fn = '') or not FileExists(fn) then Exit;
  hasFiles := True;
  AssignFile(f, fn);
  Reset(f);
  while not Eof(f) do
  begin
    ReadLn(f, line);
    p := Pos('#', line);
    if p > 0 then SetLength(line, p - 1);
    p := 1;
    while p <= Length(line) do
    begin
      while (p <= Length(line)) and (line[p] in [' ', #9, #13, #10]) do Inc(p);
      if p > Length(line) then Break;
      q := p;
      while (q <= Length(line)) and not (line[q] in [' ', #9, #13, #10]) do Inc(q);
      tok := Copy(line, p, q - p);
      p := q;
      if tok[1] = '-' then hasFiles := False;
      if hasFiles then Add(files, tok) else Add(args, tok);
    end;
  end;
  CloseFile(f);
  if files <> nil then
  begin
    n := 1;
    while (n <= ParamCount) and (args[n][1] <> '-') do Inc(n);
    for i := 0 to High(files) do Insert(files[i], args, n + i);
  end;
end;

var
  args: TArgs;
  gr: TGrit;
  err: string;
  i: Integer;
begin
  if (ParamCount < 1) or (ParamStr(1) = '-h') or (ParamStr(1) = '--help') then
  begin
    WriteLn('img2fpc - convertitore immagini GBA/NDS per Free Pascal (compatibile grit)');
    WriteLn('Uso: img2fpc <immagine.bmp|png> [opzioni grit] [-ff<file.grit>]');
    WriteLn('Opzioni: -g -gb -gB{n} -gT{rgb|!} -gz -gu -ga -gA -p -p! -ps -pe -pn -pT -pu -pz');
    WriteLn('         -m -m! -mR{!|4|8|a|tfp} -mL{f|s|a} -mp -ma -mu -mz -Mw -Mh -MRp');
    WriteLn('         -a{l,r,t,b,w,h} -tw -th -tc -U -Z{!|l|r|0} -ft{s|!} -fh! -fp -o -s -ff');
    Halt(ParamCount);
  end;
  GatherArgs(args);
  i := 1;
  if (Length(args) < 2) or (args[1][1] = '-') then
  begin
    WriteLn(StdErr, 'img2fpc: nessun file sorgente'); Halt(1);
  end;
  if (Length(args) > 2) and (args[2] <> '') and (args[2][1] <> '-') then
    WriteLn(StdErr, 'img2fpc: più file sorgente non supportati, uso solo ', args[1]);
  FillChar(gr, SizeOf(gr), 0);
  GritInit(gr);
  gr.srcPath := StringReplace(args[i], '\', '/', [rfReplaceAll]);
  gr.srcDib := LoadImage(gr.srcPath, err);
  if gr.srcDib = nil then
  begin
    WriteLn(StdErr, 'img2fpc: ', gr.srcPath, ': ', err); Halt(1);
  end;
  GritInitFromDib(gr);
  if not (GritParse(gr, args) and GritValidate(gr) and GritPrep(gr)) then
  begin
    WriteLn(StdErr, 'img2fpc: ', gr.srcPath, ': ', ErrMsg); Halt(1);
  end;
  if gr.bExport and not GritExport(gr) then
  begin
    WriteLn(StdErr, 'img2fpc: ', ErrMsg); Halt(1);
  end;
  GritFree(gr);
end.
