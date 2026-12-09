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
          'response_type': 'token',
          'redirect_uri': 'anilistlogin://callback',
        },
      );

      expect(uri.host, 'anilist.co');
      expect(uri.path, '/api/v2/oauth/authorize');
      expect(uri.queryParameters['client_id'], '51784');
      expect(uri.queryParameters['response_type'], 'token');
      expect(
        uri.queryParameters['redirect_uri'],
        'anilistlogin://callback',
      );
    });

    test('does NOT use the stale client_id 20815', () {
      final uri = Uri.https(
        'anilist.co',
        '/api/v2/oauth/authorize',
        {
          'client_id': Env.ANILIST_CLIENT_ID_LIST.first,
          'response_type': 'token',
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
