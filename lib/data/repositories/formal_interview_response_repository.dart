import 'dart:convert';
import 'dart:math';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:interview_aid/constants/model_tuning.dart';

/// Streams interview answers from the InfiniSynapse Server API.
class FormalInterviewResponseRepository {
  Stream<Map<String, dynamic>> getQuestionResponse(
      {required String question}) async* {
    final apiKey = _requiredEnv([
      'INFINISYNAPSE_API_KEY',
      'OPEN_AI_API_KEY',
    ]);
    final baseUrl = _envOrDefault(
      'INFINISYNAPSE_BASE_URL',
      'https://app.infinisynapse.cn',
    );
    final language = _envOrDefault('INFINISYNAPSE_LANG', 'zh_CN');
    final connId = _createConnectionId();
    final client = http.Client();
    final streamedText = StringBuffer();

    try {
      final eventsUri = Uri.parse('$baseUrl/api/ai/events')
          .replace(queryParameters: {'connId': connId});
      final eventRequest = http.Request('GET', eventsUri)
        ..headers.addAll({
          'Authorization': 'Bearer $apiKey',
          'Accept': 'text/event-stream',
          'x-lang': language,
        });

      final eventResponse = await client.send(eventRequest);
      if (eventResponse.statusCode != 200) {
        throw StateError(
          'InfiniSynapse event stream failed with HTTP ${eventResponse.statusCode}.',
        );
      }

      await _sendNewTask(
        client: client,
        apiKey: apiKey,
        baseUrl: baseUrl,
        language: language,
        connId: connId,
        question: question,
      );

      await for (final event in _decodeServerSentEvents(eventResponse.stream)) {
        final payload = _decodeEventData(event.data);
        if (payload == null) {
          continue;
        }

        final notificationError = _extractNotificationError(payload);
        if (notificationError != null) {
          throw StateError(notificationError);
        }

        final text = _extractMessageText(payload);
        if (text != null && text.isNotEmpty) {
          final delta = _deduplicateDelta(
            currentText: streamedText.toString(),
            incomingText: text,
          );
          if (delta.isNotEmpty) {
            streamedText.write(delta);
            yield {
              'text': delta,
              'isComplete': false,
            };
          }
        }

        if (_isCompletionEvent(payload)) {
          yield {
            'text': '',
            'isComplete': true,
          };
          return;
        }
      }

      yield {
        'text': '',
        'isComplete': true,
      };
    } finally {
      client.close();
    }
  }

  Future<void> _sendNewTask({
    required http.Client client,
    required String apiKey,
    required String baseUrl,
    required String language,
    required String connId,
    required String question,
  }) async {
    final response = await client.post(
      Uri.parse('$baseUrl/api/ai/message'),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
        'x-lang': language,
      },
      body: jsonEncode({
        'type': 'newTask',
        'text': interviewTuning(interviewQuestion: question),
        'connId': connId,
        'chatSettings': {'mode': 'act'},
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'InfiniSynapse message request failed with HTTP ${response.statusCode}: ${response.body}',
      );
    }
  }

  Stream<_ServerSentEvent> _decodeServerSentEvents(
    Stream<List<int>> byteStream,
  ) async* {
    final dataLines = <String>[];
    final lines = byteStream.transform(utf8.decoder).transform(
          const LineSplitter(),
        );

    await for (final line in lines) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          yield _ServerSentEvent(dataLines.join('\n'));
          dataLines.clear();
        }
        continue;
      }

      if (line.startsWith(':')) {
        continue;
      }

      final separatorIndex = line.indexOf(':');
      final field =
          separatorIndex == -1 ? line : line.substring(0, separatorIndex);
      var value =
          separatorIndex == -1 ? '' : line.substring(separatorIndex + 1);
      if (value.startsWith(' ')) {
        value = value.substring(1);
      }

      if (field == 'data') {
        dataLines.add(value);
      }
    }

    if (dataLines.isNotEmpty) {
      yield _ServerSentEvent(dataLines.join('\n'));
    }
  }

  Map<String, dynamic>? _decodeEventData(String data) {
    final trimmedData = data.trim();
    if (trimmedData.isEmpty || trimmedData == '[DONE]') {
      return null;
    }

    try {
      final decoded = jsonDecode(trimmedData);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  String? _extractNotificationError(Map<String, dynamic> payload) {
    final notification = payload['notification'];
    if (notification is Map<String, dynamic>) {
      final type = notification['type']?.toString();
      if (type == 'error') {
        return (notification['message'] ??
                notification['text'] ??
                notification['content'])
            ?.toString();
      }
    }

    if (payload['type'] != 'error' && payload['type'] != 'notification') {
      return null;
    }

    final notificationType = payload['notificationType'] ?? payload['level'];
    if (notificationType != 'error' && payload['type'] != 'error') {
      return null;
    }

    final message = payload['message'] ?? payload['text'] ?? payload['error'];
    return message?.toString();
  }

  String? _extractMessageText(Map<String, dynamic> payload) {
    final message = payload['message'];
    if (message is Map<String, dynamic>) {
      final type = message['type']?.toString();
      final text = message['text']?.toString();
      if ((type == null || type == 'say') && text != null) {
        return text;
      }
    }

    final text = payload['text'];
    return text is String ? text : null;
  }

  bool _isCompletionEvent(Map<String, dynamic> payload) {
    final message = payload['message'];
    return message is Map<String, dynamic> &&
        (message['ask'] == 'completion_result' ||
            message['say'] == 'completion_result');
  }

  String _deduplicateDelta({
    required String currentText,
    required String incomingText,
  }) {
    if (incomingText.startsWith(currentText)) {
      return incomingText.substring(currentText.length);
    }
    return incomingText;
  }

  String _requiredEnv(List<String> keys) {
    for (final key in keys) {
      final value = dotenv.env[key]?.trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }

    throw StateError('Missing InfiniSynapse API key in .env.');
  }

  String _envOrDefault(String key, String fallback) {
    final value = dotenv.env[key]?.trim();
    return value == null || value.isEmpty ? fallback : value;
  }

  String _createConnectionId() {
    final random = Random.secure();
    String hex(int length) => List.generate(
          length,
          (_) => random.nextInt(16).toRadixString(16),
        ).join();

    return '${hex(8)}-${hex(4)}-${hex(4)}-${hex(4)}-${hex(12)}';
  }
}

class _ServerSentEvent {
  const _ServerSentEvent(this.data);

  final String data;
}
