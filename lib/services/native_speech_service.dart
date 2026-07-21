import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeSpeechEvent {
  const NativeSpeechEvent({
    required this.type,
    this.text = '',
    this.message = '',
  });

  final String type;
  final String text;
  final String message;

  factory NativeSpeechEvent.fromPayload(dynamic payload) {
    final map = payload is Map ? payload : const <Object?, Object?>{};
    return NativeSpeechEvent(
      type: map['type']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
    );
  }
}

class NativeSpeechService {
  NativeSpeechService._();

  static const MethodChannel _methodChannel =
      MethodChannel('interview_aid/native_speech');
  static const EventChannel _eventChannel =
      EventChannel('interview_aid/speech_events');

  static Stream<NativeSpeechEvent>? _speechEvents;

  static bool get _supportsNativeAndroid {
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  static Stream<NativeSpeechEvent> get speechEvents {
    _speechEvents ??= _eventChannel
        .receiveBroadcastStream()
        .map(NativeSpeechEvent.fromPayload);
    return _speechEvents!;
  }

  static Future<bool> isSpeechAvailable() async {
    if (!_supportsNativeAndroid) {
      return false;
    }
    return _invokeBool('isSpeechAvailable');
  }

  static Future<bool> isListening() async {
    if (!_supportsNativeAndroid) {
      return false;
    }
    return _invokeBool('isListening');
  }

  static Future<void> startListening() async {
    if (!_supportsNativeAndroid) {
      return;
    }
    await _invokeVoid('startListening');
  }

  static Future<void> stopListening() async {
    if (!_supportsNativeAndroid) {
      return;
    }
    await _invokeVoid('stopListening');
  }

  static Future<void> cancelListening() async {
    if (!_supportsNativeAndroid) {
      return;
    }
    await _invokeVoid('cancelListening');
  }

  static Future<void> speak(String text) async {
    final trimmed = text.trim();
    if (!_supportsNativeAndroid || trimmed.isEmpty) {
      return;
    }
    await _invokeVoid('speak', {'text': trimmed});
  }

  static Future<void> stopSpeaking() async {
    if (!_supportsNativeAndroid) {
      return;
    }
    await _invokeVoid('stopSpeaking');
  }

  static Future<bool> isTtsReady() async {
    if (!_supportsNativeAndroid) {
      return false;
    }
    return _invokeBool('isTtsReady');
  }

  static Future<bool> _invokeBool(String method) async {
    try {
      return await _methodChannel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> _invokeVoid(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      await _methodChannel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
