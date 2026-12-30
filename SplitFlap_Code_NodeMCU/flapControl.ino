//checks for new message to show

void showNewData(String message) {
  if (writtenLast != message) {
    showMessage(message);
  }
  writtenLast = message;
}

//push message to units

void showMessage(String message) {

  //Format string per alignment choice
  if (alignment == "default") {
    message = defaultString(message);
  }

#ifdef deviceConnected 

    // wait while display is still moving, for at most MAXWAITTIME

    while (!displayReady) {
      updateDisplay();
      delay(10);
    }

    // units that stand still are asleep, and lose a letter that is sent to them. Checking them wakes them up

    isDisplayMoving();

#endif

  //Serial.println(message);
  for (int i = 0; i < UNITSAMOUNT; i++) {
    char currentLetter = message[i];
    int currentLetterPosition = translateLettertoInt(currentLetter);
#ifdef serial
    Serial.print("Unit Nr.: ");
    Serial.print(i);
    Serial.print(" Letter: ");
    Serial.print(message[i]);
    Serial.print(" Letter position: ");
    Serial.println(currentLetterPosition);
#endif

    //only write to unit if char exists in letter array
    if (currentLetterPosition != -1) {
      sentLetters[i] = currentLetterPosition;
    }
  }

  sendLetters();
  messageTime = millis();
  stoppedChecks = 0;
  displayReady = false;
}

//sends each unit its letter. A unit that already has it does nothing

void sendLetters() {
  for (int i = 0; i < UNITSAMOUNT; i++) {
    if (sentLetters[i] != -1) {
      writeToUnit(i, sentLetters[i], FLAPSPEED);
    }
  }
  sendTime = millis();
}

//translates char to letter position
int translateLettertoInt(char letterchar) {
  for (int i = 0; i < FLAPAMOUNT; i++) {
    if (letterchar == letters[i]) {
      return i;
    }
  }
  return -1;
}

//write letter position and speed in rpm to single unit

void writeToUnit(int address, int letter, int flapSpeed) {
  int sendArray[2] = {letter, flapSpeed}; //Array with values to send to unit

  for (int attempt = 0; attempt < UNITTRIES; attempt++) {
    Wire.beginTransmission(address);

    //Write values to send to slave in buffer
    for (unsigned int i = 0; i < sizeof sendArray / sizeof sendArray[0]; i++) {
#ifdef serial
      Serial.print("sendArray: ");
      Serial.println(sendArray[i]);
#endif
      Wire.write(sendArray[i]);
    }
    if (Wire.endTransmission() == 0) { //send values to unit
      return;
    }
    delay(UNITWAKETIME);
  }
}

#ifdef deviceConnected

//--------------follows the flaps until they have stopped

void updateDisplay() {
  if (displayReady || millis() - checkTime < CHECKTIME) {
    return;
  }
  checkTime = millis();

  if (millis() - messageTime > MAXWAITTIME) {
    for (int i = 0; i < UNITSAMOUNT; i++) {
      stuckUnits[i] = checkIfMoving(i) == 1;
      if (stuckUnits[i]) {
        Serial.println("Gave up waiting for the display");
      }
    }
    displayReady = true;
    return;
  }

  //A unit can fall asleep before it shows its letter, or miss the letter while it sleeps
  if (millis() - sendTime >= RESENDTIME) {
    sendLetters();
  }

  stoppedChecks = isDisplayMoving() ? 0 : stoppedChecks + 1;
  if (stoppedChecks >= STOPPEDCHECKS && millis() - messageTime >= MINWAITTIME) {
    displayReady = true;
  }
}

//--------------checks if unit in display is currently moving

bool isDisplayMoving() {
  //Request all units moving state and write to array
  for (int i = 0; i < UNITSAMOUNT; i++) {
    displayState[i] = checkIfMoving(i);
    if (displayState[i] == 0) {
      stuckUnits[i] = false;
    }
    if (displayState[i] == 1 && !stuckUnits[i]) {
//#ifdef serial
      Serial.println("A unit in the display is busy");
//#endif
      return true;

    }

    //--------a unit that does not answer is not waited for, or the display would freeze
  }
//#ifdef serial
  Serial.println("Display is standing still");
//#endif
  return false;
}

//------------checks if single unit is moving

int checkIfMoving(int address) {
  int active = -1;
  for (int attempt = 0; attempt < UNITTRIES && active == -1; attempt++) {
    if (attempt > 0) {
      //The request wakes the unit up, so give it time to do so. Never send it an
      //empty message, because it takes that as a random letter
      delay(UNITWAKETIME);
    }
    Wire.requestFrom(address, ANSWERSIZE, 1);
    active = Wire.read();
  }
//#ifdef serial
  Serial.print(address);
  Serial.print(":");
  Serial.print(active);
  Serial.println();
//#endif
  return active;
}
#endif
