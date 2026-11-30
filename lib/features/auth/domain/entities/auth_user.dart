/// Authentication user exposed to the application domain.
///
/// Keeping Firebase's SDK model in the data layer lets the domain and
/// presentation layers remain independent from the authentication provider.
class AuthUser {
  const AuthUser({
    required this.id,
    this.email,
    this.displayName,
    this.photoUrl,
  });

  final String id;
  final String? email;
  final String? displayName;
  final String? photoUrl;
}
