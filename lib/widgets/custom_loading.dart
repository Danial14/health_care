import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class CustomLoading extends StatelessWidget {
  const CustomLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Lottie.asset("assets/lottie/health.json", width: 400, height: 400, fit: BoxFit.fill);
  }
}
