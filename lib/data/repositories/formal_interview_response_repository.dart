import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:interview_aid/constants/model_tuning.dart';

/// Streams interview answers from an OpenAI-compatible chat API.
class FormalInterviewResponseRepository {
  Stream<Map<String, dynamic>> getQuestionResponse({
    required String question,
    String candidateProfile = '',
  }) async* {
    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty || trimmedQuestion == initialQuestionText) {
      throw StateError('请先录入或输入面试官的问题。');
    }

    final client = http.Client();
    try {
      final response = await client.post(
        _chatCompletionsUri(),
        headers: {
          'Authorization': 'Bearer ${_requiredEnv('AI_API_KEY')}',
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode({
          'model': _envOrDefault('AI_MODEL', 'GLM-4.7'),
          'messages': [
            {
              'role': 'system',
              'content': interviewSystemPrompt,
            },
            {
              'role': 'user',
              'content': interviewTuning(
                interviewQuestion: trimmedQuestion,
                candidateProfile: candidateProfile,
              ),
            },
          ],
          'temperature': 0.55,
          'stream': false,
        }),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('AI 请求失败：HTTP ${response.statusCode}');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw StateError('AI 返回格式异常。');
      }

      final answer = _extractAnswer(decoded);
      if (answer.isEmpty) {
        throw StateError('AI 没有返回有效回答。');
      }

      yield {
        'text': answer,
        'isComplete': false,
      };
      yield {
        'text': '',
        'isComplete': true,
      };
    } finally {
      client.close();
    }
  }

  Uri _chatCompletionsUri() {
    final rawBaseUrl = _envOrDefault('AI_BASE_URL', 'https://aiping.cn/api/v1');
    final baseUrl = rawBaseUrl.endsWith('/')
        ? rawBaseUrl.substring(0, rawBaseUrl.length - 1)
        : rawBaseUrl;
    return Uri.parse('$baseUrl/chat/completions');
  }

  String _extractAnswer(Map<String, dynamic> decoded) {
    final choices = decoded['choices'];
    if (choices is List && choices.isNotEmpty) {
      final firstChoice = choices.first;
      if (firstChoice is Map<String, dynamic>) {
        final message = firstChoice['message'];
        if (message is Map<String, dynamic>) {
          final content = message['content'];
          if (content is String) {
            return content.trim();
          }
        }

        final text = firstChoice['text'];
        if (text is String) {
          return text.trim();
        }
      }
    }

    final directText = decoded['text'];
    return directText is String ? directText.trim() : '';
  }

  String _requiredEnv(String key) {
    final value = dotenv.env[key]?.trim();
    if (value == null || value.isEmpty) {
      throw StateError('缺少 $key，请检查本地 .env 配置。');
    }
    return value;
  }

  String _envOrDefault(String key, String fallback) {
    final value = dotenv.env[key]?.trim();
    return value == null || value.isEmpty ? fallback : value;
  }
}
