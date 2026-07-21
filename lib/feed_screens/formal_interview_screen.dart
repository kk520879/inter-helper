import 'dart:async';
import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:interview_aid/constants/model_tuning.dart';
import 'package:interview_aid/core/routes/named_routes.dart';
import 'package:interview_aid/core/theme/colors.dart';
import 'package:interview_aid/cubits/formal_interview_response_cubit/formal_interview_response_cubit.dart';
import 'package:interview_aid/cubits/speech_recognition_cubit/speech_recognition_cubit.dart';
import 'package:interview_aid/cubits/speech_text_cubit/speech_text_cubit.dart';
import 'package:interview_aid/cubits/timer_cubit/timer_cubit.dart';
import 'package:interview_aid/services/interview_profile_service.dart';
import 'package:interview_aid/services/native_speech_service.dart';

import 'package:speech_to_text/speech_to_text.dart';

class FormalInterviewScreen extends StatefulWidget {
  const FormalInterviewScreen({super.key});

  @override
  State<FormalInterviewScreen> createState() => _FormalInterviewScreenState();
}

class _FormalInterviewScreenState extends State<FormalInterviewScreen> {
  late SpeechRecognitionCubit _speechRecognitionCubit;
  late SpeechTextCubit _speechTextCubit;
  late FormalInterviewResponseCubit _formalInterviewResponseCubit;
  final SpeechToText _speechToText = SpeechToText();
  StreamSubscription<NativeSpeechEvent>? _nativeSpeechSubscription;
  InterviewProfile _sessionProfile = const InterviewProfile();
  bool _useNativeSpeech = false;
  bool _speechEnabled = false;

  @override
  void initState() {
    super.initState();
    _speechRecognitionCubit = BlocProvider.of<SpeechRecognitionCubit>(context);
    _speechTextCubit = BlocProvider.of<SpeechTextCubit>(context);
    _formalInterviewResponseCubit =
        BlocProvider.of<FormalInterviewResponseCubit>(context);
    _formalInterviewResponseCubit.resetInitialResponse();
    context.read<TimerCubit>().startTimer();

    _loadProfileForSession();
    _initSpeech();
  }

  @override
  void dispose() {
    _nativeSpeechSubscription?.cancel();
    if (_useNativeSpeech) {
      NativeSpeechService.cancelListening();
    } else {
      _speechToText.stop();
    }
    super.dispose();
  }

  Future<void> _initSpeech() async {
    _speechTextCubit.triggerText(changeInText: initialQuestionText);
    _useNativeSpeech = await NativeSpeechService.isSpeechAvailable();
    if (!mounted) {
      return;
    }

    if (_useNativeSpeech) {
      _nativeSpeechSubscription =
          NativeSpeechService.speechEvents.listen(_handleNativeSpeechEvent);
      await _startListening();
      return;
    }

    _speechEnabled = await _speechToText.initialize();
    if (!mounted) {
      return;
    }
    _speechRecognitionCubit.triggerSpeechRecognitionAs(
        recognitionState: _speechEnabled);

    if (_speechEnabled) {
      await _startListening();
    } else {
      _speechTextCubit.triggerText(changeInText: "当前设备暂时无法启动语音识别，请检查系统语音服务。");
    }
  }

  Future<void> _loadProfileForSession() async {
    final profile = await InterviewProfileService.loadProfile();
    if (!mounted) {
      return;
    }
    setState(() => _sessionProfile = profile);
  }

  Future<void> _startListening() async {
    if (_useNativeSpeech) {
      _speechRecognitionCubit.triggerSpeechRecognitionAs(
          recognitionState: true);
      _speechTextCubit.triggerText(changeInText: initialQuestionText);
      await NativeSpeechService.startListening();
      return;
    }

    await _startFallbackListening();
  }

  Future<void> _startFallbackListening() async {
    if (!_speechRecognitionCubit.state) {
      _speechRecognitionCubit.triggerSpeechRecognitionAs(
          recognitionState: true);
      _speechTextCubit.triggerText(changeInText: initialQuestionText);
    }
    await _speechToText.listen(
        onResult: (result) {
          log(result.recognizedWords);
          _speechTextCubit.triggerText(changeInText: result.recognizedWords);
          if (!_speechToText.isListening) {
            log("Listening turned off!");
            _speechRecognitionCubit.triggerSpeechRecognitionAs(
                recognitionState: false);
          }
        },
        listenOptions: SpeechListenOptions(localeId: "zh_CN"));
  }

  Future<void> _stopCurrentListening({bool resetText = false}) async {
    if (_useNativeSpeech) {
      await NativeSpeechService.stopListening();
    } else {
      await _speechToText.stop();
    }
    _speechRecognitionCubit.triggerSpeechRecognitionAs(recognitionState: false);
    if (resetText) {
      _speechTextCubit.triggerText(changeInText: initialQuestionText);
    }
  }

  void _handleNativeSpeechEvent(NativeSpeechEvent event) {
    if (!mounted) {
      return;
    }

    switch (event.type) {
      case "ready":
        _speechRecognitionCubit.triggerSpeechRecognitionAs(
            recognitionState: true);
        break;
      case "partial":
        if (event.text.isNotEmpty) {
          _speechTextCubit.triggerText(changeInText: event.text);
        }
        break;
      case "final":
        if (event.text.isNotEmpty) {
          _speechTextCubit.triggerText(changeInText: event.text);
        }
        break;
      case "error":
        _speechRecognitionCubit.triggerSpeechRecognitionAs(
            recognitionState: false);
        _speechTextCubit.triggerText(
            changeInText:
                event.message.isEmpty ? "语音识别出错，请再试一次。" : event.message);
        break;
      case "ended":
        _speechRecognitionCubit.triggerSpeechRecognitionAs(
            recognitionState: false);
        break;
    }
  }

  bool _isValidQuestion(String text) {
    final question = text.trim();
    return question.isNotEmpty &&
        question != initialQuestionText &&
        !question.startsWith("当前设备暂时无法启动语音识别") &&
        !question.startsWith("语音识别出错") &&
        !question.startsWith("请开启麦克风权限");
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          context.read<TimerCubit>().stopTimer();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.lightGreen,
        floatingActionButton: CupertinoButton(
          onPressed: () async {
            if (_speechRecognitionCubit.state) {
              await _stopCurrentListening(resetText: true);
            } else {
              await _startListening();
            }
          },
          child: BlocBuilder<SpeechRecognitionCubit, bool>(
              builder: (context, state) {
            if (state) {
              return Icon(
                Icons.delete_outline_rounded,
                size: 35.sp,
                color: Colors.red,
              );
            }
            return Icon(
              Icons.refresh,
              size: 35.sp,
              color: AppColors.darkGreen,
            );
          }),
        ),
        bottomNavigationBar: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () async {
            final question = _speechTextCubit.state.trim();
            if (!_isValidQuestion(question)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("请先说出面试官的问题。")),
              );
              return;
            }

            final profile = await InterviewProfileService.loadProfile();
            if (mounted) {
              setState(() => _sessionProfile = profile);
            }
            await _stopCurrentListening();
            if (!context.mounted) {
              return;
            }

            _formalInterviewResponseCubit.fetchResponses(
              question: question,
              candidateProfile: profile.toPromptContext(),
            );
            Navigator.pushReplacementNamed(context, Routes.responseScreen,
                arguments: question);
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 20, left: 10, right: 10),
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: AppColors.yellow),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "识别完成",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          fontFamily: "robo"),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      "开始生成回答",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w300,
                          fontFamily: "robo"),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.2),
                  radius: 20.sp,
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 17.sp,
                    color: AppColors.white,
                  ),
                )
              ],
            ),
          ),
        ),
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: AppColors.lightGreen,
          leading: BlocBuilder<SpeechRecognitionCubit, bool>(
              builder: (context, state) {
            if (state) {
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
            }
            return const SizedBox();
          }),
          title: BlocBuilder<SpeechRecognitionCubit, bool>(
              builder: (context, state) {
            if (state) {
              return RecordingStatus(
                iconColor: AppColors.yellow,
                title: "正在识别...",
              );
            }
            return Image.asset(
              "assets/images/full_logo.png",
              width: 120.w,
            );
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
                  final seconds = (timeElapsed % 60).toString().padLeft(2, '0');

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
        body: Padding(
          padding: EdgeInsets.symmetric(horizontal: 40.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  InterviewInfoChip(
                    icon: Icons.timer_outlined,
                    label: "时长 ${_sessionProfile.durationMinutes} 分钟",
                  ),
                  InterviewInfoChip(
                    icon: Icons.tune,
                    label: "难度 ${_sessionProfile.difficulty}",
                  ),
                ],
              ),
              SizedBox(height: 22.h),
              Center(
                child: BlocBuilder<SpeechTextCubit, String>(
                    builder: (context, textState) {
                  return Text(
                    textState.isEmpty ? "没有听清楚，请再试一次。" : textState,
                    style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                        fontFamily: "robo"),
                    textAlign: TextAlign.center,
                  );
                }),
              )
            ],
          ),
        ),
      ),
    );
  }
}

class InterviewInfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const InterviewInfoChip({
    super.key,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: AppColors.darkGreen),
          SizedBox(width: 5.w),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class RecordingStatus extends StatelessWidget {
  final String title;
  final Color iconColor;
  const RecordingStatus(
      {super.key, required this.iconColor, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10), color: Colors.grey.shade400),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpinKitWave(
            color: iconColor,
            size: 15.sp,
          ),
          const SizedBox(
            width: 10,
          ),
          Text(
            title,
            style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12.sp,
                fontWeight: FontWeight.w500),
          )
        ],
      ),
    );
  }
}
