/*
 * In this updated version of the code for the Split Flap device, we have transitioned from the previous WiFi portal control, 
 * originally developed by dave19171, to be controlled by SPLITFLAP Windows application. This modification 
 * enhances the user experience and provides Newer features over the device's functionality.  
 * 
 * Code modified by VIRAJ
 */

#include <Wire.h>

/* Device Initial Configuration Parameters */

#define ANSWERSIZE 1             //Size of unit's request answer
#define UNITSAMOUNT 10           //Amount of connected units !IMPORTANT!
#define FLAPAMOUNT 45            //Amount of Flaps in each unit
#define MINSPEED 1               //min Speed
#define MAXSPEED 12              //max Speed
#define MAXWAITTIME 15000        //longest wait in ms for the flaps to stop before showing the next message anyway
#define UNITTRIES 3              //times to try a unit that does not answer, such as one that is asleep
#define UNITWAKETIME 20          //ms to give a unit to wake up before trying again

//#define serial //uncomment for serial debug messages, no serial messages if this whole line is a comment!                   ###   DISABLES I2C DEBUGGER   ###

#define deviceConnected //uncomment IF the device is connected , Else Keep it commented Or I2C error msges Appears!           ###   DISABLES I2C CALLBACK   ###

const char letters[] = {' ', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', '$', '&', '#', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', ':', '.', '-', '?', '!'};

int displayState[UNITSAMOUNT];
String writtenLast;
unsigned long previousMillis = 0;

String alignment =  "default";    // Set DEVICE Allignments to default - Settings are controlled by the application
String speedslider =     "70";    // Slider Speed Settings
String devicemode =    "text";    // TEXT MODE to Work with the Application


// Stores the Serial Console Data
String inputData;

// VALUE to PING APPLICATION

String pingKey = "4870";

void setup() {

  // Serial port Initiates Communication with the Desktop Application

  Serial.begin(115200);

  Wire.begin(D1, D2); //For NodeMCU I2C communication - MASTER NODE

#ifdef serial
  Serial.println("Device started");
#endif

}

void loop() {

  if (Serial.available() > 0)                      // Waiting for serial from application
  {
    inputData = Serial.readStringUntil('\n');

    // Remove the last character from received data - Filterring from Serial Communication

    if (inputData.length() > 0) {
      inputData = inputData.substring(0, inputData.length() - 1);
    }

    if (inputData == pingKey)             // KEY Value for PING
    {
      // The number tells the application what this code can do. 2 = never waits forever for a unit
      Serial.println(F("connected 2"));    // <------------- Prints the serial received MSG (Ping & Debugging)
    }

    else                                 // If not PING key Process the Data and send to device 
    {
#ifdef serial
      Serial.println(inputData);         // <------------- Prints the serial received MSG (Debugging)
#endif

      showNewData(inputData);               // Pass the values for the Printing functions in SPLITFLAP
    }
  }
}
