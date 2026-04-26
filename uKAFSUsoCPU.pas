unit uKAFSUsoCPU;

interface

uses
  System.Classes, System.DateUtils, System.SysUtils;

type
  TKAFSUsoCPU = class
  private
    PrimeiraAmostra : Boolean;
    TempoProcesso   : Int64;
    TempoTotal      : Int64;
    UltimoTime      : TDateTime;

    function TempoProcessoAtual: Int64;
    function TempoTotalAtual: Int64;
  public
    constructor Create;
    //--------------------------------------------------------------------------
    function UsoCPU: Double; // Retorna o percentual de uso da CPU do processo (0-100% de um núcleo)
  end;

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows;
{$ENDIF}

{$IFDEF LINUX}
uses
  System.IOUtils;
{$ENDIF}

constructor TKAFSUsoCPU.Create;
begin

  PrimeiraAmostra := True;
  TempoProcesso   := 0;
  TempoTotal      := 0;
  UltimoTime      := 0;

end;
//------------------------------------------------------------------------------
{$IFDEF MSWINDOWS}
function TKAFSUsoCPU.TempoProcessoAtual: Int64;
begin

  var _criacao : TFileTime;
  var _saida   : TFileTime;
  var _kernel  : TFileTime;
  var _usuario : TFileTime;

  //----------------------------------------------------------------------------

  GetProcessTimes(GetCurrentProcess, _criacao, _saida, _kernel, _usuario);
  Result := PInt64(@_kernel)^ + PInt64(@_usuario)^;

end;
function TKAFSUsoCPU.TempoTotalAtual: Int64;
begin

  var _ocioso  : TFileTime;
  var _kernel  : TFileTime;
  var _usuario : TFileTime;

  //----------------------------------------------------------------------------

  GetSystemTimes(_ocioso, _kernel, _usuario);
  Result := PInt64(@_kernel)^ + PInt64(@_usuario)^;

end;
{$ENDIF}

{$IFDEF LINUX}
function TKAFSUsoCPU.TempoProcessoAtual: Int64;
begin

  Result := 0;

  //----------------------------------------------------------------------------

  if not TFile.Exists('/proc/self/stat') then
    Exit;

  //----------------------------------------------------------------------------

  var _estatistica := TStringList.Create;
  try

    _estatistica.LoadFromFile('/proc/self/stat');
    if _estatistica.Count > 0 then
    begin

      var _campos := _estatistica[0].Split([' ']);
      if Length(_campos) > 16 then
      begin

        var _uTime := StrToUInt64(_campos[13]);
        var _sTime := StrToUInt64(_campos[14]);

        Result := _uTime + _sTime; // retorna em "jiffies" (geralmente 100 por segundo)

      end;

    end;

  finally
    FreeAndNil(_estatistica);
  end;

end;
function TKAFSUsoCPU.TempoTotalAtual: Int64;
begin

  Result := 0;

  //----------------------------------------------------------------------------

  if not TFile.Exists('/proc/stat') then
    Exit;

  //----------------------------------------------------------------------------

  var _estatistica := TStringList.Create;
  try

    _estatistica.LoadFromFile('/proc/stat');
    if (_estatistica.Count > 0) and (_estatistica[0].StartsWith('cpu ')) then
    begin

      var _campos := _estatistica[0].Split([' '], TStringSplitOptions.ExcludeEmpty);
      if Length(_campos) >= 8 then
      begin

        var _user    := StrToUInt64(_campos[1]);
        var _nice    := StrToUInt64(_campos[2]);
        var _system  := StrToUInt64(_campos[3]);
        var _idle    := StrToUInt64(_campos[4]);
        var _iowait  := StrToUInt64(_campos[5]);
        var _irq     := StrToUInt64(_campos[6]);
        var _softirq := StrToUInt64(_campos[7]);

        Result := _user + _nice + _system + _idle + _iowait + _irq + _softirq;

      end;

    end;


  finally
    FreeAndNil(_estatistica);
  end;

end;
{$ENDIF}
//------------------------------------------------------------------------------
function TKAFSUsoCPU.UsoCPU: Double;
begin

  Result := 0;

  //----------------------------------------------------------------------------

  var _novoTime               := Now;
  var _novoTempoProcessoAtual := TempoProcessoAtual;
  var _novoTempoTotalAtual    := TempoTotalAtual;

  //----------------------------------------------------------------------------

  if PrimeiraAmostra then
  begin

    PrimeiraAmostra := False;
    TempoProcesso   := _novoTempoProcessoAtual;
    TempoTotal      := _novoTempoTotalAtual;
    UltimoTime      := _novoTime;

    Exit;

  end;

  //----------------------------------------------------------------------------

  var _deltaProcesso := _novoTempoProcessoAtual - TempoProcesso;
  var _deltaTotal    := _novoTempoTotalAtual - TempoTotal;

  var _intervalo := SecondSpan(_novoTime, UltimoTime);
  if _intervalo <= 0 then
    _intervalo := 0.001;

  var _nucleos := TThread.ProcessorCount; // Número de núcleos
  if _nucleos <= 0 then
    _nucleos := 1;

  //----------------------------------------------------------------------------

  if _deltaTotal > 0 then
  begin

    // _deltaTotal é o tempo total gasto por TODOS os núcleos no intervalo
    // Para obter percentual relativo a um núcleo (0-100%), dividimos por _nucleos.
    Result := (_deltaProcesso / (_deltaTotal / _nucleos)) * 100.0;

    if Result > 100 then Result := 100;
    if Result < 0   then Result := 0;

  end;

  //----------------------------------------------------------------------------

  // Armazena para próxima
  TempoProcesso := _novoTempoProcessoAtual;
  TempoTotal    := _novoTempoTotalAtual;
  UltimoTime    := _novoTime;

end;

end.
