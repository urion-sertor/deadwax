import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Exception thrown by a [DiscordIpcTransport] when pipe I/O fails.
final class DiscordPipeIOException implements Exception {
  const DiscordPipeIOException(
    this.message, {
    this.win32ErrorCode,
  });

  final String message;
  final int? win32ErrorCode;

  @override
  String toString() {
    if (win32ErrorCode != null) {
      return 'DiscordPipeIOException($win32ErrorCode): $message';
    }
    return 'DiscordPipeIOException: $message';
  }
}

/// Abstract duplex byte transport for local Discord IPC pipes.
///
/// Injectable in unit tests so resilience logic can be verified without
/// requiring a live Discord desktop process.
abstract interface class DiscordIpcTransport {
  bool get isConnected;
  String? get connectedPipeName;

  Future<bool> connect();
  Future<void> write(Uint8List bytes);
  Future<Uint8List> readAvailable();
  Future<void> close();
}

typedef _CreateFileWNative = IntPtr Function(
  Pointer<Utf16> lpFileName,
  Uint32 dwDesiredAccess,
  Uint32 dwShareMode,
  Pointer<Void> lpSecurityAttributes,
  Uint32 dwCreationDisposition,
  Uint32 dwFlagsAndAttributes,
  IntPtr hTemplateFile,
);
typedef _CreateFileWDart = int Function(
  Pointer<Utf16> lpFileName,
  int dwDesiredAccess,
  int dwShareMode,
  Pointer<Void> lpSecurityAttributes,
  int dwCreationDisposition,
  int dwFlagsAndAttributes,
  int hTemplateFile,
);

typedef _WriteFileNative = Int32 Function(
  IntPtr hFile,
  Pointer<Uint8> lpBuffer,
  Uint32 nNumberOfBytesToWrite,
  Pointer<Uint32> lpNumberOfBytesWritten,
  Pointer<Void> lpOverlapped,
);
typedef _WriteFileDart = int Function(
  int hFile,
  Pointer<Uint8> lpBuffer,
  int nNumberOfBytesToWrite,
  Pointer<Uint32> lpNumberOfBytesWritten,
  Pointer<Void> lpOverlapped,
);

typedef _ReadFileNative = Int32 Function(
  IntPtr hFile,
  Pointer<Uint8> lpBuffer,
  Uint32 nNumberOfBytesToRead,
  Pointer<Uint32> lpNumberOfBytesRead,
  Pointer<Void> lpOverlapped,
);
typedef _ReadFileDart = int Function(
  int hFile,
  Pointer<Uint8> lpBuffer,
  int nNumberOfBytesToRead,
  Pointer<Uint32> lpNumberOfBytesRead,
  Pointer<Void> lpOverlapped,
);

typedef _PeekNamedPipeNative = Int32 Function(
  IntPtr hNamedPipe,
  Pointer<Void> lpBuffer,
  Uint32 nBufferSize,
  Pointer<Uint32> lpBytesRead,
  Pointer<Uint32> lpTotalBytesAvail,
  Pointer<Uint32> lpBytesLeftThisMessage,
);
typedef _PeekNamedPipeDart = int Function(
  int hNamedPipe,
  Pointer<Void> lpBuffer,
  int nBufferSize,
  Pointer<Uint32> lpBytesRead,
  Pointer<Uint32> lpTotalBytesAvail,
  Pointer<Uint32> lpBytesLeftThisMessage,
);

typedef _CloseHandleNative = Int32 Function(IntPtr hObject);
typedef _CloseHandleDart = int Function(int hObject);

typedef _GetLastErrorNative = Uint32 Function();
typedef _GetLastErrorDart = int Function();

final class _Kernel32PipeBindings {
  _Kernel32PipeBindings._(DynamicLibrary kernel32)
      : createFileW =
            kernel32.lookupFunction<_CreateFileWNative, _CreateFileWDart>(
          'CreateFileW',
        ),
        writeFile = kernel32.lookupFunction<_WriteFileNative, _WriteFileDart>(
          'WriteFile',
        ),
        readFile = kernel32.lookupFunction<_ReadFileNative, _ReadFileDart>(
          'ReadFile',
        ),
        peekNamedPipe = kernel32
            .lookupFunction<_PeekNamedPipeNative, _PeekNamedPipeDart>(
          'PeekNamedPipe',
        ),
        closeHandle =
            kernel32.lookupFunction<_CloseHandleNative, _CloseHandleDart>(
          'CloseHandle',
        ),
        getLastError =
            kernel32.lookupFunction<_GetLastErrorNative, _GetLastErrorDart>(
          'GetLastError',
        );

  static _Kernel32PipeBindings? _instance;

  static _Kernel32PipeBindings get instance =>
      _instance ??= _Kernel32PipeBindings._(DynamicLibrary.open('kernel32.dll'));

  final _CreateFileWDart createFileW;
  final _WriteFileDart writeFile;
  final _ReadFileDart readFile;
  final _PeekNamedPipeDart peekNamedPipe;
  final _CloseHandleDart closeHandle;
  final _GetLastErrorDart getLastError;
}

/// Direct Windows Named Pipe transport for `\\.\pipe\discord-ipc-0..9`.
///
/// Uses non-blocking `PeekNamedPipe` before `ReadFile` so reads never stall the
/// UI or audio isolates. Safe to instantiate on non-Windows platforms (no-op).
final class WindowsNamedPipeTransport implements DiscordIpcTransport {
  WindowsNamedPipeTransport({
    this.maxPipeIndex = 9,
  });

  static const int _genericRead = 0x80000000;
  static const int _genericWrite = 0x40000000;
  static const int _openExisting = 3;
  static const int _fileAttributeNormal = 0x80;
  static const int _invalidHandleValue = -1;
  static const int _maxReadChunkBytes = 65536;

  final int maxPipeIndex;

  int _handle = _invalidHandleValue;
  String? _pipeName;

  @override
  bool get isConnected => _handle != _invalidHandleValue;

  @override
  String? get connectedPipeName => _pipeName;

  @override
  Future<bool> connect() async {
    if (!Platform.isWindows) {
      return false;
    }

    await close();
    final _Kernel32PipeBindings k32 = _Kernel32PipeBindings.instance;

    for (int index = 0; index <= maxPipeIndex; index++) {
      final String candidate = r'\\.\pipe\discord-ipc-' '$index';
      final int openedHandle = using<int>((Arena arena) {
        final Pointer<Utf16> pipePathPtr = candidate.toNativeUtf16(
          allocator: arena,
        );
        return k32.createFileW(
          pipePathPtr,
          _genericRead | _genericWrite,
          0,
          nullptr,
          _openExisting,
          _fileAttributeNormal,
          0,
        );
      });

      if (openedHandle != _invalidHandleValue) {
        _handle = openedHandle;
        _pipeName = candidate;
        return true;
      }
    }

    return false;
  }

  @override
  Future<void> write(Uint8List bytes) async {
    if (!Platform.isWindows || !isConnected) {
      throw const DiscordPipeIOException('Named pipe is not connected.');
    }
    if (bytes.isEmpty) {
      return;
    }

    final _Kernel32PipeBindings k32 = _Kernel32PipeBindings.instance;
    using<void>((Arena arena) {
      final Pointer<Uint8> nativeBuf = arena<Uint8>(bytes.length);
      nativeBuf.asTypedList(bytes.length).setAll(0, bytes);
      final Pointer<Uint32> bytesWrittenPtr = arena<Uint32>();

      int offset = 0;
      while (offset < bytes.length) {
        final int remaining = bytes.length - offset;
        final int ok = k32.writeFile(
          _handle,
          nativeBuf + offset,
          remaining,
          bytesWrittenPtr,
          nullptr,
        );
        if (ok == 0) {
          final int err = k32.getLastError();
          throw DiscordPipeIOException(
            'WriteFile failed on $_pipeName.',
            win32ErrorCode: err,
          );
        }
        final int written = bytesWrittenPtr.value;
        if (written <= 0) {
          throw DiscordPipeIOException(
            'WriteFile wrote zero bytes on $_pipeName.',
          );
        }
        offset += written;
      }
    });
  }

  @override
  Future<Uint8List> readAvailable() async {
    if (!Platform.isWindows || !isConnected) {
      return Uint8List(0);
    }

    final _Kernel32PipeBindings k32 = _Kernel32PipeBindings.instance;
    return using<Uint8List>((Arena arena) {
      final Pointer<Uint32> totalAvailPtr = arena<Uint32>();
      final int peekOk = k32.peekNamedPipe(
        _handle,
        nullptr,
        0,
        nullptr,
        totalAvailPtr,
        nullptr,
      );

      if (peekOk == 0) {
        final int err = k32.getLastError();
        throw DiscordPipeIOException(
          'PeekNamedPipe failed on $_pipeName.',
          win32ErrorCode: err,
        );
      }

      final int available = totalAvailPtr.value;
      if (available <= 0) {
        return Uint8List(0);
      }

      final int toRead =
          available > _maxReadChunkBytes ? _maxReadChunkBytes : available;
      final Pointer<Uint8> nativeBuf = arena<Uint8>(toRead);
      final Pointer<Uint32> bytesReadPtr = arena<Uint32>();

      final int readOk = k32.readFile(
        _handle,
        nativeBuf,
        toRead,
        bytesReadPtr,
        nullptr,
      );
      if (readOk == 0) {
        final int err = k32.getLastError();
        throw DiscordPipeIOException(
          'ReadFile failed on $_pipeName.',
          win32ErrorCode: err,
        );
      }

      final int count = bytesReadPtr.value;
      if (count <= 0) {
        return Uint8List(0);
      }
      return Uint8List.fromList(nativeBuf.asTypedList(count));
    });
  }

  @override
  Future<void> close() async {
    if (!Platform.isWindows) {
      _handle = _invalidHandleValue;
      _pipeName = null;
      return;
    }

    if (_handle != _invalidHandleValue) {
      final int handleToClose = _handle;
      _handle = _invalidHandleValue;
      _pipeName = null;
      _Kernel32PipeBindings.instance.closeHandle(handleToClose);
    }
  }
}
