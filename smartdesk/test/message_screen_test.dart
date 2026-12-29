import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinput/pinput.dart';
import 'package:smartdesk/Functions/displayText.dart';
import 'package:smartdesk/widgets/screentwo.dart';

import 'fake_display.dart';

void main() {
  late FakeDisplay port;

  Future<void> open(WidgetTester tester) async {
    port = await connectFakeDisplay(tester);
    await tester.binding.setSurfaceSize(const Size(850, 600));
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ScreenTwo())));
    await tester.pump();
  }

  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  test('the character set matches the board code', () {
    final code = File('../SplitFlap_Code_NodeMCU/SplitFlap_Code.ino')
        .readAsStringSync();
    final list = RegExp(r'letters\[\] = \{(.*)\};').firstMatch(code)!.group(1)!;
    final onBoard =
        RegExp("'(.)'").allMatches(list).map((m) => m.group(1)).join();
    expect(displayCharacters, onBoard);
    expect(code, contains('UNITSAMOUNT $displayLength '));
  });

  test('one minute left is singular, and takes up the same space', () {
    expect(countdownText(2), '02 MINUTES');
    expect(countdownText(1), '01 MINUTE ');
    for (var minutes = 1; minutes < 100; minutes++) {
      expect(countdownText(minutes), hasLength(displayLength));
    }
  });

  testWithDisplay('accepts every flap character and nothing else', (tester) async {
    await open(tester);
    for (var i = 0; i < displayCharacters.length; i += 10) {
      final end = (i + 10).clamp(0, displayCharacters.length);
      final part = displayCharacters.substring(i, end);
      await tester.enterText(find.byType(EditableText), part);
      expect(typed(tester), part);
    }
    await tester.enterText(find.byType(EditableText), "hi, @bob%*'(é)");
    expect(typed(tester), 'HI BOB');
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWithDisplay('Enter and the send button both use the alignment',
      (tester) async {
    await open(tester);
    final cases = {
      Icons.format_align_left: 'hey you',
      Icons.format_align_center: ' HEY YOU',
      Icons.format_align_right: '   HEY YOU',
    };
    for (final entry in cases.entries) {
      port.sent.clear();
      await tester.tap(find.byIcon(entry.key));
      await tester.enterText(find.byType(EditableText), 'hey you');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(typed(tester), 'HEY YOU');
      await tester.tap(find.text('send'));
      await tester.pump();
      expect(typed(tester), '');
      expect(port.sent, List.filled(2, entry.value.toUpperCase()));
    }
    await tester.pump(const Duration(seconds: 1));
  });

  testWithDisplay('Enter works with a full row, and keeps the focus',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), 'good day 1234');
    await tester.pump();
    for (var i = 1; i <= 2; i++) {
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(port.sent, List.filled(i, 'GOOD DAY 1'));
    }

    port.sent.clear();
    await tester.enterText(find.byType(EditableText), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(port.sent, isEmpty);
  });

  testWithDisplay('the spacebar leaves a blank flap anywhere in a message',
      (tester) async {
    await open(tester);

    // Types like a Windows keyboard: a key press reaches the text field only
    // when no shortcut in the app has taken it.
    Future<void> type(String text) async {
      for (final char in text.split('')) {
        if (char == ' ') {
          expect(await tester.sendKeyEvent(LogicalKeyboardKey.space), isFalse,
              reason: 'the spacebar was taken by a shortcut');
        }
        final now = typed(tester) + char;
        tester.testTextInput.updateEditingValue(TextEditingValue(
            text: now,
            selection: TextSelection.collapsed(offset: now.length)));
        await tester.pump();
      }
    }

    await tester.tap(find.byIcon(Icons.format_align_left));
    for (final message in ['A B', ' AB', 'A  B', 'A B C D E ', '   ']) {
      port.sent.clear();
      await tester.showKeyboard(find.byType(EditableText));
      await type(message);
      expect(typed(tester), message);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.tap(find.text('send'));
      await tester.pump();
      expect(port.sent, [message, message]);
    }
    await tester.pump(const Duration(seconds: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWithDisplay('color characters show as color panels, and are sent unchanged',
      (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.format_align_left));
    await tester.enterText(find.byType(EditableText), r'A$&# B$');
    await tester.pump(const Duration(seconds: 1));

    // Each panel must sit exactly on the box of the character it stands for.
    final boxes = find.descendant(
        of: find.byType(Pinput), matching: find.byType(AnimatedContainer));
    expect(boxes, findsNWidgets(displayLength));
    Iterable<Rect> panels(String name) => tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where((box) =>
            box.decoration is BoxDecoration &&
            (box.decoration as BoxDecoration).color ==
                colorPanels.values.firstWhere((p) => p.name == name).color)
        .map((box) => tester.getRect(find.byWidget(box)))
        .where((rect) => rect.width > 16); // Leaves out the key.
    expect(panels('Blue'), [
      tester.getRect(boxes.at(1)),
      tester.getRect(boxes.at(6)),
    ]);
    expect(panels('Red'), [tester.getRect(boxes.at(2))]);
    expect(panels('Yellow'), [tester.getRect(boxes.at(3))]);

    await tester.tap(find.text('send'));
    await tester.pump(const Duration(seconds: 1));
    expect(port.sent, [r'A$&# B$']);
    expect(panels('Blue'), isEmpty);
  });
}
