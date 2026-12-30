import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

import 'advice.dart';
import 'package:http_parser/http_parser.dart';

class ProviderError implements Exception {
  const ProviderError(this.message);
  final String message;
}

class GuideService {
  GuideService(this.client, {Uri? endpoint})
    : endpoint = endpoint ?? deployedEndpoint;
  final http.Client client;
  final Uri? endpoint;

  static final deployedEndpoint = Uri.tryParse(
    const String.fromEnvironment('DERMIS_GUIDE_URL'),
  );

  static bool supported(Uri? uri) =>
      uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      !uri.hasFragment;

  static const access = String.fromEnvironment('AIMONY_API_KEY');
  static final direct = Uri.https('genai.aimony.ir', '/v1/ask');

  Future<Guide> generate(
    String prompt, {
    Uint8List? photo,
    String? token,
  }) async => Guide(await _request(prompt, photo: photo, token: token));

  Future<Comparison> compare(
    String prompt, {
    Uint8List? photo,
    String? token,
  }) async =>
      Comparison(await _request(prompt, photo: photo, token: token, png: true));

  Future<Json> _request(
    String prompt, {
    Uint8List? photo,
    String? token,
    bool png = false,
  }) async {
    token ??= access.isEmpty ? null : access;
    if (token != null) {
      if (!RegExp(r'^[!-~]{8,512}$').hasMatch(token))
        throw const ProviderError('بررسی آنلاین فعلاً در دسترس نیست.');
      final request = http.MultipartRequest('POST', direct)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['model'] = 'gemini-4-hydrogen-medium'
        ..fields['prompt'] = prompt;
      if (photo != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'image',
            photo,
            filename: png ? 'pair.png' : 'scan.jpg',
            contentType: MediaType('image', png ? 'png' : 'jpeg'),
          ),
        );
      }
      return send(request, token);
    }
    final url = endpoint;
    if (!supported(url))
      throw const ProviderError('راهنمای آنلاین هنوز در دسترس نیست.');
    final request = http.Request('POST', url!)..followRedirects = false;
    request.headers['content-type'] = 'application/json';
    request.bodyBytes = utf8.encode(
      jsonEncode({
        'prompt': prompt,
        if (photo != null) 'image': base64Encode(photo),
      }),
    );
    return send(request, null);
  }

  Future<Json> send(http.BaseRequest request, String? token) async {
    final response = await client.send(request);
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      if (token != null && [401, 403].contains(response.statusCode)) {
        throw const ProviderError('بررسی آنلاین فعلاً در دسترس نیست.');
      }
      throw ProviderError(
        response.statusCode == 429
            ? 'راهنما مشغول است. کمی بعد دوباره تلاش کنید.'
            : 'راهنما موقتاً در دسترس نیست.',
      );
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 128 * 1024)
        throw const FormatException();
      bytes.add(chunk);
    }
    final body = utf8.decode(bytes.takeBytes());
    if (token != null && body.contains(token)) throw const FormatException();
    dynamic json = jsonDecode(body);
    if (token != null &&
        json is Map &&
        !json.containsKey('explanation') &&
        !json.containsKey('changes') &&
        json['retake'] != true) {
      final parts = json['candidates']?[0]?['content']?['parts'] as List?;
      json =
          json['text'] ??
          json['answer'] ??
          json['response'] ??
          parts
              ?.where((part) => part['thought'] != true)
              .map((part) => part['text'] ?? '')
              .join();
    }
    if (json is String) {
      json = jsonDecode(
        json.trim().replaceAll(RegExp(r'^```(?:json)?\s*|\s*```$'), ''),
      );
    }
    if (json is! Map<String, dynamic>) throw const FormatException();
    if (json['retake'] == true) {
      throw const ProviderError(
        'لطفاً یک عکس واضح از روبه‌رو و در نور ملایم بگیرید.',
      );
    }
    return json;
  }
}
