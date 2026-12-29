import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

import 'advice.dart';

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

  Future<Guide> generate(String prompt, {Uint8List? photo}) async {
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
    final response = await client.send(request);
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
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
    final json = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (json is! Map<String, dynamic>) throw const FormatException();
    return Guide(json);
  }
}
