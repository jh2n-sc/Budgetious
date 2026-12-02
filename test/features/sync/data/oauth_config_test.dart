import 'package:budgetious/features/sync/data/oauth_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OAuthConfig.googleReversedClientIdScheme', () {
    test('reverses a standard Google OAuth client ID', () {
      expect(
        OAuthConfig.googleReversedClientIdScheme(
          '123456-abcdef.apps.googleusercontent.com',
        ),
        'com.googleusercontent.apps.123456-abcdef',
      );
    });

    test('returns null for empty or non-Google client IDs', () {
      expect(OAuthConfig.googleReversedClientIdScheme(''), isNull);
      expect(
        OAuthConfig.googleReversedClientIdScheme('custom-client-id'),
        isNull,
      );
    });
  });
}
