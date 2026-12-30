//checks for new message to show

void showNewData(String message) {
  if (writtenLast != message) {
    showMessage(message, convertSpeed(speedslider));
  }
  writtenLast = message;
}

//push message to units

void showMessage(String message, int flapSpeed) {

  //Format string per alignment choice
  if (alignment == "default") {
    message = defaultString(message);
  }

#ifdef deviceConnected 

    // wait while display is still moving
    
    // but never forever: a unit that is stuck must not stop all later messages

    unsigned long waitStart = millis();
    while (isDisplayMoving()) {
      if (millis() - waitStart > MAXWAITTIME) {
        Serial.println("Gave up waiting for the display");
        break;
      }
  //#ifdef serial
      Serial.println("wait for display to stop");
  //#endif
      delay(500);
    }
    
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
      writeToUnit(i, currentLetterPosition, flapSpeed);
    }
  }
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

//--------------checks if unit in display is currently moving

bool isDisplayMoving() {
  //Request all units moving state and write to array
  for (int i = 0; i < UNITSAMOUNT; i++) {
    displayState[i] = checkIfMoving(i);
    if (displayState[i] == 1) {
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
      //wake the unit up, and give it time to do so
      Wire.beginTransmission(address);
      Wire.endTransmission();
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
