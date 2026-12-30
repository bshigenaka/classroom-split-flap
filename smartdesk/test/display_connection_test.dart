import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartdesk/Functions/displayLink.dart';
import 'package:smartdesk/model/settingmanager.dart';
import 'package:smartdesk/screens/mainmenu.dart';
import 'package:smartdesk/splash.dart';
import 'package:smartdesk/widgets/connectionBanner.dart';

import 'fake_display.dart';

void main() {
  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  group('connect screen', () {
    Future<FakeDisplay> open(WidgetTester tester) async {
      final display = installFakeDisplay();
      SettingManager.mode = 2;
      await tester.binding.setSurfaceSize(const Size(850, 600));
      await tester.pumpWidget(const MaterialApp(home: Splash()));
      return display;
    }

    Future<void> choose(WidgetTester tester, String port) async {
      await tester.tap(find.text('Select Port'), warnIfMissed: false);
      await wait(tester, 1);
      await tester.tap(find.text(port).last);
      await wait(tester, 1);
      await tester.tap(find.text('Connect'));
      await tester.pump();
    }

    testWithDisplay('opens the app when the display answers', (tester) async {
      await open(tester);
      await choose(tester, 'COM3');
      await wait(tester, 2);
      expect(find.byType(MainMenu), findsOneWidget);
      expect(find.text('CHANGE PORT'), findsNothing);
    });

    testWithDisplay('explains a port where nothing answers, and can try again',
        (tester) async {
      final display = await open(tester);
      display.reply = null;
      await choose(tester, 'COM3');
      expect(find.text('Connecting...'), findsOneWidget);
      await wait(tester, 7);
      expect(find.textContaining('no split flap display answered'),
          findsOneWidget);
      expect(display.isOpen, isFalse);
      expect(tester.takeException(), isNull);

      display.reply = 'connected\r\n';
      await tester.tap(find.text('Ok'));
      await wait(tester, 1);
      await tester.tap(find.text('Connect'));
      await wait(tester, 2);
      expect(find.byType(MainMenu), findsOneWidget);
    });

    testWithDisplay('explains a port that cannot be opened', (tester) async {
      final display = await open(tester);
      await tester.tap(find.text('Select Port'), warnIfMissed: false);
      await wait(tester, 1);
      await tester.tap(find.text('COM3').last);
      await wait(tester, 1);
      display.pluggedIn = false;
      await tester.tap(find.text('Connect'));
      await wait(tester, 1);
      expect(find.textContaining('Could not open COM3'), findsOneWidget);
    });

    testWithDisplay('finds a display plugged in after the app started',
        (tester) async {
      final display = await open(tester);
      display.pluggedIn = false;
      await tester.tap(find.text('Refresh ports'));
      await tester.pump();
      display.pluggedIn = true;
      await tester.tap(find.text('Refresh ports'));
      await tester.pump();
      await choose(tester, 'COM3');
      await wait(tester, 2);
      expect(find.byType(MainMenu), findsOneWidget);
    });
  });

  group('link', () {
    testWithDisplay('waits for a board that is starting up', (tester) async {
      final display = installFakeDisplay()..ignoredPings = 2;
      final link = DisplayLink.instance;
      final result = link.connect('COM3');
      await wait(tester, 5);
      expect(await result, isNull);
      expect(display.pings, 3);
    });

    testWithDisplay('accepts a board that is busy moving its flaps',
        (tester) async {
      installFakeDisplay().reply = 'wait for display to stop\r\n';
      final link = DisplayLink.instance;
      final result = link.connect('COM3');
      await wait(tester, 7);
      expect(await result, isNull);
    });

    testWithDisplay('a newer attempt replaces one that is still going',
        (tester) async {
      final display = installFakeDisplay()..reply = null;
      final link = DisplayLink.instance;
      final first = link.connect('COM3');
      await wait(tester, 1);
      display.reply = 'connected\r\n';
      final second = link.connect('COM3');
      await wait(tester, 1);
      expect(await first, isNotNull);
      expect(await second, isNull);
      expect(link.state, LinkState.connected);
      expect(display.isOpen, isTrue);
    });
  });

  testWithDisplay('a dropped cable is shown, and the display catches up after',
      (tester) async {
    final display = await connectFakeDisplay(tester);
    SettingManager.mode = 2;
    await tester.binding.setSurfaceSize(const Size(850, 600));
    await tester.pumpWidget(const MaterialApp(home: MainMenu()));
    await tester.enterText(find.byType(EditableText), 'one');
    await tester.tap(find.text('send'));
    await tester.pump();
    expect(display.sent, ['   ONE']);

    // Noticed without anything being sent.
    display.pluggedIn = false;
    await wait(tester, 3);
    expect(find.textContaining('Display disconnected'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'two');
    await tester.tap(find.text('send'));
    await wait(tester, 1);
    expect(tester.takeException(), isNull);
    expect(display.sent, ['   ONE']);

    display.pluggedIn = true;
    await wait(tester, 4);
    expect(find.textContaining('Display disconnected'), findsNothing);
    expect(display.sent, ['   ONE', '   TWO']);
  });

  testWithDisplay('a failed send shows the banner even while a screen is built',
      (tester) async {
    final display = await connectFakeDisplay(tester);
    display.pluggedIn = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const ConnectionBanner(),
          Builder(builder: (context) {
            // The clock screen sends the time while it is being built.
            DisplayLink.instance.send('09:00 AM');
            return const SizedBox();
          }),
        ]),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Display disconnected'), findsOneWidget);

    await tester.tap(find.text('CHANGE PORT'));
    await wait(tester, 1);
    expect(find.text('COM1'), findsOneWidget);
    display.pluggedIn = true;
    await tester.tap(find.text('COM1'));
    await wait(tester, 2);
    expect(DisplayLink.instance.portName, 'COM1');
    expect(DisplayLink.instance.state, LinkState.connected);
    expect(display.sent, ['09:00 AM']);
  });

  testWithDisplay('clears first only on a board that cannot freeze doing it',
      (tester) async {
    for (final reply in ['connected 2\r\n', 'connected\r\n']) {
      final display = installFakeDisplay()..reply = reply;
      final link = DisplayLink.instance;
      final result = link.connect('COM3');
      await wait(tester, 1);
      expect(await result, isNull);
      link.sendAfterClearing('ANNA');
      expect(display.sent, reply.contains('2') ? ['', 'ANNA'] : ['ANNA']);
      if (reply.contains('2')) link.dispose();
    }
  });

  testWithDisplay('says so when the board waits too long for a flap',
      (tester) async {
    final display = await connectFakeDisplay(tester);
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ConnectionBanner())));
    display.report = '0:0\r\n1:0\r\n2:1\r\nA unit in the display is busy\r\n';
    await wait(tester, 14);
    expect(find.textContaining('from the left'), findsNothing);
    await wait(tester, 12);
    expect(find.textContaining('Flap 3 from the left'), findsOneWidget);

    display.report = '0:0\r\nDisplay is standing still\r\n';
    await wait(tester, 5);
    expect(find.textContaining('from the left'), findsNothing);
  });

  testWithDisplay('names a flap that the board gave up on', (tester) async {
    final display = await connectFakeDisplay(tester);
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ConnectionBanner())));
    display.report = '0:0\r\n4:1\r\nGave up waiting for the display\r\n5:0\r\n';
    await wait(tester, 9);
    expect(find.textContaining('Flap 5 from the left'), findsOneWidget);
    display.report = '4:1\r\nDisplay is standing still\r\n';
    await wait(tester, 9);
    expect(find.textContaining('Flap 5 from the left'), findsOneWidget);
    display.report = '4:0\r\nDisplay is standing still\r\n';
    await wait(tester, 9);
    expect(find.textContaining('from the left'), findsNothing);
  });
}
