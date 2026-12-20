import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/engine/trackers/anilist/anilist_authenticator.dart';

void main() {
  group('AnilistAuthenticator OAuth flow', () {
    test('Env defaults resolve to bundled public client id with no secret', () {
      expect(Env.ANILIST_CLIENT_ID, '51784|51784');
      expect(Env.ANILIST_CLIENT_ID_LIST.first, '51784');
      expect(Env.ANILIST_CLIENT_SECRET, isEmpty);
    });

    test('uses implicit grant without PKCE when no client secret is set', () {
      final auth = AnilistAuthenticator();
      expect(auth.useImplicitGrant, isTrue);

      final uri = auth.buildAuthorizationUri(state: 'state123');
      expect(uri.host, 'anilist.co');
      expect(uri.path, '/api/v2/oauth/authorize');
      expect(uri.queryParameters['client_id'], '51784');
      expect(uri.queryParameters['client_id'], isNot('20815'));
      expect(uri.queryParameters['response_type'], 'token');
      expect(uri.queryParameters['redirect_uri'], 'anilistlogin://callback');
      expect(uri.queryParameters['state'], 'state123');
      expect(uri.queryParameters.containsKey('code_challenge'), isFalse);
      expect(uri.queryParameters.containsKey('code_challenge_method'), isFalse);
      expect(uri.queryParameters.containsKey('scope'), isFalse);
    });

    test('uses authorization code grant without PKCE when custom secret is set', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
      );
      expect(auth.useImplicitGrant, isFalse);

      final uri = auth.buildAuthorizationUri(state: 'state456');
      expect(uri.queryParameters['client_id'], '99999');
      expect(uri.queryParameters['response_type'], 'code');
      expect(uri.queryParameters['redirect_uri'], 'anilistlogin://callback');
      expect(uri.queryParameters['state'], 'state456');
      expect(uri.queryParameters.containsKey('code_challenge'), isFalse);
      expect(uri.queryParameters.containsKey('code_challenge_method'), isFalse);
      expect(uri.queryParameters.containsKey('scope'), isFalse);
    });

    test('falls back to implicit grant when custom credentials have empty secret', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: '',
        ),
      );
      expect(auth.useImplicitGrant, isTrue);
      expect(
        auth.buildAuthorizationUri(state: 's').queryParameters['response_type'],
        'token',
      );
    });

    test('accepts valid implicit grant callback matching state', () {
      final auth = AnilistAuthenticator();
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin://callback#access_token=tok_abc&token_type=Bearer&state=expected_state',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_abc');
      expect(res.code, isNull);
    });

    test('sanitizes callback URL missing double slash', () {
      final auth = AnilistAuthenticator();
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin:callback#access_token=tok_xyz&state=expected_state',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_xyz');
    });

    test('accepts valid authorization code callback matching state', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
      );
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin://callback?code=code_123&state=expected_state',
        expectedState: 'expected_state',
      );
      expect(res.code, 'code_123');
      expect(res.accessToken, isNull);
    });

    test('rejects callback with missing state', () {
      final auth = AnilistAuthenticator();
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl: 'anilistlogin://callback#access_token=tok_abc',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Missing or mismatched state'),
          ),
        ),
      );
    });

    test('rejects callback with empty state', () {
      final auth = AnilistAuthenticator();
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl: 'anilistlogin://callback#access_token=tok_abc&state=',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Missing or mismatched state'),
          ),
        ),
      );
    });

    test('rejects callback with mismatched state', () {
      final auth = AnilistAuthenticator();
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl:
              'anilistlogin://callback#access_token=tok_abc&state=wrong_state',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Missing or mismatched state'),
          ),
        ),
      );
    });

    test('rejects callback when expectedState is missing', () {
      final auth = AnilistAuthenticator();
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl:
              'anilistlogin://callback#access_token=tok_abc&state=some_state',
          expectedState: null,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('throws descriptive error when callback contains OAuth error', () {
      final auth = AnilistAuthenticator();
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl:
              'anilistlogin://callback?error=access_denied&error_description=User+denied',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('access_denied - User denied'),
          ),
        ),
      );
    });
  });
}
