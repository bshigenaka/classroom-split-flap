import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Number of flap units in the display (UNITSAMOUNT in the board code).
const int displayLength = 10;

/// Every character on the flaps (letters[] in the board code). A unit that is
/// sent anything else doesn't move, so it keeps showing its old character.
const String displayCharacters =
    r' ABCDEFGHIJKLMNOPQRSTUVWXYZ$&#0123456789:.-?!';

class ColorPanel {
  const ColorPanel(this.name, this.color);

  final String name;
  final Color color;
}

/// Flaps that are a solid color on the real display. The board still knows them
/// by these characters, so that is what gets typed and sent.
const Map<String, ColorPanel> colorPanels = {
  r'$': ColorPanel('Red', Color(0xFFD62828)),
  '&': ColorPanel('Blue', Color(0xFF1E5BD8)),
  '#': ColorPanel('Yellow', Color(0xFFFFD21F)),
};

enum MessageAlignment { left, center, right }

/// Makes typed or pasted text uppercase, and drops what the flaps can't show.
class DisplayTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String clean(String text) =>
        text.toUpperCase().split('').where(displayCharacters.contains).join();

    final text = clean(newValue.text);
    if (text == newValue.text) return newValue;
    final cursor = newValue.selection.extentOffset;
    final offset = cursor < 0
        ? text.length
        : clean(newValue.text.substring(0, cursor)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Adds the spaces in front of [message] that put it in place on the display.
/// The board fills the rest of the row with spaces.
String alignForDisplay(String message, MessageAlignment alignment) {
  final free = displayLength - message.length;
  if (free <= 0) return message;
  switch (alignment) {
    case MessageAlignment.left:
      return message;
    case MessageAlignment.center:
      return ' ' * (free ~/ 2) + message;
    case MessageAlignment.right:
      return ' ' * free + message;
  }
}

/// The time left on the countdown, such as '05 MINUTES'. '01 MINUTE ' ends in a
/// space, so that it lines up with the others.
String countdownText(int minutes) =>
    '${minutes.toString().padLeft(2, '0')} ${minutes == 1 ? 'MINUTE ' : 'MINUTES'}';
