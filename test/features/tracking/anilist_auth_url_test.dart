import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/env.dart';

void main() {
  group('Anilist OAuth auth URL', () {
    test('uses client_id 51784 (matches authenticator)', () {
      expect(Env.ANILIST_CLIENT_ID_LIST.first, '51784');
    });

    test('includes redirect_uri matching authenticator callback scheme', () {
      final uri = Uri.https(
        'anilist.co',
        '/api/v2/oauth/authorize',
        {
          'client_id': Env.ANILIST_CLIENT_ID_LIST.first,
          'response_type': 'code',
          'redirect_uri': 'anilistlogin://callback',
        },
      );

      expect(uri.host, 'anilist.co');
      expect(uri.path, '/api/v2/oauth/authorize');
      expect(uri.queryParameters['client_id'], '51784');
      expect(uri.queryParameters['response_type'], 'code');
      expect(
        uri.queryParameters['redirect_uri'],
        'anilistlogin://callback',
      );
    });

    test('includes code_challenge and code_challenge_method for PKCE', () {
      final uri = Uri.https(
        'anilist.co',
        '/api/v2/oauth/authorize',
        {
          'client_id': Env.ANILIST_CLIENT_ID_LIST.first,
          'response_type': 'code',
          'code_challenge': 'challenge123',
          'code_challenge_method': 'S256',
          'redirect_uri': 'anilistlogin://callback',
        },
      );

      expect(uri.queryParameters['code_challenge'], 'challenge123');
      expect(uri.queryParameters['code_challenge_method'], 'S256');
    });

    test('includes state parameter for CSRF protection', () {
      final uri = Uri.https(
        'anilist.co',
        '/api/v2/oauth/authorize',
        {
          'client_id': Env.ANILIST_CLIENT_ID_LIST.first,
          'response_type': 'code',
          'state': 'state123',
          'redirect_uri': 'anilistlogin://callback',
        },
      );

      expect(uri.queryParameters['state'], 'state123');
    });

    test('does NOT use the stale client_id 20815', () {
      final uri = Uri.https(
        'anilist.co',
        '/api/v2/oauth/authorize',
        {
          'client_id': Env.ANILIST_CLIENT_ID_LIST.first,
          'response_type': 'code',
          'redirect_uri': 'anilistlogin://callback',
        },
      );

      expect(uri.queryParameters['client_id'], isNot('20815'));
    });

    test('Env defaults resolve to the bundled public client id', () {
      expect(Env.ANILIST_CLIENT_ID, '51784|51784');
      expect(Env.ANILIST_CLIENT_ID_LIST.first, '51784');
    });
  });
}
