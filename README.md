# ⚡ HyperWorkers

A lightweight, thread-safe worker management library for Delphi / Pascal that provides concurrent task execution with configurable limits and automatic queue management.

## ✨ Features

- 🚀 **Concurrent Worker Management** - Execute multiple workers simultaneously with configurable limits
- 🔒 **Thread-Safe Queue** - Automatic queuing and execution of pending workers
- 🎭 **Mixed Worker Types** - Queue different worker classes in the same manager
- ♾️ **Long-Lived Manager** - Create once at application startup, use throughout application lifetime
- 🎯 **Simple API** - Minimal setup required to get started
- 🛑 **Graceful Shutdown** - Clean termination of all workers
- 🧹 **Automatic Cleanup** - Workers are automatically freed after completion
- 📦 **Flexible Data Passing** - Pass custom data objects to each worker

## 📥 Installation

1. Add `HWorkers.pas` to your project or ensure it is in your compiler's search path.
2. Add `HWorkers` to your unit's `uses` clause

## 🚀 Basic Usage

### 1️⃣ Define Your Worker

Create a custom worker class by inheriting from `THWorker` and implementing the `Execute` method:

```pascal
type
  TMyWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;

procedure TMyWorker.Execute;
begin
  // Your worker logic here
  // Access passed data via FData property
  
  // Check for termination request (non-blocking)
  if FManager.Cancel then Exit;
end;
```

### 2️⃣ Create Manager and Queue Workers

```pascal
var
  Manager: THManager;
begin
  Manager := THManager.Create;
  try
    // Set maximum concurrent workers (required, must be > 0)
    Manager.Limit := 4;
    
    // Queue workers for execution
    Manager.Queue.Insert(TMyWorker);
    Manager.Queue.Insert(TMyWorker);
    Manager.Queue.Insert(TMyWorker);
    
    // Workers execute automatically based on limit
    // Manager waits for all workers to complete on destruction
  finally
    Manager.Free;
  end;
end;
```

### 3️⃣ Passing Data to Workers

```pascal
type
  TWorkerData = class
    URL: string;
    ID: Integer;
  end;

var
  Manager: THManager;
  Data: TWorkerData;
begin
  Manager := THManager.Create;
  try
    Manager.Limit := 2;
    
    // Data ownership is transferred to the worker
    Data := TWorkerData.Create;
    Data.URL := 'https://example.com';
    Data.ID := 1;
    
    Manager.Queue.Insert(TMyWorker, Data);
  finally
    Manager.Free; // Waits for all workers to complete
  end;
end;
```

### 4️⃣ Worker Implementation with Data

```pascal
type
  TDownloadWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;

procedure TDownloadWorker.Execute;
var
  WorkerData: TWorkerData;
begin
  WorkerData := FData as TWorkerData;
  
  // Check for cancellation before long operations
  if FManager.Cancel then Exit;
  
  // Your worker logic
  DownloadFile(WorkerData.URL);
  
  // Check for cancellation between operations
  if FManager.Cancel then Exit;
  
  ProcessFile(WorkerData.ID);
end;
```

### 5️⃣ Using Different Worker Types

The queue can handle multiple worker types simultaneously, allowing you to mix different tasks:

```pascal
type
  TDownloadWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;
  
  TProcessWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;
  
  TUploadWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;

var
  Manager: THManager;
begin
  Manager := THManager.Create;
  try
    Manager.Limit := 3;
    
    // Queue different worker types together
    Manager.Queue.Insert(TDownloadWorker, TWorkerData.Create);
    Manager.Queue.Insert(TProcessWorker, TWorkerData.Create);
    Manager.Queue.Insert(TUploadWorker, TWorkerData.Create);
    Manager.Queue.Insert(TDownloadWorker, TWorkerData.Create);
    
    // All workers execute concurrently based on the limit
    // They are processed in FIFO order regardless of type
  finally
    Manager.Free;
  end;
end;
```

### 6️⃣ Handling Long-Running Operations

For workers with long-running operations, check the `Cancel` flag periodically or use `WaitForMultipleObjects` to wait on multiple events:

```pascal
type
  TDataProcessWorker = class(THWorker)
  protected
    procedure Execute; override;
  end;

procedure TDataProcessWorker.Execute;
var
  I: Integer;
begin
  for I := 1 to 1000 do
  begin
    // Quick check: Cancel flag (non-blocking)
    if FManager.Cancel then
    begin
      // Cleanup if needed
      Exit;
    end;
    
    // Do your work
    ProcessDataChunk(I);
  end;
end;
```

**Using WaitForMultipleObjects for blocking operations:**

```pascal
procedure TDownloadWorker.Execute;
var
  WaitResult: TWaitResult;
  Events: array[0..1] of THandle;
begin
  Events[0] := FManager.Cease.Handle;
  Events[1] := SomeOtherEvent.Handle; // Your own event
  
  // Wait for either Cease or your event (max 5 seconds)
  WaitResult := TWaitResult(WaitForMultipleObjects(2, @Events[0], False, 5000));
  
  case WaitResult of
    wrSignaled:    Exit; // Cease was signaled - shutdown requested
    wrSignaled + 1: ProcessEvent; // Your event was signaled
    wrTimeout:     Continue; // Timeout - continue normally
  end;
end;
```

### 7️⃣ Application-Level Manager

For real-world applications, create the manager once and use it throughout the application lifetime:

```pascal
type
  TMainForm = class(TForm)
  private
    FWorkerManager: THManager;
  public
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ProcessFile(const FileName: string);
    procedure DownloadURL(const URL: string);
  end;

procedure TMainForm.FormCreate(Sender: TObject);
begin
  // Create manager once at application startup
  FWorkerManager := THManager.Create;
  FWorkerManager.Limit := 8; // Set based on your needs
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  // Manager destructor waits for all workers to complete
  FWorkerManager.Free;
end;

procedure TMainForm.ProcessFile(const FileName: string);
var
  Data: TFileData;
begin
  // Queue workers anytime during application lifetime
  Data := TFileData.Create;
  Data.FileName := FileName;
  FWorkerManager.Queue.Insert(TProcessWorker, Data);
end;

procedure TMainForm.DownloadURL(const URL: string);
var
  Data: TDownloadData;
begin
  // Different worker types can be queued at any time
  Data := TDownloadData.Create;
  Data.URL := URL;
  FWorkerManager.Queue.Insert(TDownloadWorker, Data);
end;
```

## 📚 API Reference

### THManager

- **`Limit: Word`** - Maximum number of concurrent workers (required, must be > 0)
- **`Queue: THQueue`** - Queue for pending workers
- **`Cease: TEvent`** - Event signaled when manager is shutting down
- **`Cancel: Boolean`** - Flag indicating cancellation request

### THQueue

- **`Insert(ItemClass, ItemData)`** - Add a worker to the queue for execution

### THWorker

- **`FData: TObject`** - Data object passed to the worker (automatically freed)
- **`FManager: THManager`** - Reference to the managing THManager

## 📄 License

MIT License

Copyright (c) Dorin Marcoci - Marcodor (www.marcodor.com)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH
