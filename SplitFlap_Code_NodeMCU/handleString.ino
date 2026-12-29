//aligns string Characters with the application Input

String defaultString(String message) {

  int setSpaceAmount = (UNITSAMOUNT - message.length());
  for (int i = 0; i < setSpaceAmount; i++) {
    message = message + " ";
  }

  message = cleanString(message);

  return message;
}

//converts input string to uppercase

String cleanString(String message) {
  message.toUpperCase();
  return message;
}

// MAP Slider speed from percentage to 1 - 12

int convertSpeed(String speedSlider) {
  int speedSliderInt;
  speedSliderInt = speedSlider.toInt();
  speedSliderInt = map(speedSliderInt, 1, 100, MINSPEED, MAXSPEED);
  return speedSliderInt;
}
