import 'dart:convert';
import 'dart:io';

Future<({int statusCode, String body})> httpGetString(
  Uri uri, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client.getUrl(uri).timeout(timeout);
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join();
    return (statusCode: response.statusCode, body: body);
  } finally {
    client.close(force: true);
  }
}
