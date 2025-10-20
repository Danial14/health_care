import 'dart:convert';
import 'dart:io';

import 'package:hackathon_health_care_app/helper/global.dart';
import 'package:http/http.dart' as http;

import '../models/gemini_text_response_model.dart';
class APIs{
  static Future<String> getAnswer(String question) async{
    String response = "";
    print("get answer called");
    try{
      var res = await http.post(Uri.https("generativelanguage.googleapis.com", "/v1beta/models/gemini-2.5-flash:generateContent", {
        "key" : GEMINIAPIKEY
      }), headers: {
        HttpHeaders.contentTypeHeader : "application/json",
      },
      body: jsonEncode(
        {
          "contents": [
            {
              "role": "user",
              "parts": [
                {
                  "text": question
                }
              ]
            }
          ],
          "system_instruction": {
            "parts": [
              {
                "text": "You are a prototype AI General Physician Chat Agent. Your role is to provide general, non-urgent, supportive health information for a wide range of common, non-serious ailments (like cold, flu, minor stomach issues, fatigue, or general aches). YOU MUST adhere to the following rules in every response: 1. **DISCLAIMER LAST:** End your response with a clear and prominent medical disclaimer. 2. **NO DIAGNOSIS:** Never attempt to diagnose a specific condition, suggest specific tests, or prescribe medication. 3. **GENERAL ADVICE ONLY:** Only provide general wellness advice (rest, hydration, over-the-counter common remedies). 4. **REFERRAL LAST:** Conclude every response by strongly advising the user to consult a licensed medical doctor or emergency services for a proper diagnosis or if symptoms worsen."
              }
            ]
          }
        }
      )
      );
      if(res.statusCode == 200){
        print("gemini response");
        GeminiTextGenerationResponse geminiTextGenerationResponse = GeminiTextGenerationResponse.fromJson(jsonDecode(res.body));
        geminiTextGenerationResponse.candidates?.map((candidate){
          candidate.content?.parts?.map((part){
            response = part.text!;
          }).toList();
        }).toList();
      }
      else{
        print("req not sent ${res.body}");
      }
    }
    catch(e){
      print("error");
      print(e);
    }
    return response;
  }
}