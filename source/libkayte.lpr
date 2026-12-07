library libkayte;

// libkayte: Kayte as a scripting engine for other applications. The C API
// is in include/kayte.h; the work is done by kayte_embed.pas.
//
// Strings go in and out as UTF-8. A string returned by a function belongs
// to the script and stays valid until the next call on that script.
// Calls on one script must not overlap; different scripts may be used
// from different threads.

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, kayte_embed;

const
  LibVersion = '0.9.10';

type
  // What C sees: the script and the strings it last handed out.
  PHandle = ^TScriptHandle;
  TScriptHandle = record
    Script: TKayteScript;
    Text: string;
    Output: string;
    Error: string;
  end;

function Str(P: PChar): string;
begin
  if P = nil then
    Result := ''
  else
    Result := P;
end;

function kayte_version: PChar; cdecl;
begin
  Result := LibVersion;
end;

function kayte_new(Source: PChar): PHandle; cdecl;
begin
  Result := nil;
  try
    New(Result);
    Result^.Script := TKayteScript.Create(Str(Source));
  except
    if Result <> nil then
      Dispose(Result);
    Result := nil;
  end;
end;

procedure kayte_free(H: PHandle); cdecl;
begin
  if H = nil then
    Exit;
  try
    H^.Script.Free;
  except
  end;
  Dispose(H);
end;

function kayte_compiled(H: PHandle): Integer; cdecl;
begin
  Result := Ord((H <> nil) and H^.Script.Compiled);
end;

procedure kayte_set_text(H: PHandle; Name, Value: PChar); cdecl;
begin
  if H <> nil then
    try
      H^.Script.SetText(Str(Name), Str(Value));
    except
    end;
end;

procedure kayte_set_number(H: PHandle; Name: PChar; Value: Double); cdecl;
begin
  if H <> nil then
    try
      H^.Script.SetNumber(Str(Name), Value);
    except
    end;
end;

// Items separated by line breaks ("\n"); an empty string is an empty list.
procedure kayte_set_list(H: PHandle; Name, Items: PChar); cdecl;
var
  L: TStringList;
  S: string;
begin
  if H = nil then
    Exit;
  L := TStringList.Create;
  try
    try
      S := Str(Items);
      if S <> '' then
      begin
        L.LineBreak := #10;
        L.Text := S;
      end;
      H^.Script.SetList(Str(Name), L);
    except
    end;
  finally
    L.Free;
  end;
end;

procedure kayte_clear_values(H: PHandle); cdecl;
begin
  if H <> nil then
    H^.Script.ClearValues;
end;

procedure kayte_set_memory_limit(H: PHandle; Bytes: Int64); cdecl;
begin
  if H <> nil then
    H^.Script.MaxMemory := Bytes;
end;

function kayte_run(H: PHandle; MaxSteps: Int64): Integer; cdecl;
begin
  Result := 0;
  if H <> nil then
    try
      Result := Ord(H^.Script.Run(MaxSteps));
    except
      Result := 0;
    end;
end;

function kayte_output(H: PHandle): PChar; cdecl;
begin
  if H = nil then
    Exit('');
  H^.Output := H^.Script.Output;
  Result := PChar(H^.Output);
end;

function kayte_error(H: PHandle): PChar; cdecl;
begin
  if H = nil then
    Exit('');
  H^.Error := H^.Script.Error;
  Result := PChar(H^.Error);
end;

// A global's value after a run, as PRINT shows it; NULL if the program has no such variable.
function kayte_get_text(H: PHandle; Name: PChar): PChar; cdecl;
begin
  Result := nil;
  if H = nil then
    Exit;
  try
    if H^.Script.GetText(Str(Name), H^.Text) then
      Result := PChar(H^.Text);
  except
    Result := nil;
  end;
end;

exports
  kayte_version, kayte_new, kayte_free, kayte_compiled, kayte_set_text, kayte_set_number,
  kayte_set_list, kayte_clear_values, kayte_set_memory_limit, kayte_run, kayte_output, kayte_error, kayte_get_text;

begin
end.
