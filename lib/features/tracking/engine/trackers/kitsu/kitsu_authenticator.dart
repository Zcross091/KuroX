import 'package:flutter/material.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/router/app_router.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/shared/widgets/app_dialog.dart';

class KitsuAuthenticator extends Authenticator {
  String? _refreshToken;
  DateTime? _expiresAt;

  @override
  String? get lastRefreshToken => _refreshToken;

  @override
  DateTime? get lastTokenExpiresAt => _expiresAt;

  void _captureSession(dynamic json) {
    if (json is! Map) return;
    final refresh = json['refresh_token']?.toString();
    if (refresh != null && refresh.isNotEmpty) {
      _refreshToken = refresh;
    }
    final expiresIn = json['expires_in'];
    final seconds = expiresIn is num
        ? expiresIn.toInt()
        : int.tryParse(expiresIn?.toString() ?? '');
    if (seconds != null && seconds > 0) {
      _expiresAt = DateTime.now().toUtc().add(Duration(seconds: seconds));
    }
  }

  Future<Map<String, dynamic>?> _requestToken(Map<String, dynamic> body) async {
    try {
      final response = await HTTP().post(
        'https://kitsu.io/api/oauth/token',
        body: body,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );
      final json = response.json;
      if (json is Map && json['access_token'] != null) {
        return Map<String, dynamic>.from(json);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<String?> refreshAccessToken(String refreshToken) async {
    final json = await _requestToken({
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
    });
    final accessToken = json?['access_token']?.toString();
    if (accessToken == null || accessToken.isEmpty) return null;
    _captureSession(json);
    return accessToken;
  }

  @override
  String get providerName => TrackerType.kitsu.name;

  @override
  List<String> get apiHosts => ['kitsu.io'];

  @override
  String get redirectUri => '';

  @override
  String get callbackScheme => '';

  @override
  Future<String> performLogin() async {
    final context = rootNavigatorKey.currentContext;
    if (context == null) {
      throw Exception('Kitsu Auth Error: No UI context available for login.');
    }

    final result = await AppDialog.show<String>(
      context: context,
      barrierDismissible: false,
      title: 'Login to Kitsu',
      showCloseButton: true,
      child: _KitsuLoginForm(onSession: _captureSession),
    );

    if (result == null || result.isEmpty) {
      throw Exception('Kitsu login cancelled.');
    }

    return result;
  }
}

class _KitsuLoginForm extends StatefulWidget {
  final void Function(dynamic json) onSession;

  const _KitsuLoginForm({required this.onSession});

  @override
  State<_KitsuLoginForm> createState() => _KitsuLoginFormState();
}

class _KitsuLoginFormState extends State<_KitsuLoginForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Please enter both email/username and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final http = HTTP();
      final response = await http.post(
        'https://kitsu.io/api/oauth/token',
        body: {
          "grant_type": "password",
          "username": email,
          "password": password,
        },
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
      );

      final json = response.json;
      final String? accessToken = json is Map ? json['access_token']?.toString() : null;

      if (accessToken != null && accessToken.isNotEmpty) {
        widget.onSession(json);
        if (mounted) Navigator.of(context).pop(accessToken);
      } else {
        final err = json is Map ? (json['error_description'] ?? json['error']) : null;
        throw Exception(err ?? 'Failed to retrieve access token.');
      }
    } catch (e) {
      String msg = 'Failed to login. Please check your credentials.';
      final str = e.toString();
      if (str.contains('invalid_grant') ||
          str.contains('Invalid credentials')) {
        msg = 'Invalid email/username or password.';
      } else if (str.isNotEmpty) {
        msg = str
            .replaceAll('Exception: ', '')
            .replaceAll('HttpException: ', '');
      }
      if (mounted) {
        setState(() {
          _error = msg;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Enter your Kitsu email (or username) and password to sync your library.',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _emailController,
          decoration: const InputDecoration(
            labelText: 'Email or Username',
            prefixIcon: Icon(Icons.person_outline),
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          enabled: !_isLoading,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
          ),
          onSubmitted: (_) => _login(),
          enabled: !_isLoading,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _isLoading
                  ? null
                  : () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _isLoading ? null : _login,
              child: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Login'),
            ),
          ],
        ),
      ],
    );
  }
}
