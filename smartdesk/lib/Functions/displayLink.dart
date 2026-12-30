import 'dart:async';

import 'package:flutter/foundation.dart';

import 'displayPort.dart';

enum LinkState { disconnected, connecting, connected }

/// The app's connection to the display.
///
/// Checks that a display answers before calling it connected, notices when the
/// cable is unplugged, and connects again by itself when it is back. The last
/// message is kept, and sent once the display can be reached.
class DisplayLink extends ChangeNotifier {
  DisplayLink({
    DisplayPort Function(String name)? openPort,
    List<String> Function()? listPorts,
  })  : _createPort = openPort ?? WindowsDisplayPort.new,
        _listPorts = listPorts ?? listSerialPorts;

  static DisplayLink instance = DisplayLink();

  /// The board answers this with 'connected', followed by a number when its code
  /// is newer than the first version.
  static const pingKey = '4870';

  static const _pings = 3;
  static const _readsPerPing = 40;
  static const _readEvery = Duration(milliseconds: 50);
  static const _checkEvery = Duration(seconds: 2);

  // A full turn of the flaps takes about 8 seconds.
  static const _checksUntilStuck = 10;

  final DisplayPort Function(String name) _createPort;
  final List<String> Function() _listPorts;

  LinkState _state = LinkState.disconnected;
  LinkState get state => _state;

  /// The chosen port, also while it is disconnected.
  String? get portName => _portName;
  String? _portName;

  /// True from the first good connection, so that the app only reconnects to a
  /// port where it has found a display.
  bool _hadDisplay = false;

  int _boardVersion = 1;

  /// The flap the board has been waiting for all this time, counted from 1 at
  /// the left, or null when the display is working.
  int? get stuckFlap => _stuckFlap;
  int? _stuckFlap;
  int _checksWaiting = 0;
  bool _gaveUp = false;
  String _partialLine = '';
  int _lastUnit = 0;
  int _stuckUnit = 0;

  DisplayPort? _port;
  String? _lastMessage;
  Timer? _checker;
  bool _disposed = false;

  // Goes up when a new attempt starts, which tells an older one to stop.
  int _attempt = 0;

  List<String> availablePorts() {
    try {
      return _listPorts();
    } catch (_) {
      return [];
    }
  }

  /// Returns null when connected, or else what went wrong, to show the user.
  Future<String?> connect(String name) async {
    if (name != _portName) _hadDisplay = false;
    _portName = name;
    final attempt = ++_attempt;
    _closePort();
    _setState(LinkState.connecting);
    _checker ??= Timer.periodic(_checkEvery, (_) => _check());

    final port = _createPort(name);
    try {
      port.open();
    } catch (error) {
      debugPrint('Could not open $name: $error');
      _setState(LinkState.disconnected);
      return "Could not open $name. Check that the display is plugged in, and "
          "that no other program, such as the Arduino IDE, is using it.";
    }
    _port = port;

    final answered = await _displayAnswers(port, attempt);
    if (attempt != _attempt) return 'Another connection was started.';
    if (!answered) {
      _closePort();
      _setState(LinkState.disconnected);
      return "$name opened, but no split flap display answered. Check that this "
          "is the right port and that the display has power.";
    }

    _hadDisplay = true;
    _setState(LinkState.connected);
    final message = _lastMessage;
    if (message != null) send(message);
    return null;
  }

  Future<bool> _displayAnswers(DisplayPort port, int attempt) async {
    var reply = '';
    for (var ping = 0; ping < _pings; ping++) {
      if (!port.write(pingKey)) return false;
      for (var i = 0; i < _readsPerPing; i++) {
        await Future<void>.delayed(_readEvery);
        if (attempt != _attempt) return false;
        reply += port.read().toLowerCase();
        final answer = RegExp(r'connected *(\d*)\s*\n').firstMatch(reply);
        if (answer != null) {
          _boardVersion = int.tryParse(answer.group(1)!) ?? 1;
          return true;
        }
      }
    }
    // The first version of the board code only reports on 'the display' while it
    // waits for its flaps.
    if (reply.contains('display')) {
      _boardVersion = 1;
      return true;
    }
    return false;
  }

  /// Sends [message], or keeps it for when the display is back.
  void send(String message) {
    _lastMessage = message;
    if (_state != LinkState.connected) return;
    if (!_port!.write(message)) _drop();
  }

  /// Sends [message] after clearing the display. The board clears it, waits for
  /// the flaps to stop, and then shows the message.
  ///
  /// The first version of the board code can freeze during that wait, so it gets
  /// the message without the clearing.
  void sendAfterClearing(String message) {
    if (_boardVersion >= 2) send('');
    send(message);
  }

  /// Reads what the board says about its flaps. The first version of its code
  /// waits forever for a unit that doesn't stop or doesn't answer.
  void _readReports() {
    var text = _partialLine;
    for (var i = 0; i < 20; i++) {
      final part = _port!.read();
      if (part.isEmpty) break;
      text += part;
    }
    final lines = text.split('\n');
    _partialLine = lines.removeLast();

    var waiting = false;
    for (final line in lines.map((l) => l.trim().toLowerCase())) {
      final unit = RegExp(r'^(\d):-?\d+$').firstMatch(line);
      if (unit != null) {
        _lastUnit = int.parse(unit.group(1)!);
        if (_lastUnit == _stuckUnit && line.endsWith(':0')) _gaveUp = false;
      } else if (line.contains('busy') || line.contains('sleeping')) {
        waiting = true;
      } else if (line.contains('standing still')) {
        waiting = false;
      } else if (line.contains('gave up')) {
        waiting = false;
        _gaveUp = true;
        _stuckUnit = _lastUnit;
      }
    }
    _checksWaiting = waiting ? _checksWaiting + 1 : 0;
    _setStuckFlap(_gaveUp
        ? _stuckUnit + 1
        : _checksWaiting >= _checksUntilStuck
            ? _lastUnit + 1
            : null);
  }

  void _setStuckFlap(int? flap) {
    if (_stuckFlap == flap) return;
    _stuckFlap = flap;
    _notify();
  }

  void _check() {
    final name = _portName;
    if (name == null) return;
    if (_state == LinkState.connected) {
      if (!_port!.isAlive || !availablePorts().contains(name)) {
        _drop();
      } else {
        _readReports();
      }
    } else if (_state == LinkState.disconnected &&
        _hadDisplay &&
        availablePorts().contains(name)) {
      connect(name);
    }
  }

  void _drop() {
    _closePort();
    _setState(LinkState.disconnected);
  }

  void _closePort() {
    _port?.close();
    _port = null;
    _partialLine = '';
    _checksWaiting = 0;
    _gaveUp = false;
    _stuckFlap = null;
  }

  void _setState(LinkState state) {
    if (_state == state) return;
    _state = state;
    _notify();
  }

  void _notify() {
    // Screens send while they are being built, when widgets can't be updated.
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _state = LinkState.disconnected;
    _attempt++;
    _checker?.cancel();
    _closePort();
    super.dispose();
  }
}
