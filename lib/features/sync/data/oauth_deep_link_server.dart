import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

import 'oauth_callback.dart';

/// Catches the OAuth redirect on mobile through the `budgetious://` deep link.
class OAuthDeepLinkServer {
  const OAuthDeepLinkServer({this.scheme = 'budgetious', this.host = 'oauth'});

  final String scheme;
  final String host;

  Future<OAuthCallback?> captureCallback(Uri authorizationUri) async {
    final appLinks = AppLinks();
    final completer = Completer<OAuthCallback?>();

    void handle(Uri uri) {
      if (uri.scheme == scheme && uri.host == host && !completer.isCompleted) {
        completer.complete(OAuthCallback.fromDropboxUri(uri));
      }
    }

    final initialLink = await appLinks.getInitialLink();
    if (initialLink != null) {
      handle(initialLink);
    }

    final subscription = appLinks.uriLinkStream.listen(handle, onError: (_) {});

    final launched = await launchUrl(
      authorizationUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && !completer.isCompleted) {
      completer.complete(null);
    }

    try {
      return await completer.future.timeout(const Duration(minutes: 5));
    } on TimeoutException {
      return null;
    } finally {
      await subscription.cancel();
    }
  }
}
