import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/forwarding_request/forwarding_request_api.dart';
import 'package:maleva/core/forwarding_request/forwarding_request_models.dart';

class RequestForwardingState {
  const RequestForwardingState({this.existing = const [], this.loading = true, this.saving = false, this.error});

  final List<ForwardingRequest> existing;
  final bool loading;
  final bool saving;
  final String? error;

  /// Form types already requested and still open on this job, so a repeat is deliberate.
  Set<String> get openTypes => {for (final r in existing) if (!r.cancelled) r.formType};

  RequestForwardingState copyWith({List<ForwardingRequest>? existing, bool? loading, bool? saving, String? error, bool clearError = false}) =>
      RequestForwardingState(
        existing: existing ?? this.existing,
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        error: clearError ? null : (error ?? this.error),
      );
}

/// The forwarding desk's roles: Super Admin, forwarding agent, forwarding, forwarding leader (the server's list).
const forwardingDeskRoleIds = {100, 1400, 1500, 1700};

/// Whether to show Cancel on the request in the sale order's Request FW sheet (owner 2026-12-03/04, the same rule as
/// the web): the employee who asked, or the forwarding desk; never once it is released or cancelled. The server
/// decides in the end and its message is shown if it refuses.
bool canCancelOwnRequest(ForwardingRequest r, int employeeId, {int roleId = 0}) {
  if (r.cancelled || r.released || r.status == 'RELEASED') return false;
  return (employeeId > 0 && r.requestedById == employeeId) || forwardingDeskRoleIds.contains(roleId);
}

/// Customer Service's "Request FW" on a sale order: shows what is already asked, creates one request
/// per chosen form type, each with its own estimate.
class RequestForwardingCubit extends Cubit<RequestForwardingState> {
  RequestForwardingCubit(this._api, {required this.saleOrderId}) : super(const RequestForwardingState());

  final ForwardingRequestApi _api;
  final int saleOrderId;

  Future<void> load() async {
    try {
      final rows = await _api.forSaleOrder(saleOrderId);
      if (!isClosed) emit(state.copyWith(existing: rows, loading: false, clearError: true));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: '$e'));
    }
  }

  /// Throws the server's message when refused (unknown job, bad form type).
  Future<List<ForwardingRequest>> create({required List<ForwardingRequestItem> items, String remarks = ''}) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final created = await _api.create(saleOrderId: saleOrderId, items: items, remarks: remarks);
      if (!isClosed) emit(state.copyWith(existing: [...created, ...state.existing], saving: false));
      return created;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(saving: false));
      rethrow;
    }
  }

  /// Cancels one of the job's requests; the row stays in the list as cancelled. Throws the server's message.
  Future<ForwardingRequest> cancel(int id) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final cancelled = await _api.cancel(id);
      if (!isClosed) {
        emit(state.copyWith(existing: [for (final r in state.existing) r.id == id ? cancelled : r], saving: false));
      }
      return cancelled;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(saving: false));
      rethrow;
    }
  }
}
