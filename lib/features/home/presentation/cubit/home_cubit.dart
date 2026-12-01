import 'package:flutter_bloc/flutter_bloc.dart';

enum HomeTab { home, detection, history, profile }

class HomeCubit extends Cubit<HomeTab> {
  HomeCubit() : super(HomeTab.home);

  void selectTab(HomeTab tab) {
    if (tab != state) emit(tab);
  }
}
