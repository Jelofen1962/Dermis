import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;
import 'advice.dart';

const gapModel = 'gapgpt/deepseek-v4.1-flash';
const gemmaModel = 'gapgpt-gemma-26b-a4b';

bool validGapModel(String model) =>
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._:/+-]{0,159}
const geminiModel = 'gemini-3.8-flash';
const devMode = kDebugMode || bool.fromEnvironment('DERMIS_DEV');

class ProviderError implements Exception {
  final String message;
  const ProviderError(this.message);
}

class GuideApi {
  final http.Client client;
  final bool gemini;
  final String model;
  GuideApi(this.client, {this.gemini = false, this.model = gapModel});
  Future<http.StreamedResponse> _send(
    String key,
    String input, {
    bool probe = false,
  }) async {
    if (!gemini && !validGapModel(model)) {
      throw const ProviderError('شناسه‌ی مدل را بررسی کنید.');
    }
    if (!validApiKey(key))
      throw const ProviderError('کلید دسترسی را بررسی کنید.');
    if (gemini && !devMode) throw const ProviderError('فقط برای نسخه‌ی توسعه.');
    final op = probe ? 'generateContent' : 'streamGenerateContent';
    final uri = gemini
        ? Uri.https(
            'generativelanguage.googleapis.com',
            '/v1beta/models/$geminiModel:$op',
            probe ? null : {'alt': 'sse'},
          )
        : Uri.https('api.gapgpt.ir', '/v1/chat/completions');
    final req = http.Request('POST', uri)..followRedirects = false;
    req.headers['Content-Type'] = 'application/json; charset=utf-8';
    req.headers[gemini ? 'x-goog-api-key' : 'Authorization'] = gemini
        ? key
        : 'Bearer $key';
    req.bodyBytes = utf8.encode(
      jsonEncode(
        gemini
            ? {
                'contents': [
                  {
                    'parts': [
                      {'text': input},
                    ],
                  },
                ],
                'generationConfig': {
                  'temperature': 0.1,
                  if (!probe) 'responseMimeType': 'application/json',
                },
              }
            : {
                'model': model,
                'stream': !probe,
                'temperature': 0.1,
                if (!probe) 'response_format': {'type': 'json_object'},
                'messages': [
                  {'role': 'user', 'content': input},
                ],
              },
      ),
    );
    final r = await client.send(req).timeout(const Duration(seconds: 35));
    if (r.statusCode != 200) {
      await r.stream.listen(null).cancel();
      throw ProviderError(switch (r.statusCode) {
        401 || 403 => 'کلید یا دسترسی به مدل را بررسی کنید.',
        402 => 'اعتبار حساب شما کافی نیست.',
        404 => 'مدل در این سرویس در دسترس نیست.',
        429 => 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره امتحان کنید.',
        _ => 'اتصال به مدل برقرار نشد. تنظیمات و دسترسی مدل را بررسی کنید.',
      });
    }
    return r;
  }

  Stream<List<int>> _bounded(http.StreamedResponse response) async* {
    int length = 0;
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 35),
    )) {
      length += chunk.length;
      if (length > 1500000) throw const FormatException();
      yield chunk;
    }
  }

  Future<void> testConnection(String key) async {
    final result = await _send(key, 'Reply only OK', probe: true);
    final j = jsonDecode(await utf8.decoder.bind(_bounded(result)).join());
    if (!gemini) {
      final text = j['choices'][0]['message']['content'];
      if (text is! String || text.trim().isEmpty) throw const FormatException();
      return;
    }
    if ((j['candidates'][0]['content']['parts'] as List).every(
      (p) =>
          p['thought'] == true ||
          p['text'] is! String ||
          (p['text'] as String).trim().isEmpty,
    ))
      throw const FormatException();
  }

  Future<Guide> generate(
    String key,
    String input,
    void Function(Json) onPart,
  ) async {
    final r = await _send(key, input);
    final parser = GuideStream((part) {
      if (jsonEncode(part).contains(key)) throw const FormatException();
      onPart(part);
    });
    bool complete = false;
    await for (final line
        in utf8.decoder.bind(_bounded(r)).transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data.isEmpty) continue;
      if (data == '[DONE]') {
        complete = true;
        break;
      }
      final event = jsonDecode(data);
      if (event['error'] != null) throw const FormatException();
      final choices = event[gemini ? 'candidates' : 'choices'] as List;
      if (choices.isEmpty) continue;
      final first = choices.first;
      final finish = first[gemini ? 'finishReason' : 'finish_reason'];
      if (finish != null && finish != (gemini ? 'STOP' : 'stop'))
        throw const FormatException();
      if (gemini) {
        for (final p in first['content']?['parts'] ?? []) {
          if (p['thought'] != true) parser.add(p['text'] as String);
        }
      } else {
        final text = first['delta']?['content'];
        if (text != null) parser.add(text as String);
      }
      if (finish != null) {
        complete = true;
        break;
      }
    }
    if (!complete) throw const FormatException();
    return parser.finish();
  }
}
).hasMatch(model) &&
    !model.startsWith('sk-');

bool validApiKey(String key) =>
    key.length >= 4 && key.length <= 1024 && !RegExp(r'[^!-~]').hasMatch(key);
const geminiModel = 'gemini-3.8-flash';
const devMode = kDebugMode || bool.fromEnvironment('DERMIS_DEV');

class ProviderError implements Exception {
  final String message;
  const ProviderError(this.message);
}

class GuideApi {
  final http.Client client;
  final bool gemini;
  final String model;
  GuideApi(this.client, {this.gemini = false, this.model = gapModel});
  Future<http.StreamedResponse> _send(
    String key,
    String input, {
    bool probe = false,
  }) async {
    if (!gemini && !validGapModel(model)) {
      throw const ProviderError('شناسه‌ی مدل را بررسی کنید.');
    }
    if (!validApiKey(key))
      throw const ProviderError('کلید دسترسی را بررسی کنید.');
    if (gemini && !devMode) throw const ProviderError('فقط برای نسخه‌ی توسعه.');
    final op = probe ? 'generateContent' : 'streamGenerateContent';
    final uri = gemini
        ? Uri.https(
            'generativelanguage.googleapis.com',
            '/v1beta/models/$geminiModel:$op',
            probe ? null : {'alt': 'sse'},
          )
        : Uri.https('api.gapgpt.ir', '/v1/chat/completions');
    final req = http.Request('POST', uri)..followRedirects = false;
    req.headers['Content-Type'] = 'application/json; charset=utf-8';
    req.headers[gemini ? 'x-goog-api-key' : 'Authorization'] = gemini
        ? key
        : 'Bearer $key';
    req.bodyBytes = utf8.encode(
      jsonEncode(
        gemini
            ? {
                'contents': [
                  {
                    'parts': [
                      {'text': input},
                    ],
                  },
                ],
                'generationConfig': {
                  'temperature': 0.1,
                  if (!probe) 'responseMimeType': 'application/json',
                },
              }
            : {
                'model': model,
                'stream': !probe,
                'temperature': 0.1,
                if (!probe) 'response_format': {'type': 'json_object'},
                'messages': [
                  {'role': 'user', 'content': input},
                ],
              },
      ),
    );
    final r = await client.send(req).timeout(const Duration(seconds: 35));
    if (r.statusCode != 200) {
      await r.stream.listen(null).cancel();
      throw ProviderError(switch (r.statusCode) {
        401 || 403 => 'کلید یا دسترسی به مدل را بررسی کنید.',
        402 => 'اعتبار حساب شما کافی نیست.',
        404 => 'مدل در این سرویس در دسترس نیست.',
        429 => 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره امتحان کنید.',
        _ => 'اتصال به مدل برقرار نشد. تنظیمات و دسترسی مدل را بررسی کنید.',
      });
    }
    return r;
  }

  Stream<List<int>> _bounded(http.StreamedResponse response) async* {
    int length = 0;
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 35),
    )) {
      length += chunk.length;
      if (length > 1500000) throw const FormatException();
      yield chunk;
    }
  }

  Future<void> testConnection(String key) async {
    final result = await _send(key, 'Reply only OK', probe: true);
    final j = jsonDecode(await utf8.decoder.bind(_bounded(result)).join());
    if (!gemini) {
      final text = j['choices'][0]['message']['content'];
      if (text is! String || text.trim().isEmpty) throw const FormatException();
      return;
    }
    if ((j['candidates'][0]['content']['parts'] as List).every(
      (p) =>
          p['thought'] == true ||
          p['text'] is! String ||
          (p['text'] as String).trim().isEmpty,
    ))
      throw const FormatException();
  }

  Future<Guide> generate(
    String key,
    String input,
    void Function(Json) onPart,
  ) async {
    final r = await _send(key, input);
    final parser = GuideStream((part) {
      if (jsonEncode(part).contains(key)) throw const FormatException();
      onPart(part);
    });
    bool complete = false;
    await for (final line
        in utf8.decoder.bind(_bounded(r)).transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data.isEmpty) continue;
      if (data == '[DONE]') {
        complete = true;
        break;
      }
      final event = jsonDecode(data);
      if (event['error'] != null) throw const FormatException();
      final choices = event[gemini ? 'candidates' : 'choices'] as List;
      if (choices.isEmpty) continue;
      final first = choices.first;
      final finish = first[gemini ? 'finishReason' : 'finish_reason'];
      if (finish != null && finish != (gemini ? 'STOP' : 'stop'))
        throw const FormatException();
      if (gemini) {
        for (final p in first['content']?['parts'] ?? []) {
          if (p['thought'] != true) parser.add(p['text'] as String);
        }
      } else {
        final text = first['delta']?['content'];
        if (text != null) parser.add(text as String);
      }
      if (finish != null) {
        complete = true;
        break;
      }
    }
    if (!complete) throw const FormatException();
    return parser.finish();
  }
}
