After building the amazing split flap display project by David Kingsman (found at https://www.printables.com/model/69464-split-flap-display), I realized I wanted to do more than display the time and date and some random messages on it. I started thinking about the incredible possibilities of hanging it in my middle-school STEM classroom and displaying some very useful information. For example, the ability to have the display count down in real time until a designated cleanup time near the end of every class period would be invaluable. So, as someone who hasn't put enough work into learning how to code, I set out to find a partner to get this project off the ground.

I turned to Fiverr to find someone to help me write an app that would make the display more useful in my classroom. The developer I worked with was tremendously patient and professional and deserves a lot of credit for the final design of the app. Shiyaamm can be found at @purealpha at Fiverr.com.

Another roadblock is that I am not allowed to put devices on my school's wifi, so I needed a way to hardwire the display to my Win 11 machine.

This app pairs with the display to accomplish the following:
- Display the current time or date based on the computer's internal clock
- Display custom messages on demand (I have replaced $, &, and # in the display with red, blue, and yellow flaps)
- Select a random student name from a class list
- Most importantly, provide a countdown clock that counts down until it is time to clean up. It calculates this time based on the current clock, a provided end to the class period, and a customizable number of minutes set aside for cleanup. I can't live without this.

To utilize this app with the original split flap display, you need to acquire a NodeMCU (ESP-12E Module) and upload the provided SplitFlap_Code.ino using Arduino IDE. The desktop app is called Smartdesk (named by Shiyaamm) and connects to the NodeMCU via USB cable.
I mounted the NodeMCU on the inside back cover of the display, pushed to the upper corner so I could cut a slot in the case for the USB port.

Three wires are needed for the NodeMCU, after building the display via David Kingsman's instructons:
- Run a wire from the D1 port on the NodeMCU to the SDA port on Unit 1 of the display.
- Run a wire from the D2 port on the NodeMCU to the SCL port on Unit 1 of the display.
- Tie a GND on the NodeMCU into the ground wire from the 12V power supply.

Please look for an improved system in v1.5. My deepest thanks to David Kingsman for his original design and to Shiyaamm for helping a hapless, overstretched teacher to create the one thing in my classroom I cannot live without. I also want to apologize to Shiyaamm for taking so long to publicly release our work. It's been over three years, but this is what happens to teachers when they bite off more than they can chew!
