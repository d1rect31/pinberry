import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';
import '../core/image_memory_cache.dart';
import '../core/pocketbase_client.dart';
import '../models/user_model.dart';

enum AuthStatus {
  initial,
  authenticating,
  authenticated,
  unauthenticated,
  error,
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final PocketBase _pb;
  StreamSubscription? _authSubscription;

  AuthNotifier(this._pb) : super(const AuthState()) {
    _init();
  }

  void _init() {
    _authSubscription = _pb.authStore.onChange.listen((event) {
      if (_pb.authStore.isValid && _pb.authStore.record != null) {
        final user = UserModel.fromRecord(_pb.authStore.record!);
        state = state.copyWith(status: AuthStatus.authenticated, user: user, clearError: true);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> checkAuth() async {
    state = state.copyWith(status: AuthStatus.authenticating);
    try {
      if (_pb.authStore.isValid && _pb.authStore.record != null) {
        final user = UserModel.fromRecord(_pb.authStore.record!);
        state = state.copyWith(status: AuthStatus.authenticated, user: user, clearError: true);
        
        // Optionally refresh auth in the background to confirm server validity
        try {
          final authResponse = await PocketBaseService.instance.executeWithAutoFailover(
            (pb) => pb.collection(AppConstants.usersCollection).authRefresh(),
          );
          final updatedUser = UserModel.fromRecord(authResponse.record);
          state = state.copyWith(status: AuthStatus.authenticated, user: updatedUser);
        } catch (_) {
          // Keep local auth if offline or refresh temporarily failed, unless token is expired
          if (!_pb.authStore.isValid) {
            await logout();
          }
        }
        return;
      }
      state = const AuthState(status: AuthStatus.unauthenticated);
    } catch (e) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> login(String identity, String password) async {
    state = state.copyWith(status: AuthStatus.authenticating, clearError: true);
    final targetUrl = _pb.baseURL;
    final cleanIdentity = identity.trim();

    if (kDebugMode) {
      debugPrint('[DEBUG Auth] Attempting login for "$cleanIdentity" at $targetUrl');
    }

    try {
      // DEBUG ONLY: Inject simulated network latency if enabled
      await AppConstants.simulateDebugLatency();

      final authResponse = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.usersCollection).authWithPassword(
          cleanIdentity,
          password,
        ),
      );

      if (kDebugMode) {
        debugPrint('[DEBUG Auth] Login successful for user: ${authResponse.record.id}');
      }
      final user = UserModel.fromRecord(authResponse.record);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        clearError: true,
      );
      return true;
    } on ClientException catch (e) {
      if (kDebugMode) {
        debugPrint('[DEBUG Auth] ClientException:');
        debugPrint('  - Status Code: ${e.statusCode}');
        debugPrint('  - Target URL: ${e.url ?? targetUrl}');
        debugPrint('  - Response Data: ${e.response}');
        debugPrint('  - Original Error: ${e.originalError}');
      }

      String msg;

      if (e.statusCode == 0) {
        // Network connection failed / unreachable
        final errorDetail = e.originalError != null ? ' (${e.originalError})' : '';
        msg = 'Cannot connect to backend at $targetUrl (Status 0)$errorDetail.\n'
            'Please verify that the NAS is reachable and PocketBase is running on port 8090.';
      } else if (e.statusCode == 400) {
        // Validation / Invalid credentials
        final respMsg = e.response['message'] as String?;
        final data = e.response['data'] as Map<String, dynamic>?;

        if (data != null && data.isNotEmpty) {
          final fieldErrors = data.entries.map((entry) {
            final val = entry.value;
            if (val is Map && val['message'] != null) {
              return '${entry.key}: ${val['message']}';
            }
            return '${entry.key}: $val';
          }).join(', ');
          msg = 'Invalid credentials or request: ${respMsg ?? 'Failed to authenticate'} ($fieldErrors)';
        } else if (respMsg != null && respMsg.isNotEmpty) {
          msg = 'Authentication failed (400): $respMsg';
        } else {
          msg = 'Invalid email/username or password.';
        }
      } else if (e.statusCode == 404) {
        msg = 'Endpoint or "${AppConstants.usersCollection}" collection not found (404) on $targetUrl.';
      } else if (e.statusCode >= 500) {
        msg = 'Server Error (${e.statusCode}): ${e.response['message'] ?? 'Internal Server Error'}';
      } else {
        msg = 'Login error (${e.statusCode}): ${e.response['message'] ?? e.toString()}';
      }

      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: msg,
      );
      return false;
    } catch (e, stack) {
      if (kDebugMode) {
        debugPrint('[DEBUG Auth] Unexpected error during login: $e\n$stack');
      }
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Connection error: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? username,
    List<int>? avatarBytes,
    String? avatarFilename,
  }) async {
    final currentUser = state.user;
    if (currentUser == null) return false;

    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name.trim();
      if (username != null) body['username'] = username.trim();

      final files = <http.MultipartFile>[];
      if (avatarBytes != null && avatarBytes.isNotEmpty) {
        files.add(http.MultipartFile.fromBytes(
          'avatar',
          avatarBytes,
          filename: avatarFilename ?? 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ));
      }

      final updatedRecord = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.usersCollection).update(
          currentUser.id,
          body: body,
          files: files,
        ),
      );

      final updatedUser = UserModel.fromRecord(updatedRecord);
      
      // If new avatar uploaded, cache bytes in ImageMemoryCache immediately
      if (avatarBytes != null && avatarBytes.isNotEmpty && updatedUser.avatarUrl.isNotEmpty) {
        ImageMemoryCache.instance.put(updatedUser.avatarUrl, Uint8List.fromList(avatarBytes));
      }

      state = state.copyWith(user: updatedUser, clearError: true);
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AuthNotifier] Failed to update profile: $e');
      }
      return false;
    }
  }

  Future<({bool success, String? errorMessage})> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final currentUser = state.user;
    if (currentUser == null) {
      return (success: false, errorMessage: 'User not authenticated');
    }

    try {
      final updatedRecord = await PocketBaseService.instance.executeWithAutoFailover(
        (pb) => pb.collection(AppConstants.usersCollection).update(
          currentUser.id,
          body: {
            'oldPassword': oldPassword,
            'password': newPassword,
            'passwordConfirm': confirmPassword,
          },
        ),
      );

      final identity = currentUser.email.isNotEmpty ? currentUser.email : currentUser.username;
      if (identity.isNotEmpty) {
        try {
          final authResponse = await PocketBaseService.instance.executeWithAutoFailover(
            (pb) => pb.collection(AppConstants.usersCollection).authWithPassword(
              identity,
              newPassword,
            ),
          );
          final freshUser = UserModel.fromRecord(authResponse.record);
          state = state.copyWith(
            status: AuthStatus.authenticated,
            user: freshUser,
            clearError: true,
          );
        } catch (authErr) {
          if (kDebugMode) {
            debugPrint('[AuthNotifier] Re-auth after password change error: $authErr');
          }
          final updatedUser = UserModel.fromRecord(updatedRecord);
          state = state.copyWith(user: updatedUser, clearError: true);
        }
      } else {
        final updatedUser = UserModel.fromRecord(updatedRecord);
        state = state.copyWith(user: updatedUser, clearError: true);
      }

      return (success: true, errorMessage: null);
    } on ClientException catch (e) {
      if (kDebugMode) {
        debugPrint('[AuthNotifier] changePassword ClientException:');
        debugPrint('  - Status Code: ${e.statusCode}');
        debugPrint('  - Response Data: ${e.response}');
      }
      final data = e.response['data'] as Map<String, dynamic>?;
      if (data != null && data.isNotEmpty) {
        for (final field in ['oldPassword', 'password', 'passwordConfirm']) {
          final val = data[field];
          if (val is Map && val['message'] != null) {
            return (success: false, errorMessage: val['message'].toString());
          } else if (val is String && val.isNotEmpty) {
            return (success: false, errorMessage: val);
          }
        }
      }
      final msg = e.response['message'] as String?;
      return (success: false, errorMessage: msg ?? 'Failed to update password');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AuthNotifier] Failed to change password: $e');
      }
      return (success: false, errorMessage: e.toString());
    }
  }

  Future<void> logout() async {
    _pb.authStore.clear();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final pb = ref.watch(pocketBaseClientProvider);
  return AuthNotifier(pb);
});
