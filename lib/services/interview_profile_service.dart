import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ResumeFile {
  const ResumeFile({
    required this.name,
    required this.uri,
  });

  final String name;
  final String uri;

  factory ResumeFile.fromPayload(dynamic payload) {
    final map = payload is Map ? payload : const <Object?, Object?>{};
    return ResumeFile(
      name: map['name']?.toString() ?? '',
      uri: map['uri']?.toString() ?? '',
    );
  }
}

class InterviewProfile {
  const InterviewProfile({
    this.candidateName = '',
    this.targetPosition = '',
    this.selfIntro = '',
    this.difficulty = '普通',
    this.durationMinutes = 30,
    this.resumeName = '',
    this.resumeUri = '',
  });

  final String candidateName;
  final String targetPosition;
  final String selfIntro;
  final String difficulty;
  final int durationMinutes;
  final String resumeName;
  final String resumeUri;

  Map<String, Object?> toPayload() {
    return {
      'candidateName': candidateName,
      'targetPosition': targetPosition,
      'selfIntro': selfIntro,
      'difficulty': difficulty,
      'durationMinutes': durationMinutes,
      'resumeName': resumeName,
      'resumeUri': resumeUri,
    };
  }

  String toPromptContext() {
    final lines = <String>[];
    if (candidateName.trim().isNotEmpty) {
      lines.add('候选人姓名：${candidateName.trim()}');
    }
    if (targetPosition.trim().isNotEmpty) {
      lines.add('目标岗位：${targetPosition.trim()}');
    }
    if (selfIntro.trim().isNotEmpty) {
      lines.add('个人背景：${selfIntro.trim()}');
    }
    lines.add('回答难度：$difficulty');
    lines.add('单题回答时长：约 $durationMinutes 分钟内可讲完');
    if (resumeName.trim().isNotEmpty) {
      lines.add('已上传简历：${resumeName.trim()}');
    }
    return lines.join('\n');
  }

  factory InterviewProfile.fromPayload(dynamic payload) {
    final map = payload is Map ? payload : const <Object?, Object?>{};
    return InterviewProfile(
      candidateName: map['candidateName']?.toString() ?? '',
      targetPosition: map['targetPosition']?.toString() ?? '',
      selfIntro: map['selfIntro']?.toString() ?? '',
      difficulty: map['difficulty']?.toString() ?? '普通',
      durationMinutes: _toInt(map['durationMinutes'], fallback: 30),
      resumeName: map['resumeName']?.toString() ?? '',
      resumeUri: map['resumeUri']?.toString() ?? '',
    );
  }

  static int _toInt(dynamic value, {required int fallback}) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value) ?? fallback;
    }
    return fallback;
  }
}

class InterviewProfileService {
  InterviewProfileService._();

  static const MethodChannel _methodChannel =
      MethodChannel('interview_aid/native_speech');

  static bool get _supportsNativeAndroid {
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  static Future<InterviewProfile> loadProfile() async {
    if (!_supportsNativeAndroid) {
      return const InterviewProfile();
    }
    try {
      final payload =
          await _methodChannel.invokeMethod<Object?>('loadInterviewProfile');
      return InterviewProfile.fromPayload(payload);
    } on MissingPluginException {
      return const InterviewProfile();
    } on PlatformException {
      return const InterviewProfile();
    }
  }

  static Future<bool> saveProfile(InterviewProfile profile) async {
    if (!_supportsNativeAndroid) {
      return true;
    }
    try {
      await _methodChannel.invokeMethod<void>(
        'saveInterviewProfile',
        profile.toPayload(),
      );
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<ResumeFile?> pickResume() async {
    if (!_supportsNativeAndroid) {
      return null;
    }
    try {
      final payload = await _methodChannel.invokeMethod<Object?>('pickResume');
      if (payload == null) {
        return null;
      }
      final resume = ResumeFile.fromPayload(payload);
      return resume.uri.isEmpty ? null : resume;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
