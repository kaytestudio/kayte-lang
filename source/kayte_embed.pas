unit kayte_embed;

// Running Kayte programs inside another application (libkayte, see
// libkayte.lpr and include/kayte.h).
//
// The host compiles a program once, gives some of its global variables
// values (strings, numbers or lists of strings), runs it and reads other
// globals back, along with what it PRINTed. Programs run sandboxed: no
// PROCESS, QT / QML, files, keyboard input or sleeping, and a step limit
// stops endless loops. Nothing is written to stdout.

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Lexer, Parser, BytecodeTypes, VirtualMachine;

type
  TKayteScript = class
  private
    FProgram: TByteCodeProgram;
    FCompileError: string;
    FError: string;
    FOutput: string;
    FVM: TVirtualMachine;
    FPresets: array of TKayteGlobalPreset;
    FText: string; // the last value handed out by GetText
    FMaxMemory: Int64;
    FSource: string; // only while compiling
    procedure Compile;
    procedure Collect(const S: string);
    function VarIndex(const Name: string): Integer;
    procedure Preset(const Name: string; const Value: TKayteValue);
  public
    constructor Create(const Source: string);
    destructor Destroy; override;
    function Compiled: Boolean;
    procedure SetText(const Name, Value: string);
    procedure SetNumber(const Name: string; Value: Double);
    procedure SetList(const Name: string; const Items: TStrings);
    procedure ClearValues;
    // Bytes of strings and array slots a run may hold at once; 0 = no limit.
    property MaxMemory: Int64 read FMaxMemory write FMaxMemory;
    // Runs the program from the start. False on a runtime error (see Error).
    function Run(MaxSteps: Int64): Boolean;
    // A global's value as PRINT would show it; False if the program has no such variable.
    function GetText(const Name: string; out Value: string): Boolean;
    property Error: string read FError;
    property Output: string read FOutput;
  end;

const
  DefaultMaxMemory = 128 * 1024 * 1024;

implementation

function StrValue(const S: string): TKayteValue;
begin
  Result.Kind := vkStr;
  Result.IntVal := 0;
  Result.FltVal := 0;
  Result.StrVal := S;
  Result.Arr := nil;
end;

// The parser recurses for every nested expression and statement (about
// 4 KB of stack per level of parentheses). It stops at 100 levels, but a
// host may call us on a thread with a small stack (512 KB is the default
// for secondary threads on macOS), so compiling runs on a thread of our own
// with room to spare.
const
  CompileStack = 16 * 1024 * 1024;

function CompileThread(P: Pointer): PtrInt;
begin
  TKayteScript(P).Compile;
  Result := 0;
end;

constructor TKayteScript.Create(const Source: string);
var
  Id: TThreadID;
begin
  inherited Create;
  FMaxMemory := DefaultMaxMemory;
  FSource := Source;
  Id := BeginThread(@CompileThread, Self, Id, CompileStack);
  if Id = TThreadID(0) then
    Compile // no thread to be had: compile here
  else
  begin
    WaitForThreadTerminate(Id, -1); // -1: no time limit (Windows takes 0 as "don't wait")
    CloseThread(Id);
  end;
  FSource := '';
  FError := FCompileError;
end;

procedure TKayteScript.Compile;
var
  Lines, Errors: TStringList;
  Lex: TLexer;
  Par: TParser;
begin
  Lines := TStringList.Create;
  Errors := TStringList.Create;
  try
    Lines.Text := FSource;
    try
      Lex := TLexer.Create(Lines);
      try
        Par := TParser.Create(Lex);
        try
          Par.Errors := Errors;
          FProgram := Par.Parse;
        finally
          Par.Free;
        end;
      finally
        Lex.Free;
      end;
    except
      on E: Exception do
      begin
        FProgram := nil;
        // The parser lists each error; its exception only counts them.
        if Errors.Count > 0 then
          FCompileError := Trim(Errors.Text)
        else
          FCompileError := E.Message;
      end;
    end;
  finally
    Errors.Free;
    Lines.Free;
  end;
end;

destructor TKayteScript.Destroy;
begin
  FVM.Free;
  FProgram.Free;
  inherited Destroy;
end;

function TKayteScript.Compiled: Boolean;
begin
  Result := FProgram <> nil;
end;

procedure TKayteScript.Collect(const S: string);
begin
  // A runaway PRINT loop is stopped by the step limit; this keeps the text sane meanwhile.
  if Length(FOutput) < 1024 * 1024 then
    FOutput := FOutput + S;
end;

// Globals are stored under their name; a SUB's locals are "PROC:NAME" and the
// compiler's own variables start with "__", so neither can be reached from here.
function TKayteScript.VarIndex(const Name: string): Integer;
var
  I: Integer;
  Key: string;
begin
  Result := -1;
  if (FProgram = nil) or (Name = '') or (Pos(':', Name) > 0) or (Pos('$', Name) > 0) or (Copy(Name, 1, 2) = '__') then
    Exit;
  for I := 0 to FProgram.VariableMap.Count - 1 do
  begin
    Key := FProgram.VariableMap.Keys[I];
    if SameText(Key, Name) then
      Exit(FProgram.VariableMap.Data[I]);
  end;
end;

procedure TKayteScript.Preset(const Name: string; const Value: TKayteValue);
var
  Index, I: Integer;
begin
  Index := VarIndex(Name);
  if Index < 0 then
    Exit; // the program doesn't use it
  for I := 0 to High(FPresets) do
    if FPresets[I].Index = Index then
    begin
      FPresets[I].Value := Value;
      Exit;
    end;
  SetLength(FPresets, Length(FPresets) + 1);
  FPresets[High(FPresets)].Index := Index;
  FPresets[High(FPresets)].Value := Value;
end;

procedure TKayteScript.SetText(const Name, Value: string);
begin
  Preset(Name, StrValue(Value));
end;

procedure TKayteScript.SetNumber(const Name: string; Value: Double);
var
  V: TKayteValue;
begin
  V := StrValue('');
  if (Frac(Value) = 0) and (Abs(Value) < 9.0e15) then
  begin
    V.Kind := vkInt;
    V.IntVal := Trunc(Value);
  end
  else
  begin
    V.Kind := vkFloat;
    V.FltVal := Value;
  end;
  Preset(Name, V);
end;

procedure TKayteScript.SetList(const Name: string; const Items: TStrings);
var
  A: TKayteArray;
  V: TKayteValue;
  I: Integer;
begin
  A := TKayteArray.Create;
  SetLength(A.Items, Items.Count);
  for I := 0 to Items.Count - 1 do
    A.Items[I] := StrValue(Items[I]);
  V := StrValue('');
  V.Kind := vkArr;
  V.Arr := A;
  Preset(Name, V);
end;

procedure TKayteScript.ClearValues;
begin
  SetLength(FPresets, 0);
end;

function TKayteScript.Run(MaxSteps: Int64): Boolean;
var
  I: Integer;
begin
  FOutput := '';
  FError := FCompileError;
  if FProgram = nil then
    Exit(False);
  FreeAndNil(FVM);
  FVM := TVirtualMachine.Create(FProgram);
  FVM.Sandboxed := True;
  FVM.Quiet := True;
  FVM.MaxSteps := MaxSteps;
  FVM.MaxMemory := FMaxMemory;
  FVM.OnOutput := @Collect;
  SetLength(FVM.Presets, Length(FPresets));
  for I := 0 to High(FPresets) do
    FVM.Presets[I] := FPresets[I];
  try
    FVM.Run;
    FError := '';
    Result := True;
  except
    on E: Exception do
    begin
      FError := E.Message;
      Result := False;
    end;
  end;
end;

function TKayteScript.GetText(const Name: string; out Value: string): Boolean;
var
  V: TKayteValue;
begin
  Value := '';
  Result := (FVM <> nil) and FVM.GlobalValue(VarIndex(Name), V);
  if Result then
    Value := FVM.DisplayText(V);
end;

end.
