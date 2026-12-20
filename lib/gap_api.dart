import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'advice.dart';

class GapError implements Exception {
  const GapError(this.message);

  final String message;
}

bool validModel(String id) =>
    id.isNotEmpty && id.length <= 200 && !RegExp(r'[^!-~]').hasMatch(id);

class GapApi {
  GapApi(this.client);

  final http.Client client;

  Future<dynamic> _request(
    String key,
    String path, [
    Map<String, Object>? body,
  ]) async {
    if (key.isEmpty || key.length > 4096 || RegExp(r'[^!-~]').hasMatch(key)) {
      throw const GapError('Enter your GapGPT API key.');
    }
    final request = http.Request(
      body == null ? 'GET' : 'POST',
      Uri.https('api.gapgpt.ir', '/v1/$path'),
    )..followRedirects = false;
    request.headers['Authorization'] = 'Bearer $key';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final response = await client.send(request);
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      throw GapError(switch (response.statusCode) {
        401 || 403 => 'Check the API key and model permissions.',
        402 => 'Check your GapGPT credit.',
        429 => 'Request limit reached. Try later.',
        400 ||
        413 ||
        422 => 'Check the model and try fewer files or text only.',
        _ => 'GapGPT could not complete the request.',
      });
    }
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 2000000) {
        throw const GapError('The provider response was too large.');
      }
      bytes.addAll(chunk);
    }
    return jsonDecode(utf8.decode(bytes));
  }

  Future<List<String>> models(String key) async {
    final json = await _request(
      key,
      'models',
    ).timeout(const Duration(seconds: 25));
    final ids = <String>{};
    for (final row in json['data'] as List) {
      final id = row is Map ? row['id'] : null;
      if (id is String && validModel(id) && !id.contains(key)) ids.add(id);
    }
    if (ids.isEmpty) throw const GapError('Enter a model ID manually.');
    return ids.toList()..sort();
  }

  Future<String> recommend(String key, String model, AdviceInput input) async {
    if (!validModel(model) || model.contains(key)) {
      throw const GapError('Check your model ID.');
    }
    final json = await _request(
      key,
      'chat/completions',
      input.request(model),
    ).timeout(const Duration(minutes: 2));
    final value = json['choices'][0]['message']['content'];
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > maxResponse) {
      throw const GapError('No usable response. Check the selected model.');
    }
    return value.trim().replaceAll(key, '[redacted]');
  }
}
