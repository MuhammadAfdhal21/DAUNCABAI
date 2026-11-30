import 'package:equatable/equatable.dart';
import '../../domain/entities/auth_user.dart';

class AuthState extends Equatable {
  const AuthState({
    this.user,
    this.profile,
    this.loading = false,
    this.error,
    this.initialized = false,
  });
  final AuthUser? user;
  final Map<String, dynamic>? profile;
  final bool loading;
  final String? error;
  final bool initialized;
  AuthState copyWith({
    AuthUser? user,
    Map<String, dynamic>? profile,
    bool? loading,
    String? error,
    bool? initialized,
    bool clearError = false,
    bool clearUser = false,
    bool clearProfile = false,
  }) => AuthState(
    user: clearUser ? null : user ?? this.user,
    profile: clearProfile ? null : profile ?? this.profile,
    loading: loading ?? this.loading,
    error: clearError ? null : error ?? this.error,
    initialized: initialized ?? this.initialized,
  );
  @override
  List<Object?> get props => [user?.id, profile, loading, error, initialized];
}
