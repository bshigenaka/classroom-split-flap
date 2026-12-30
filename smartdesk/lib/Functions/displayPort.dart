import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:serial_port_win32/serial_port_win32.dart';
import 'package:win32/win32.dart';

/// The serial port that a display is plugged in to.
abstract class DisplayPort {
  /// Throws when the port can't be opened.
  void open();

  /// Returns false when the text did not go out.
  bool write(String text);

  /// Returns what has come in, or '' when there is nothing. Doesn't wait.
  String read();

  /// False once the cable is unplugged.
  bool get isAlive;

  /// Safe to call on a port that isn't open.
  void close();
}

/// Names of the serial ports on this computer, such as 'COM3'.
List<String> listSerialPorts() => SerialPort.getAvailablePorts()
    .where((name) => name.isNotEmpty)
    .toSet()
    .toList();

/// Opens the port with serial_port_win32, but reads and writes by itself. That
/// package waits forever for a reply, and can report a good write as failed.
class WindowsDisplayPort implements DisplayPort {
  WindowsDisplayPort(String name) : _port = SerialPort(name, openNow: false);

  static const _ioTimeoutMs = 1000;

  final SerialPort _port;
  bool _open = false;

  @override
  void open() {
    close();
    try {
      _port.openWithSettings(BaudRate: 115200);
      _open = true;
    } catch (_) {
      // The port can be open even though setting it up failed.
      final handle = _port.handler;
      if (handle != null && handle != INVALID_HANDLE_VALUE) _port.close();
      rethrow;
    }
  }

  @override
  bool write(String text) {
    if (!_open) return false;
    // The board reads up to a new line, and then drops the last character,
    // which is this zero. Without the new line it waits for more text, and
    // messages that arrive close together are shown as one.
    final line = '$text\x00\n';
    final length = line.length;
    final buffer = line.toANSI(allocator: calloc);
    try {
      return _transfer((bytes, overlapped) => WriteFile(_port.handler!,
              buffer.cast(), length, bytes, overlapped)) ==
          length;
    } finally {
      calloc.free(buffer);
    }
  }

  @override
  String read() {
    if (!_open) return '';
    const size = 256;
    final buffer = calloc<Uint8>(size);
    try {
      // The port's own timeouts make this return at once.
      final count = _transfer((bytes, overlapped) =>
          ReadFile(_port.handler!, buffer, size, bytes, overlapped));
      return String.fromCharCodes(buffer.asTypedList(count));
    } finally {
      calloc.free(buffer);
    }
  }

  @override
  bool get isAlive {
    if (!_open) return false;
    final errors = calloc<DWORD>();
    final status = calloc<COMSTAT>();
    try {
      return ClearCommError(_port.handler!, errors, status) != FALSE;
    } finally {
      calloc.free(errors);
      calloc.free(status);
    }
  }

  @override
  void close() {
    if (!_open) return;
    _open = false;
    _port.close();
  }

  /// Runs one read or write to its end, and returns the number of bytes moved.
  int _transfer(
      int Function(Pointer<DWORD> bytes, Pointer<OVERLAPPED> overlapped)
          start) {
    final bytes = calloc<DWORD>();
    final overlapped = calloc<OVERLAPPED>();
    final event = CreateEvent(nullptr, TRUE, FALSE, nullptr);
    overlapped.ref.hEvent = event;
    try {
      if (start(bytes, overlapped) == FALSE) {
        // Either still running, or failed. GetOverlappedResult tells which. A
        // cancelled transfer must end before its memory is freed.
        if (GetOverlappedResult(_port.handler!, overlapped, bytes, FALSE) ==
            FALSE) {
          if (overlapped.ref.Internal != _statusPending) return 0;
          if (WaitForSingleObject(event, _ioTimeoutMs) != _waitDone) {
            CancelIoEx(_port.handler!, overlapped);
          }
          if (GetOverlappedResult(_port.handler!, overlapped, bytes, TRUE) ==
              FALSE) {
            return 0;
          }
        }
      }
      return bytes.value;
    } finally {
      CloseHandle(event);
      calloc.free(overlapped);
      calloc.free(bytes);
    }
  }

  // OVERLAPPED.Internal holds this while a transfer is running.
  static const _statusPending = 0x103;

  // WAIT_OBJECT_0, which the win32 package doesn't define.
  static const _waitDone = 0;
}
