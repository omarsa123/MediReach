import 'package:equatable/equatable.dart';

enum LoadStatus { initial, loading, success, failure }

/// حالة تحميل عامة لأي داتا (قايمة مرضى، إشعارات، مدفوعات...)
class LoadState<T> extends Equatable {
  const LoadState({this.status = LoadStatus.initial, this.data, this.message});

  final LoadStatus status;
  final T? data;
  final String? message;

  bool get isLoading => status == LoadStatus.loading;
  bool get hasData => data != null;

  LoadState<T> copyWith({LoadStatus? status, T? data, String? message}) =>
      LoadState<T>(
        status: status ?? this.status,
        data: data ?? this.data,
        message: message,
      );

  @override
  List<Object?> get props => [status, data, message];
}