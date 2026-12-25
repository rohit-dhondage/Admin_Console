import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/in_memory_token_store.dart';
import '../data/admin_auth_repository.dart';
import '../data/models/auth_models.dart';

enum AdminLoginStep { credentials, mfa }

class AdminAuthState {
  const AdminAuthState({
    this.isAuthenticated = false,
    this.step = AdminLoginStep.credentials,
    this.profile,
    this.isSubmitting = false,
    this.isLockedOut = false,
    this.signedOutForInactivity = false,
    this.errorMessage,
    this.fieldErrors = const <String, String>{},
  });

  final bool isAuthenticated;
  final AdminLoginStep step;
  final AdminProfile? profile;
  final bool isSubmitting;
  final bool isLockedOut;
  final bool signedOutForInactivity;
  final String? errorMessage;
  final Map<String, String> fieldErrors;

  AdminAuthState copyWith({
    bool? isAuthenticated,
    AdminLoginStep? step,
    AdminProfile? profile,
    bool clearProfile = false,
    bool? isSubmitting,
    bool? isLockedOut,
    bool? signedOutForInactivity,
    String? errorMessage,
    bool clearError = false,
    Map<String, String>? fieldErrors,
  }) {
    return AdminAuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      step: step ?? this.step,
      profile: clearProfile ? null : (profile ?? this.profile),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isLockedOut: isLockedOut ?? this.isLockedOut,
      signedOutForInactivity:
          signedOutForInactivity ?? this.signedOutForInactivity,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }
}

class AdminAuthController extends Notifier<AdminAuthState> {
  @override
  AdminAuthState build() {
    final store = ref.watch(inMemoryTokenStoreProvider);
    return AdminAuthState(isAuthenticated: store.hasTokens);
  }

  AdminAuthRepository get _repo => ref.read(adminAuthRepositoryProvider);
  InMemoryTokenStore get _store => ref.read(inMemoryTokenStoreProvider);

  Future<bool> submitCredentials({
    required String email,
    required String password,
  }) async {
    if (state.isSubmitting || state.isLockedOut) return false;
    state = state.copyWith(
      isSubmitting: true,
      signedOutForInactivity: false,
      clearError: true,
      fieldErrors: const <String, String>{},
    );

    final res = await _repo.login(email: email, password: password);
    switch (res) {
      case AdminSuccess(:final value):
        if (value.challengeToken.isEmpty) {
          state = state.copyWith(
            isSubmitting: false,
            errorMessage: 'Server did not return an MFA challenge token.',
          );
          return false;
        }
        _store.saveChallengeToken(value.challengeToken);
        state = state.copyWith(
          isSubmitting: false,
          step: AdminLoginStep.mfa,
          clearError: true,
        );
        return true;
      case AdminError(:final failure):
        final appErr = failure is AppFailure
            ? failure
            : const AppFailure(message: 'Unable to sign in.');
        state = state.copyWith(
          isSubmitting: false,
          isLockedOut: appErr.isLocked,
          errorMessage: appErr.message,
          fieldErrors: appErr.fieldErrors,
        );
        return false;
    }
  }

  Future<bool> verifyTotp(String totpCode) async {
    if (state.isSubmitting) return false;
    final challenge = _store.challengeToken;
    if (challenge == null || challenge.isEmpty) {
      state = state.copyWith(
        step: AdminLoginStep.credentials,
        errorMessage: 'MFA challenge expired. Please sign in again.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      fieldErrors: const <String, String>{},
    );

    final res = await _repo.verifyMfa(
      challengeToken: challenge,
      totpCode: totpCode,
    );
    switch (res) {
      case AdminSuccess(:final value):
        if (value.accessToken.isEmpty || value.refreshToken.isEmpty) {
          state = state.copyWith(
            isSubmitting: false,
            errorMessage: 'Server did not return valid session tokens.',
          );
          return false;
        }
        _store.saveTokens(
          accessToken: value.accessToken,
          refreshToken: value.refreshToken,
        );
        AdminProfile? profile = value.admin;
        if (profile == null) {
          final meRes = await _repo.fetchMe();
          if (meRes is AdminSuccess<AdminProfile>) {
            profile = meRes.value;
          }
        }
        state = AdminAuthState(
          isAuthenticated: true,
          profile: profile,
        );
        return true;
      case AdminError(:final failure):
        final appErr = failure is AppFailure
            ? failure
            : const AppFailure(message: 'Invalid authenticator code.');
        state = state.copyWith(
          isSubmitting: false,
          isLockedOut: appErr.isLocked,
          errorMessage: appErr.message,
          fieldErrors: appErr.fieldErrors,
        );
        return false;
    }
  }

  void backToCredentials() {
    _store.clearChallengeToken();
    state = state.copyWith(
      step: AdminLoginStep.credentials,
      clearError: true,
      fieldErrors: const <String, String>{},
    );
  }

  Future<void> refreshProfile() async {
    if (!state.isAuthenticated) return;
    final res = await _repo.fetchMe();
    if (res is AdminSuccess<AdminProfile>) {
      state = state.copyWith(profile: res.value);
    }
  }

  Future<void> logout({bool forInactivity = false}) async {
    final refresh = _store.refreshToken;
    if (refresh != null && refresh.isNotEmpty) {
      await _repo.logout(refreshToken: refresh);
    }
    _store.clear();
    state = AdminAuthState(
      isAuthenticated: false,
      signedOutForInactivity: forInactivity,
    );
  }

  void forceExpire({bool forInactivity = false}) {
    _store.clear();
    state = AdminAuthState(
      isAuthenticated: false,
      signedOutForInactivity: forInactivity,
      errorMessage: forInactivity
          ? null
          : 'Your session has expired. Please sign in again.',
    );
  }
}

final adminAuthControllerProvider =
    NotifierProvider<AdminAuthController, AdminAuthState>(
  AdminAuthController.new,
);
