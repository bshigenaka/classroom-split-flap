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

  /// The board answers this with 'connected'.
  static const pingKey = '4870';

  // The board waits 1 second for more text before it reads a message. Pings any
  // closer together would run into one, and be shown on the display.
  static const _pings = 3;
  static const _readsPerPing = 40;
  static const _readEvery = Duration(milliseconds: 50);
  static const _checkEvery = Duration(seconds: 2);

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
        // While its flaps are moving the board reports on 'the display' instead.
        if (reply.contains('connected') || reply.contains('display')) {
          return true;
        }
      }
    }
    return false;
  }

  /// Sends [message], or keeps it for when the display is back.
  void send(String message) {
    _lastMessage = message;
    if (_state != LinkState.connected) return;
    if (!_port!.write(message)) _drop();
  }

  void _check() {
    final name = _portName;
    if (name == null) return;
    if (_state == LinkState.connected) {
      if (!_port!.isAlive || !availablePorts().contains(name)) _drop();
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
  }

  void _setState(LinkState state) {
    if (_state == state) return;
    _state = state;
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
