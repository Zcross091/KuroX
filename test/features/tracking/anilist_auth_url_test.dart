import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/auth/providers/auth_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/engine/trackers/anilist/anilist_authenticator.dart';

void main() {
  group('Anilist OAuth config resolution', () {
    test('Env defaults resolve to bundled public client id with no secret', () {
      expect(Env.ANILIST_CLIENT_ID, '51784|51784');
      expect(Env.ANILIST_CLIENT_ID_LIST.first, '51784');
      expect(Env.ANILIST_CLIENT_SECRET, isEmpty);
    });

    test('blank/whitespace custom client ID falls back to bundled credentials', () {
      final config = resolveAnilistOAuthConfig(
        customCredentials: const TrackerCredentials(
          clientId: '  ',
          clientSecret: ' x ',
        ),
        bundledClientIds: const ['51784'],
        bundledClientSecrets: const [''],
        isDesktop: false,
      );
      expect(config.isCustom, isFalse);
      expect(config.clientId, '51784');
      expect(config.clientSecret, isEmpty);
      expect(config.useImplicitGrant, isTrue);
    });

    test('custom ID must not inherit bundled secret', () {
      final config = resolveAnilistOAuthConfig(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: '',
        ),
        bundledClientIds: const ['51784'],
        bundledClientSecrets: const ['bundled-secret'],
        isDesktop: false,
      );
      expect(config.isCustom, isTrue);
      expect(config.clientId, '99999');
      expect(config.clientSecret, isEmpty);
      expect(config.useImplicitGrant, isTrue);
    });

    test('platform ordering picks last on desktop and first on mobile', () {
      final desktop = resolveAnilistOAuthConfig(
        bundledClientIds: const ['mobileId', 'desktopId'],
        bundledClientSecrets: const ['mobileSec', 'desktopSec'],
        isDesktop: true,
      );
      expect(desktop.clientId, 'desktopId');
      expect(desktop.clientSecret, 'desktopSec');
      expect(desktop.useImplicitGrant, isFalse);

      final mobile = resolveAnilistOAuthConfig(
        bundledClientIds: const ['mobileId', 'desktopId'],
        bundledClientSecrets: const ['mobileSec', 'desktopSec'],
        isDesktop: false,
      );
      expect(mobile.clientId, 'mobileId');
      expect(mobile.clientSecret, 'mobileSec');
    });

    test('single bundled value applies to both platforms', () {
      for (final isDesktop in [true, false]) {
        final config = resolveAnilistOAuthConfig(
          bundledClientIds: const ['onlyId'],
          bundledClientSecrets: const ['onlySec'],
          isDesktop: isDesktop,
        );
        expect(config.clientId, 'onlyId');
        expect(config.clientSecret, 'onlySec');
      }
    });

    test('empty or blank bundled entries fall back to defaults', () {
      final empty = resolveAnilistOAuthConfig(
        bundledClientIds: const [],
        bundledClientSecrets: const [],
        isDesktop: false,
      );
      expect(empty.clientId, '51784');
      expect(empty.clientSecret, isEmpty);

      final blank = resolveAnilistOAuthConfig(
        bundledClientIds: const ['  '],
        bundledClientSecrets: const ['  '],
        isDesktop: false,
      );
      expect(blank.clientId, '51784');
      expect(blank.clientSecret, isEmpty);
    });
  });

  group('Anilist authorization URI', () {
    test('uses implicit grant without redirect_uri or PKCE by default', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      expect(auth.useImplicitGrant, isTrue);

      final uri = auth.buildAuthorizationUri(state: 'state123');
      expect(uri.host, 'anilist.co');
      expect(uri.path, '/api/v2/oauth/authorize');
      expect(uri.queryParameters['client_id'], '51784');
      expect(uri.queryParameters['response_type'], 'token');
      expect(uri.queryParameters['state'], 'state123');
      expect(uri.queryParameters.containsKey('redirect_uri'), isFalse);
      expect(uri.queryParameters.containsKey('code_challenge'), isFalse);
      expect(uri.queryParameters.containsKey('code_challenge_method'), isFalse);
      expect(uri.queryParameters.containsKey('scope'), isFalse);
    });

    test('uses authorization code grant with redirect_uri when custom secret is set', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
        isDesktop: false,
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

    test('custom ID with blank or whitespace secret uses implicit grant', () {
      for (final secret in ['', '   ']) {
        final auth = AnilistAuthenticator(
          customCredentials: TrackerCredentials(
            clientId: ' 99999 ',
            clientSecret: secret,
          ),
          isDesktop: false,
        );
        expect(auth.useImplicitGrant, isTrue);
        final uri = auth.buildAuthorizationUri(state: 's');
        expect(uri.queryParameters['client_id'], '99999');
        expect(uri.queryParameters['response_type'], 'token');
        expect(uri.queryParameters.containsKey('redirect_uri'), isFalse);
      }
    });

    test('PIN authorization URI omits redirect_uri for implicit and uses pin redirect for code', () {
      final implicitAuth = AnilistAuthenticator(isDesktop: false);
      final implicitUri = implicitAuth.buildPinAuthorizationUri();
      expect(implicitUri.queryParameters['client_id'], '51784');
      expect(implicitUri.queryParameters['response_type'], 'token');
      expect(implicitUri.queryParameters.containsKey('redirect_uri'), isFalse);

      final codeAuth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
        isDesktop: false,
      );
      final codeUri = codeAuth.buildPinAuthorizationUri();
      expect(codeUri.queryParameters['client_id'], '99999');
      expect(codeUri.queryParameters['response_type'], 'code');
      expect(
        codeUri.queryParameters['redirect_uri'],
        'https://anilist.co/api/v2/oauth/pin',
      );
    });
  });

  group('Anilist callback parsing', () {
    test('accepts implicit fragment token with matching state', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin://callback#access_token=tok_abc&token_type=Bearer&state=expected_state',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_abc');
      expect(res.code, isNull);
    });

    test('accepts implicit fragment token without state (AniList behavior)', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin://callback#access_token=tok_abc&token_type=Bearer&expires_in=31536000',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_abc');
      expect(res.code, isNull);
    });

    test('accepts implicit fragment token with empty state', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      final res = auth.parseAndValidateCallback(
        callbackUrl: 'anilistlogin://callback#access_token=tok_abc&state=',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_abc');
    });

    test('rejects callback with mismatched state', () {
      final auth = AnilistAuthenticator(isDesktop: false);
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
            contains('Mismatched state'),
          ),
        ),
      );
    });

    test('rejects callback when expectedState is null or empty', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      for (final expected in [null, '']) {
        expect(
          () => auth.parseAndValidateCallback(
            callbackUrl:
                'anilistlogin://callback#access_token=tok_abc&state=some_state',
            expectedState: expected,
          ),
          throwsA(isA<Exception>()),
        );
      }
    });

    test('accepts query-string access token', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      final res = auth.parseAndValidateCallback(
        callbackUrl: 'anilistlogin://callback?access_token=tok_query',
        expectedState: 'expected_state',
      );
      expect(res.accessToken, 'tok_query');
    });

    test('sanitizes callback URL missing double slash', () {
      final auth = AnilistAuthenticator(isDesktop: false);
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
        isDesktop: false,
      );
      final res = auth.parseAndValidateCallback(
        callbackUrl:
            'anilistlogin://callback?code=code_123&state=expected_state',
        expectedState: 'expected_state',
      );
      expect(res.code, 'code_123');
      expect(res.accessToken, isNull);
    });

    test('accepts authorization code callback without state (defensive)', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
        isDesktop: false,
      );
      final res = auth.parseAndValidateCallback(
        callbackUrl: 'anilistlogin://callback?code=code_123',
        expectedState: 'expected_state',
      );
      expect(res.code, 'code_123');
    });

    test('rejects authorization code callback with mismatched state', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
        isDesktop: false,
      );
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl:
              'anilistlogin://callback?code=code_123&state=wrong_state',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Mismatched state'),
          ),
        ),
      );
    });

    test('throws descriptive error when callback contains OAuth error in query or fragment', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      for (final url in [
        'anilistlogin://callback?error=access_denied&error_description=User+denied',
        'anilistlogin://callback#error=access_denied&error_description=User+denied',
      ]) {
        expect(
          () => auth.parseAndValidateCallback(
            callbackUrl: url,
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
      }
    });

    test('throws when implicit callback has neither token nor error', () {
      final auth = AnilistAuthenticator(isDesktop: false);
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl: 'anilistlogin://callback?state=expected_state',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Failed to obtain access token'),
          ),
        ),
      );
    });

    test('throws when code callback has no code', () {
      final auth = AnilistAuthenticator(
        customCredentials: const TrackerCredentials(
          clientId: '99999',
          clientSecret: 'super-secret',
        ),
        isDesktop: false,
      );
      expect(
        () => auth.parseAndValidateCallback(
          callbackUrl: 'anilistlogin://callback?state=expected_state',
          expectedState: 'expected_state',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Failed to obtain authorization code'),
          ),
        ),
      );
    });
  });

  group('Anilist token exchange helpers', () {
    final auth = AnilistAuthenticator(isDesktop: false);

    test('builds form-urlencoded token request body', () {
      final body = auth.buildTokenRequestBody(
        clientId: '51784',
        clientSecret: 'sec ret',
        code: 'a/b+c',
        redirectUri: 'anilistlogin://callback',
      );

      final encodedRedirect = Uri.encodeQueryComponent(
        'anilistlogin://callback',
      );
      expect(body.split('&').length, 5);
      expect(body, contains('grant_type=authorization_code'));
      expect(body, contains('redirect_uri=$encodedRedirect'));
      expect(body, contains('code=${Uri.encodeQueryComponent('a/b+c')}'));
      expect(
        body,
        contains('client_secret=${Uri.encodeQueryComponent('sec ret')}'),
      );

      final decoded = Uri.splitQueryString(body);
      expect(decoded['grant_type'], 'authorization_code');
      expect(decoded['client_id'], '51784');
      expect(decoded['client_secret'], 'sec ret');
      expect(decoded['code'], 'a/b+c');
      expect(decoded['redirect_uri'], 'anilistlogin://callback');
    });

    test('parses successful token response', () {
      expect(
        auth.parseTokenResponse(
          statusCode: 200,
          body:
              '{"access_token":"tok","token_type":"Bearer","expires_in":31536000}',
        ),
        'tok',
      );
      expect(
        auth.parseTokenResponse(statusCode: 200, body: '{"token":"legacy"}'),
        'legacy',
      );
    });

    test('surfaces invalid_client error details', () {
      expect(
        () => auth.parseTokenResponse(
          statusCode: 401,
          body:
              '{"error":"invalid_client","message":"Client authentication failed"}',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('invalid_client'),
              contains('Client authentication failed'),
            ),
          ),
        ),
      );
    });

    test('surfaces error, message, and hint from unsupported_grant_type', () {
      expect(
        () => auth.parseTokenResponse(
          statusCode: 400,
          body:
              '{"error":"unsupported_grant_type","message":"The authorization grant type is not supported by the authorization server.","hint":"Check that all required parameters have been provided"}',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('unsupported_grant_type'),
              contains('The authorization grant type is not supported'),
              contains('Check that all required parameters have been provided'),
            ),
          ),
        ),
      );
    });

    test('truncates non-JSON error body', () {
      final longBody = '<html>${'x' * 500}</html>';
      expect(
        () => auth.parseTokenResponse(statusCode: 500, body: longBody),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('HTTP 500'),
              contains('...'),
              predicate<String>((m) => m.length < 500),
            ),
          ),
        ),
      );
    });

    test('throws when 200 response has no access token', () {
      expect(
        () => auth.parseTokenResponse(
          statusCode: 200,
          body: '{"token_type":"Bearer"}',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('Anilist manual input extraction', () {
    final auth = AnilistAuthenticator(isDesktop: false);

    test('extracts and decodes code from redirect URL', () {
      expect(
        auth.extractCodeFromInput(
          'anilistlogin://callback?code=abc123&state=s',
        ),
        'abc123',
      );
      expect(
        auth.extractCodeFromInput(
          'anilistlogin://callback?code=a%2Fb&state=s',
        ),
        'a/b',
      );
    });

    test('returns null for raw token and access_token URL', () {
      expect(
        auth.extractCodeFromInput('eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig'),
        isNull,
      );
      expect(
        auth.extractCodeFromInput(
          'anilistlogin://callback#access_token=abc&token_type=Bearer',
        ),
        isNull,
      );
    });

    test('resolveManualInput passes through access tokens', () async {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig';
      expect(await auth.resolveManualInput(jwt), jwt);
      expect(
        await auth.resolveManualInput(
          'anilistlogin://callback#access_token=tok_abc&token_type=Bearer',
        ),
        'anilistlogin://callback#access_token=tok_abc&token_type=Bearer',
      );
    });

    test('resolveManualInput requires a secret before exchanging a code', () async {
      await expectLater(
        auth.resolveManualInput(
          'anilistlogin://callback?code=abc123&state=s',
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Client Secret is required'),
          ),
        ),
      );
    });
  });

  group('Anilist platform options', () {
    test('uses webview on Windows/Linux and browser on mobile/macOS', () {
      expect(
        AnilistAuthenticator.isDesktopPlatform(
          isWindows: true,
          isLinux: false,
        ),
        isTrue,
      );
      expect(
        AnilistAuthenticator.isDesktopPlatform(
          isWindows: false,
          isLinux: true,
        ),
        isTrue,
      );
      expect(
        AnilistAuthenticator.isDesktopPlatform(
          isWindows: false,
          isLinux: false,
        ),
        isFalse,
      );
    });
  });

  group('TrackerCredentials trimming', () {
    test('trims fields and reports blank secret as unset', () {
      const creds = TrackerCredentials(clientId: ' 123 ', clientSecret: '  ');
      expect(creds.trimmedClientId, '123');
      expect(creds.trimmedClientSecret, isEmpty);
      expect(creds.hasClientId, isTrue);
      expect(creds.hasClientSecret, isFalse);
      expect(creds.isEmpty, isFalse);
      expect(creds.toMap(), {'clientId': '123', 'clientSecret': ''});
    });

    test('fromMap trims and blank credentials are empty', () {
      final blank = TrackerCredentials.fromMap({
        'clientId': '  ',
        'clientSecret': '  ',
      });
      expect(blank.isEmpty, isTrue);
      expect(blank.hasClientId, isFalse);

      final trimmed = TrackerCredentials.fromMap({
        'clientId': ' 42 ',
        'clientSecret': ' s ',
      });
      expect(trimmed.trimmedClientId, '42');
      expect(trimmed.trimmedClientSecret, 's');
    });
  });

  group('sanitizeAuthToken', () {
    test('strips Bearer prefix and extracts access_token from URL', () {
      expect(sanitizeAuthToken('  Bearer abc.def.ghi  '), 'abc.def.ghi');
      expect(
        sanitizeAuthToken(
          'anilistlogin://callback#access_token=abc%2Fdef&token_type=Bearer',
        ),
        'abc/def',
      );
      expect(
        sanitizeAuthToken('anilistlogin://callback?token=abc%20def'),
        'abc def',
      );
      expect(sanitizeAuthToken('   '), isEmpty);
    });

    test('returns raw JWT unchanged', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig';
      expect(sanitizeAuthToken(jwt), jwt);
    });
  });
}
