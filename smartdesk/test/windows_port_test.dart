@TestOn('windows')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:smartdesk/Functions/displayPort.dart';

/// Runs the real Windows serial code, as far as that goes without a board.
void main() {
  test('lists the ports', () {
    expect(listSerialPorts(), everyElement(startsWith('COM')));
  });

  test('a port that does not exist can be tried again and again', () {
    final port = WindowsDisplayPort('COM250');
    for (var i = 0; i < 3; i++) {
      expect(port.open, throwsException);
      expect(port.isAlive, isFalse);
      expect(port.write('HI'), isFalse);
      expect(port.read(), '');
      port.close();
    }
  });
}
