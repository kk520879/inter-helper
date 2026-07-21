import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:interview_aid/core/routes/named_routes.dart';
import 'package:interview_aid/core/theme/colors.dart';
import 'package:interview_aid/cubits/formal_interview_response_cubit/formal_interview_response_cubit.dart';
import 'package:interview_aid/cubits/formal_interview_response_cubit/formal_interview_response_states.dart';
import 'package:interview_aid/cubits/timer_cubit/timer_cubit.dart';
import 'package:interview_aid/feed_screens/formal_interview_screen.dart';
import 'package:interview_aid/services/native_speech_service.dart';

class ResponseScreen extends StatefulWidget {
  final String question;

  const ResponseScreen({super.key, required this.question});

  @override
  State<ResponseScreen> createState() => _ResponseScreenState();
}

class _ResponseScreenState extends State<ResponseScreen> {
  String _lastSpokenResponse = "";

  @override
  void dispose() {
    NativeSpeechService.stopSpeaking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<FormalInterviewResponseCubit,
            FormalInterviewResponseStates>(
        listenWhen: (previous, current) {
          return current is LoadedResponseState &&
              current.response.trim().isNotEmpty &&
              current.response != _lastSpokenResponse;
        },
        listener: (context, state) {
          if (state is LoadedResponseState) {
            _lastSpokenResponse = state.response;
            NativeSpeechService.speak(state.response);
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.lightGreen,
          floatingActionButton: BlocBuilder<FormalInterviewResponseCubit,
              FormalInterviewResponseStates>(builder: (context, state) {
            if (state is! LoadedResponseState ||
                state.response.trim().isEmpty) {
              return const SizedBox.shrink();
            }

            return FloatingActionButton.small(
              backgroundColor: AppColors.darkGreen,
              foregroundColor: Colors.white,
              onPressed: () => NativeSpeechService.speak(state.response),
              child: const Icon(Icons.volume_up),
            );
          }),
          bottomNavigationBar: BlocBuilder<FormalInterviewResponseCubit,
              FormalInterviewResponseStates>(builder: (context, state) {
            final isComplete = state is LoadedResponseState;
            return CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () async {
                context.read<TimerCubit>().restartTimer();
                Navigator.pushReplacementNamed(
                    context, Routes.formalInterviewScreen);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 20, left: 10, right: 10),
                padding:
                    const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: isComplete ? AppColors.darkGreen : AppColors.yellow),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isComplete ? "回答完成" : "正在生成回答",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w800,
                              fontFamily: "robo"),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          isComplete ? "继续识别下一题" : "请稍候，不要切换页面",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w500,
                              fontFamily: "robo"),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    CircleAvatar(
                      backgroundColor: Colors.black.withValues(alpha: 0.2),
                      radius: 20.sp,
                      child: Icon(
                        isComplete ? Icons.check : Icons.hourglass_bottom,
                        size: 23.sp,
                        color: AppColors.white,
                      ),
                    )
                  ],
                ),
              ),
            );
          }),
          appBar: AppBar(
            centerTitle: true,
            backgroundColor: AppColors.lightGreen,
            leading: BlocBuilder<FormalInterviewResponseCubit,
                FormalInterviewResponseStates>(builder: (context, state) {
              if (state is LoadedResponseState) {
                return const SizedBox();
              }

              return Padding(
                padding: EdgeInsets.all(15.sp),
                child: CircleAvatar(
                  backgroundColor: Colors.red,
                  radius: 10.sp,
                  child: Icon(
                    Icons.stop,
                    color: Colors.white,
                    size: 10.sp,
                  ),
                ),
              );
            }),
            title: BlocBuilder<FormalInterviewResponseCubit,
                FormalInterviewResponseStates>(builder: (context, state) {
              if (state is LoadedResponseState) {
                return Image.asset(
                  "assets/images/full_logo.png",
                  width: 120.w,
                );
              }

              return RecordingStatus(
                  iconColor: AppColors.darkGreen, title: "正在回答...");
            }),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: BlocBuilder<TimerCubit, int>(
                  builder: (context, timeElapsed) {
                    final hours =
                        (timeElapsed ~/ 3600).toString().padLeft(2, '0');
                    final minutes =
                        ((timeElapsed % 3600) ~/ 60).toString().padLeft(2, '0');
                    final seconds =
                        (timeElapsed % 60).toString().padLeft(2, '0');

                    return Text(
                      '$hours:$minutes:$seconds',
                      style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          fontFamily: "robo"),
                      textAlign: TextAlign.center,
                    );
                  },
                ),
              )
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 25.w, vertical: 10.h),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatQuestion(widget.question),
                      style: TextStyle(
                          color: Colors.grey.shade800,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          fontFamily: "robo"),
                    ),
                    const SizedBox(
                      height: 10,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 15),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: AppColors.ivory),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.message,
                            color: AppColors.darkGreen,
                          ),
                          const SizedBox(
                            width: 10,
                          ),
                          Flexible(
                            child: Column(
                              children: [
                                BlocBuilder<FormalInterviewResponseCubit,
                                    FormalInterviewResponseStates>(
                                  builder: (context, state) {
                                    if (state is InitialResponseState) {
                                      return Center(
                                          child: Text(
                                        state.response,
                                        style: TextStyle(
                                            color: AppColors.darkGreen,
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: "robo"),
                                      ));
                                    } else if (state is LoadingResponseState) {
                                      return Text(
                                        state.response,
                                        style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: "robo"),
                                      );
                                    } else if (state is LoadedResponseState) {
                                      return Text(
                                        state.response,
                                        style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: "robo"),
                                      );
                                    } else if (state is ErrorResponseState) {
                                      return Text(
                                        state.errorMessage,
                                        style: TextStyle(
                                            color: AppColors.yellow,
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: "robo"),
                                      );
                                    } else {
                                      return Container();
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        ));
  }

  String _formatQuestion(String question) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      return "未识别到问题";
    }

    final hasEndingPunctuation = RegExp(r'[?？。！!；;]$').hasMatch(trimmed);
    return hasEndingPunctuation ? trimmed : "$trimmed？";
  }
}
