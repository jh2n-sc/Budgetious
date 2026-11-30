/// The redirect parameters captured after a provider sends the browser
/// (or deep link) back to Budgetious.
class OAuthCallback {
  const OAuthCallback(
      {this.code, this.state, this.error, this.errorDescription});

  final String? code;
  final String? state;
  final String? error;
  final String? errorDescription;

  bool get hasError => error != null;

  factory OAuthCallback.fromUri(Uri uri) {
    final params = uri.queryParameters;
    return OAuthCallback(
      code: params['code'],
      state: params['state'],
      error: params['error'],
      errorDescription: params['error_description'],
    );
  }

  /// Dropbox returns `oauth_token` instead of `code`; normalize it here.
  factory OAuthCallback.fromDropboxUri(Uri uri) {
    final params = uri.queryParameters;
    return OAuthCallback(
      code: params['code'] ?? params['oauth_token'],
      state: params['state'],
      error: params['error'],
      errorDescription: params['error_description'],
    );
  }
}
