import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hackathon_health_care_app/views/features/general_physician_feature.dart';

import '../views/trash_detector_view.dart';



enum HomeType{
  aiCityCleaner,
  aiGeneralPhysician
}

extension MyHomeType on HomeType{
  String get title{
    return switch(this){
      HomeType.aiGeneralPhysician => "Ai General Physician",
      HomeType.aiCityCleaner => "Ai City Cleaner",
    };
  }
  String get lottie{
    return switch(this){
      HomeType.aiGeneralPhysician => "heart",
      HomeType.aiCityCleaner => "health",
    };
  }
  bool get leftAlign{
    return switch(this){
      HomeType.aiCityCleaner => false,
      HomeType.aiGeneralPhysician => false
    };
  }
   get onTap{
    return switch(this){
      HomeType.aiGeneralPhysician => () => Get.to(()=>GeneralPhysicianFeature()) ,
      HomeType.aiCityCleaner => () => Get.to(()=>TrashDetectionView()),
    };
  }
}