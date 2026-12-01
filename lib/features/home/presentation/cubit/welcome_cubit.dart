import 'package:flutter_bloc/flutter_bloc.dart';

enum WelcomeSlide { brand, features }

class WelcomeCubit extends Cubit<WelcomeSlide> {
  WelcomeCubit() : super(WelcomeSlide.brand);

  void setPage(int pageIndex) {
    if (pageIndex < 0 || pageIndex >= WelcomeSlide.values.length) return;
    final slide = WelcomeSlide.values[pageIndex];
    if (slide != state) emit(slide);
  }

  void nextPage() {
    if (state == WelcomeSlide.brand) emit(WelcomeSlide.features);
  }
}
