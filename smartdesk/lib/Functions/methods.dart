import 'package:intl/intl.dart';

import 'displayLink.dart';

void sendReading(String message) {
  print(message);
  DisplayLink.instance.send(message);
}
enum ScreenOneMode { time, date }

String getTimeFormate(String time){

  DateFormat format = DateFormat('h:mm a');
  DateTime givenDateTime = format.parse(time);

  return givenDateTime.toString();
}