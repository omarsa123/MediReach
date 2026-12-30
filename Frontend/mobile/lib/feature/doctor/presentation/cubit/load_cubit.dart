import 'package:flutter_bloc/flutter_bloc.dart';

import 'load_state.dart';

/// Cubit عام لتحميل داتا من الـ API: بتدّيله الدالة اللي بتجيب الداتا.
/// مثال: LoadCubit<List<PatientSummary>>(repository.getPatients)..load()
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._loader) : super(const LoadState());

  final Future<T> Function() _loader;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, message: null));
    try {
      final data = await _loader();
      if (isClosed) return;
      emit(LoadState<T>(status: LoadStatus.success, data: data));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(status: LoadStatus.failure, message: error.toString()));
    }
  }

  /// تعديل الداتا محلياً (مثلاً علامة "مقروء" على إشعار) من غير طلب جديد
  void update(T data) =>
      emit(LoadState<T>(status: LoadStatus.success, data: data));
}