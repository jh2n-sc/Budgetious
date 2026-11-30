import 'dart:async';
import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

import 'oauth_callback.dart';

/// Starts a local HTTP server to catch an OAuth redirect on desktop.
///
/// The authorization URL is opened in the system browser; once the provider
/// redirects back to `http://localhost:<port>/oauth` the redirect parameters
/// are returned to the caller.
class OAuthLoopbackServer {
  const OAuthLoopbackServer({this.port = 8899, this.path = '/oauth'});

  final int port;
  final String path;

  Future<OAuthCallback?> captureCallback(Uri authorizationUri) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    final completer = Completer<OAuthCallback?>();

    server.listen((request) async {
      if (request.uri.path == path) {
        final callback = OAuthCallback.fromDropboxUri(request.uri);
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<html><body><p>You can close this window and return to '
          'Budgetious.</p></body></html>',
        );
        await request.response.close();
        if (!completer.isCompleted) {
          completer.complete(callback);
        }
        await server.close(force: true);
      } else {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      }
    });

    // The browser may not open; fail the flow instead of waiting forever.
    final launched = await launchUrl(
      authorizationUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      await server.close(force: true);
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }

    return completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () async {
        await server.close(force: true);
        return null;
      },
    );
  }
}
