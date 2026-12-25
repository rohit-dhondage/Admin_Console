import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds Admin JWT tokens **strictly in memory only**.
///
/// SECURITY RULE: Never persist tokens to `localStorage`, `sessionStorage`,
/// cookies, IndexedDB, or `flutter_secure_storage`. A browser reload clears
/// this store and requires a fresh email + password + TOTP login.
class InMemoryTokenStore {
  String? _accessToken;
  String? _refreshToken;
  String? _challengeToken;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  String? get challengeToken => _challengeToken;

  bool get hasTokens =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      _refreshToken != null &&
      _refreshToken!.isNotEmpty;

  void saveTokens({
    required String accessToken,
    required String refreshToken,
  }) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _challengeToken = null;
  }

  void saveChallengeToken(String challengeToken) {
    _challengeToken = challengeToken;
  }

  void clearChallengeToken() {
    _challengeToken = null;
  }

  /// Clears every token held in memory (used on logout, refresh failure, or
  /// idle timeout).
  void clear() {
    _accessToken = null;
    _refreshToken = null;
    _challengeToken = null;
  }
}

final inMemoryTokenStoreProvider = Provider<InMemoryTokenStore>((ref) {
  return InMemoryTokenStore();
});
