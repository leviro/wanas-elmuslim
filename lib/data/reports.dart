/// A mistake in the content, sent to the developer. Nothing about the person is
/// sent: the place in the app, what they wrote and the app's version.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef ContentReport = ({
  /// Where, such as `dhikr rn0x:1:3` or `tahara 65365`.
  String ref,
  String message,

  /// The start of the reported text, so it can be found.
  String excerpt,
  String version,
});

final Uri _endpoint = Uri.parse('https://api.wanas-elmuslim.com/report');

/// True once the server has it.
Future<bool> sendReport(ContentReport report) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.postUrl(_endpoint);
    request.headers.contentType = ContentType.json;
    request.add(
      utf8.encode(
        jsonEncode({
          'ref': report.ref,
          'message': report.message,
          'excerpt': report.excerpt,
          'version': report.version,
        }),
      ),
    );
    final response = await request.close().timeout(const Duration(seconds: 20));
    await response.drain<void>();
    return response.statusCode == HttpStatus.ok;
  } on Exception {
    return false;
  } finally {
    client.close(force: true);
  }
}
