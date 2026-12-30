import 'package:flutter_test/flutter_test.dart';
import 'package:smartdesk/Functions/displayLink.dart';
import 'package:smartdesk/Functions/displayPort.dart';

/// Stands in for the board and its serial port. [sent] holds the messages that
/// reached the board, without the pings.
class FakeDisplay implements DisplayPort {
  final sent = <String>[];
  int pings = 0;

  bool pluggedIn = true;

  /// What the board says to a ping. Null for a device that isn't a display.
  String? reply = 'connected 2\r\n';

  /// What the board says every time it is read.
  String report = '';

  /// Pings that get lost, as while the board starts up.
  int ignoredPings = 0;

  bool isOpen = false;
  String _incoming = '';
  bool _reported = false;

  List<String> ports() => ['COM1', if (pluggedIn) 'COM3'];

  @override
  void open() {
    if (!pluggedIn) throw Exception('COM3 is not available');
    if (isOpen) throw Exception('Port has been opened');
    isOpen = true;
  }

  @override
  bool write(String text) {
    if (!pluggedIn || !isOpen) return false;
    if (text != DisplayLink.pingKey) {
      sent.add(text);
    } else if (++pings > ignoredPings) {
      _incoming += reply ?? '';
    }
    return true;
  }

  @override
  String read() {
    final text = _incoming;
    _incoming = _reported ? '' : report;
    _reported = !_reported;
    return text;
  }

  @override
  bool get isAlive => pluggedIn && isOpen;

  @override
  void close() => isOpen = false;
}

/// Points the app at a new fake display on COM3, without connecting to it.
FakeDisplay installFakeDisplay() {
  final display = FakeDisplay();
  DisplayLink.instance =
      DisplayLink(openPort: (_) => display, listPorts: display.ports);
  return display;
}

Future<FakeDisplay> connectFakeDisplay(WidgetTester tester) async {
  final display = installFakeDisplay();
  final link = DisplayLink.instance;
  final result = link.connect('COM3');
  await tester.pump(const Duration(milliseconds: 100));
  expect(await result, isNull);
  return display;
}

/// A widget test that closes the connection at its end. A tear down would run
/// too late, after the check for timers that are still going.
void testWithDisplay(String description, WidgetTesterCallback body,
    {TestVariant<Object?> variant = const DefaultTestVariant()}) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      DisplayLink.instance.dispose();
    }
  }, variant: variant);
}
