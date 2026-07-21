import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:interview_aid/core/routes/on_generate_routes.dart';
import 'package:interview_aid/cubits/formal_interview_response_cubit/formal_interview_response_cubit.dart';
import 'package:interview_aid/cubits/timer_cubit/timer_cubit.dart';
import 'package:interview_aid/feed_screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => TimerCubit()),
        BlocProvider(create: (context) => FormalInterviewResponseCubit()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (_, child) {
        return MaterialApp(
          onGenerateRoute: GeneratedRoutes.generateRoutes,
          debugShowCheckedModeBanner: false,
          title: 'InterviewAid',
          theme: ThemeData(
            useMaterial3: true,
          ),
          home: const HomeScreen(),
        );
      },
    );
  }
}
