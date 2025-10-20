import 'package:flutter/material.dart';
import 'package:hackathon_health_care_app/controllers/chat_controller.dart';
import 'package:hackathon_health_care_app/widgets/message_card.dart';
import "package:get/get.dart";

class GeneralPhysicianFeature extends StatefulWidget {
  const GeneralPhysicianFeature({super.key});
  @override
  State<GeneralPhysicianFeature> createState() {
    return _GeneralPhysicianFeatureState();
  }
}

class _GeneralPhysicianFeatureState extends State<GeneralPhysicianFeature>{
  final _chatController = ChatController();
  @override
  Widget build(BuildContext context) {

    print("build chatbot feature");
    Size size = MediaQuery.of(context).size;
    return Scaffold(
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Row(
            children: [
              SizedBox(width: 10,),
              Expanded(child: TextFormField(
                /*style: TextStyle(
                  color: Colors.white
                ),*/
                textAlign: TextAlign.center,
                controller: _chatController.textController,
                onTapOutside: (e){
                  FocusScope.of(context).unfocus();
                },
                decoration: InputDecoration(
                  isDense : true,
                  fillColor: Colors.white,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(50))
                  ),
                  hintText: "Ask me something",
                  //hintStyle: TextStyle(color: Colors.white)
                ),
              ),
              ),
              const SizedBox(
                width: 8,
              ),
              CircleAvatar(
                radius: 24,
                child: IconButton(onPressed: _chatController.askQuestion, icon: Icon(
                  Icons.rocket_launch,
                  size: 28,
                  color: Colors.white,
                )),
                backgroundColor: Colors.blue,
              )
            ],
        ),
      ),
        appBar : AppBar(
            title : const Text("Chat with AI Assistant")
        ),
        body : Obx(
            () => Column(
              children: [
                Container(
                  width: size.width * 0.8,
                  height: size.height * 0.25,
                  decoration: BoxDecoration(
                      color: const Color(0xFF800000),
                      borderRadius: BorderRadius.circular(20)
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.warning,
                              color: Colors.yellow,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Important Medical Disclaimer",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Text("AI Doctor is not a professional medical service. Information provided is for general guidance only and should not replace consultation with a qualified doctor. In case of emergency, please seek immediate medical help.",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: _chatController.scrollController,
                    physics: BouncingScrollPhysics(),
                    padding: EdgeInsets.only(
                      top: size.height * .02,
                      bottom: size.width * .01
                    ),
                    itemBuilder : (context, position){
                      print("ListView build");
                      if(position == _chatController.messages.length - 1) {
                        Widget messageCard = MessageCard(
                            message: _chatController.messages[position], ChatController.isFirstTimeAnimating
                        );
                        ChatController.isFirstTimeAnimating = false;
                        return messageCard;
                      }
                      else{
                        return MessageCard(
                            message: _chatController.messages[position], false
                        );
                      }
                    },
                    itemCount: _chatController.messages.length,
                            ),
                ),
              ],
            ),
        )
    );
  }
}
