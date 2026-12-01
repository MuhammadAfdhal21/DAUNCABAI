import 'package:flutter_bloc/flutter_bloc.dart';

enum AuthGateScreen { welcome, login }

/// Mengelola pilihan tampilan pengenalan atau login untuk pengguna tamu.
class AuthGateCubit extends Cubit<AuthGateScreen> {
  AuthGateCubit() : super(AuthGateScreen.welcome);

  void showLogin() => emit(AuthGateScreen.login);

  void showWelcome() => emit(AuthGateScreen.welcome);
}
