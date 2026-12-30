import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('fetch')
external JSPromise<JSAny?> _jsFetch(JSAny input);

Future<({int statusCode, String body})> httpGetString(
  Uri uri, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final raw = await _jsFetch(uri.toString().toJS).toDart.timeout(timeout);
  final response = raw as web.Response;
  final bodyText = await response.text().toDart.timeout(timeout);
  return (statusCode: response.status, body: bodyText.toDart);
}
