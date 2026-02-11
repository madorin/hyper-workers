unit HWorkers;

{
  HyperWorkers Library
  Version 1.0.0
  @author(Dorin Marcoci <dorin.marcoci@marcodor.com>)
}

interface

uses
  System.Classes, System.SyncObjs, System.Generics.Collections;

type

  THManager = class;

  THWorker = class(TThread)
  protected
    FData: TObject;
    FManager: THManager;
  public
    constructor Create(const AManager: THManager; const AData: TObject);
    destructor Destroy; override;
  end;

  THWorkerClass = class of THWorker;

  THQueue = class
    type
      TQueueItem = record
        Item: THWorkerClass;
        Data: TObject;
      end;
      TQueueList = TList<TQueueItem>;
  private
    FLock: TCriticalSection;
    FList: TQueueList;
    FManager: THManager;
  public
    procedure Insert(const ItemClass: THWorkerClass; const ItemData: TObject = nil);
    function Extract(out ItemClass: THWorkerClass; out ItemData: TObject): Boolean;
    constructor Create(const AManager: THManager);
    destructor Destroy; override;
  end;

  THManager = class
  private
    FLock: TCriticalSection;
    FIdle: TEvent;
    FCease: TEvent;
    FLimit: Word;
    FRunco: Word;
    FQueue: THQueue;
    FCancel: Boolean;
    procedure WorkerDone;
    procedure WorkerBind;
  public
    /// Maximum concurent workers
    property Limit: Word read FLimit write FLimit;
    /// Pending execution workers
    property Queue: THQueue read FQueue;
    /// Termination signal to workers
    property Cease: TEvent read FCease;
    /// Termination property to workers
    property Cancel: Boolean read FCancel;
    constructor Create;
    destructor Destroy; override;
  end;

implementation

{ THWorker }

constructor THWorker.Create(const AManager: THManager; const AData: TObject);
begin
  FData := AData;
  FManager := AManager;
  FreeOnTerminate := True;
  inherited Create(True);
end;

destructor THWorker.Destroy;
begin
  FData.Free;
  FManager.WorkerDone;
  inherited;
end;

{ THQueue }

constructor THQueue.Create(const AManager: THManager);
begin
  inherited Create;
  FManager := AManager;
  FLock := TCriticalSection.Create;
  FList := TQueueList.Create;
end;

destructor THQueue.Destroy;
begin
  for var I := 0 to FList.Count - 1 do
    FList[I].Data.Free;
  FList.Free;
  FLock.Free;
  inherited;
end;

procedure THQueue.Insert(const ItemClass: THWorkerClass; const ItemData: TObject = nil);
var Item: TQueueItem;
begin
  Item.Item := ItemClass;
  Item.Data := ItemData;
  FLock.Enter;
  FList.Add(Item);
  FLock.Leave;
  FManager.WorkerBind;
end;

function THQueue.Extract(out ItemClass: THWorkerClass; out ItemData: TObject): Boolean;
var Item: TQueueItem;
begin
  FLock.Enter;
  try
    if FList.Count = 0 then Exit(False);
    Item := FList.ExtractAt(0);
    ItemClass := Item.Item;
    ItemData := Item.Data;
    Result := True;
  finally
    FLock.Leave;
  end;
end;

{ THManager }

constructor THManager.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FIdle := TEvent.Create(nil, True, True, '');
  FCease := TEvent.Create(nil, True, False, '');
  FQueue := THQueue.Create(Self);
end;

destructor THManager.Destroy;
begin
  FCancel := True;
  FCease.SetEvent;
  FIdle.WaitFor;
  FQueue.Free;
  FCease.Free;
  FIdle.Free;
  FLock.Free;
  inherited;
end;

procedure THManager.WorkerDone;
begin
  FLock.Enter;
  try
    Dec(FRunco);
    if FRunco = 0 then
      FIdle.SetEvent;
  finally
    FLock.Leave;
  end;
  WorkerBind;
end;

procedure THManager.WorkerBind;
var
  Wocl: THWorkerClass;
  Woda: TObject;
begin
  if FCancel then Exit;
  FLock.Enter;
  try
    if (FRunco >= FLimit) then Exit;
    if not FQueue.Extract(Wocl, Woda) then Exit;
    if FRunco = 0 then
      FIdle.ResetEvent;
    Inc(FRunco);
    Wocl.Create(Self, Woda).Start;
  finally
    FLock.Leave;
  end;
end;

end.
