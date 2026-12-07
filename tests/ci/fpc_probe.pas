// A check on the FreePascal used for a target, independent of kayte: each
// step prints and flushes a line, so when the program crashes the last line
// shows how far it got. CI runs it before kayte (see build.yml); if this
// fails, the compiler or its RTL is at fault, not kayte.
program fpc_probe;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes;

type
  IThing = interface
    function Value: Integer;
  end;

  TThing = class(TInterfacedObject, IThing)
    function Value: Integer;
  end;

function TThing.Value: Integer;
begin
  Result := 42;
end;

threadvar
  Counter: Integer;

procedure Step(const S: string);
begin
  Writeln(S);
  Flush(Output);
end;

function LeaveFromFinally: Integer;
begin
  Result := 0;
  try
    Result := 1;
    Exit;
  finally
    Inc(Result);
  end;
end;

var
  L: TStringList;
  T: IThing;
  S: string;
begin
  Step('1 started');
  S := 'abc' + IntToStr(123);
  Step('2 strings: ' + S);
  Step('3 exit from try/finally: ' + IntToStr(LeaveFromFinally) + ' (want 2)');
  try
    raise Exception.Create('raised');
  except
    on E: Exception do
      Step('4 exception caught: ' + E.Message);
  end;
  try
    try
      raise EInOutError.Create('nested');
    finally
      Step('5 finally while unwinding');
    end;
  except
    on E: Exception do
      Step('6 nested exception caught: ' + E.Message);
  end;
  L := TStringList.Create;
  try
    L.Add('b');
    L.Add('a');
    L.Sort;
    Step('7 TStringList: ' + L.CommaText);
  finally
    L.Free;
  end;
  T := TThing.Create;
  Step('8 interface: ' + IntToStr(T.Value));
  T := nil;
  Counter := 5;
  Inc(Counter);
  Step('9 threadvar: ' + IntToStr(Counter));
  Step('10 FloatToStr: ' + FloatToStr(1.5 * 3));
  Step('done');
end.
