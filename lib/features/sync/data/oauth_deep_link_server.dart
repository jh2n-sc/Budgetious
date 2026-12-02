import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'oauth_callback.dart';

/// Catches the OAuth redirect on mobile.
///
/// On iOS, uses Apple's native `ASWebAuthenticationSession` via MethodChannel
/// so authentication runs inside an in-app sheet and intercepts custom URL
/// schemes (`budgetious://` and `com.googleusercontent.apps.*:/oauth2redirect`)
/// without bouncing through external Safari.
/// On Android, opens Chrome Custom Tabs and listens via `app_links`.
class OAuthDeepLinkServer {
  const OAuthDeepLinkServer({this.scheme = 'budgetious', this.host = 'oauth'});

  static const MethodChannel _iosWebAuthChannel = MethodChannel(
    'app.budgetious/web_auth',
  );

  final String scheme;
  final String host;

  Future<OAuthCallback?> captureCallback(
    Uri authorizationUri, {
    Uri? redirectUri,
  }) async {
    final expectedScheme = redirectUri?.scheme ?? scheme;
    final expectedHost = redirectUri?.host ?? host;
    final expectedPath = redirectUri?.path ?? '';

    if (Platform.isIOS) {
      try {
        final callbackUrl = await _iosWebAuthChannel.invokeMethod<String>(
          'authenticate',
          <String, String>{
            'url': authorizationUri.toString(),
            'callbackScheme': expectedScheme,
          },
        );
        if (callbackUrl == null || callbackUrl.isEmpty) {
          return null;
        }
        return OAuthCallback.fromDropboxUri(Uri.parse(callbackUrl));
      } on PlatformException {
        return null;
      }
    }

    final appLinks = AppLinks();
    final completer = Completer<OAuthCallback?>();

    void handle(Uri uri) {
      final pathMatches = expectedPath.isEmpty || uri.path == expectedPath;
      if (uri.scheme == expectedScheme &&
          uri.host == expectedHost &&
          pathMatches &&
          !completer.isCompleted) {
        completer.complete(OAuthCallback.fromDropboxUri(uri));
      }
    }

    final subscription = appLinks.uriLinkStream.listen(handle, onError: (_) {});

    final launched = await launchUrl(
      authorizationUri,
      mode: LaunchMode.inAppBrowserView,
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
      try {
        await closeInAppWebView();
      } catch (_) {
        // Ignore when the platform view was already dismissed by the user.
      }
    }
  }
}
