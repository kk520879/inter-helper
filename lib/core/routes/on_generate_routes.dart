import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:interview_aid/core/routes/named_routes.dart';
import 'package:interview_aid/cubits/speech_recognition_cubit/speech_recognition_cubit.dart';
import 'package:interview_aid/cubits/speech_text_cubit/speech_text_cubit.dart';
import 'package:interview_aid/feed_screens/formal_interview_screen.dart';
import 'package:interview_aid/feed_screens/home_screen.dart';

import 'package:interview_aid/feed_screens/profile_screen.dart';
import 'package:interview_aid/feed_screens/response_screen.dart';

class GeneratedRoutes {
  static Route generateRoutes(RouteSettings routeSettings) {
    log("Navigating to Route!!!=====>> ${routeSettings.name}");

    switch (routeSettings.name) {
      case Routes.homeScreen:
        return MaterialPageRoute(
            builder: (context) => const HomeScreen(), settings: routeSettings);
      case Routes.formalInterviewScreen:
        return MaterialPageRoute(
            builder: (context) => MultiBlocProvider(providers: [
                  BlocProvider(create: (context) => SpeechRecognitionCubit()),
                  BlocProvider(create: (context) => SpeechTextCubit()),
                ], child: const FormalInterviewScreen()),
            settings: routeSettings);

      case Routes.responseScreen:
        return MaterialPageRoute(
            builder: (context) => ResponseScreen(
                  question: routeSettings.arguments as String,
                ),
            settings: routeSettings);

      case Routes.profileScreen:
        return MaterialPageRoute(
            builder: (context) => const ProfileScreen(),
            settings: routeSettings);

      default:
        return errorScreen();
    }
  }

  static MaterialPageRoute<dynamic> errorScreen() {
    return MaterialPageRoute(
      builder: (context) => const Scaffold(
        body: SafeArea(
          child: Center(child: Text("页面不存在")),
        ),
      ),
    );
  }
}
