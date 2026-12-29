import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';


import '../Functions/displayText.dart';
import '../Functions/methods.dart';

class ScreenTwo extends StatefulWidget {
  const ScreenTwo({Key? key}) : super(key: key);

  @override
  State<ScreenTwo> createState() => _ScreenTwoState();
}


class _ScreenTwoState extends State<ScreenTwo> {
  TextEditingController controller1  = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  MessageAlignment alignment = MessageAlignment.center;

  void _send() {
    sendReading(alignForDisplay(controller1.text, alignment));
  }

  void _handleEnterKeyPressed(String value) {
    if (controller1.text.isNotEmpty) _send();
    // Submitting takes the focus away, so give it back to keep typing.
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    controller1.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(

      width: 90.0,
      height:80,
      textStyle: const TextStyle(
        fontSize: 35,
        color: Colors.white,
        fontWeight: FontWeight.bold
      ),
      decoration: BoxDecoration(
        color: Color.fromARGB(255, 27, 27, 27),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.black,),


      ),
    );
    return SizedBox(
        width: 700,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text('Type Your message here',style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
            )
            ),
            SizedBox(height: 30,),
            Pinput(
              onSubmitted: _handleEnterKeyPressed,
              // Otherwise Enter does nothing once all the flaps are filled in.
              closeKeyboardWhenCompleted: false,
              keyboardType: TextInputType.text,
              cursor: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(

                    margin: const EdgeInsets.only(bottom: 9),
                    width: 35,
                    height: 4,
                    color: Colors.white,
                  ),
                ],
              ),
              errorTextStyle: TextStyle(fontSize: 15,color: Colors.red),

              length: displayLength,

              controller: controller1,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                DisplayTextFormatter(),
              ],

              focusNode: _focusNode,
              autofocus: true,
              androidSmsAutofillMethod:
              AndroidSmsAutofillMethod.smsUserConsentApi,
              // listenForMultipleSmsOnAndroid: true,
              defaultPinTheme: defaultPinTheme,
              mouseCursor: MouseCursor.defer,



              hapticFeedbackType: HapticFeedbackType.lightImpact,

              validator: (value){
                if(value!.isEmpty){
                  return "Please type a message";
                }


                // return null;
              },

              followingPinTheme: defaultPinTheme,

              submittedPinTheme: defaultPinTheme,
              errorPinTheme: defaultPinTheme.copyBorderWith(
                border: Border.all(color: Colors.redAccent),
              ),
            ),
            SizedBox(height: 15,),
            Text('Letters, numbers, spaces and  \$ & # : . - ? !'),
            SizedBox(height: 35,),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.black, // Set the border color
                      width: 2.0, // Set the border width
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor:alignment == MessageAlignment.left? Colors.black:Colors.white,
                    child: IconButton(
                      icon: Icon(
                        Icons.format_align_left,
                        color: alignment == MessageAlignment.left? Colors.white:Colors.black,
                      ),
                      onPressed: () {
                        setState(() {
                          alignment = MessageAlignment.left;
                        });

                      },
                    ),
                  ),
                ),
              ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black, // Set the border color
                        width: 2.0, // Set the border width
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor:alignment == MessageAlignment.center? Colors.black:Colors.white,
                      child: IconButton(
                        icon: Icon(
                          Icons.format_align_center,
                          color: alignment == MessageAlignment.center? Colors.white:Colors.black,
                        ),
                        onPressed: () {
                          setState(() {
                            alignment = MessageAlignment.center;
                          });
                        },
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black, // Set the border color
                        width: 2.0, // Set the border width
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor:alignment == MessageAlignment.right? Colors.black:Colors.white,
                      child: IconButton(
                        icon: Icon(
                          Icons.format_align_right,
                          color: alignment == MessageAlignment.right? Colors.white:Colors.black,
                        ),
                        onPressed: () {
                          setState(() {
                            alignment = MessageAlignment.right;
                          });
                        },
                      ),
                    ),
                  ),
                ),
            ],),
            SizedBox(height: 20,),
            SizedBox(
              height: 45,
              width: 240,
              child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                  ),
                  onPressed: (){
                    _send();
                         setState(() {
                           controller1.clear();
                         });



              }, child: Text('send',style: TextStyle(color: Colors.white),)),
            )

          ],
        ),
    );
  }
}
