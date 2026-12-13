library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../payments/supabase_payment_repository.dart';
import '../supabase/supabase_config.dart';
import 'auth_controller.dart';
import 'contracts/order_repository.dart';
import 'contracts/payment_repository.dart';
import 'invoice_controller.dart';
import 'order_controller.dart';
import 'seed/mock_payments.dart';

/// StateNotifier for financial payments and transaction ledger.
class PaymentNotifier extends StateNotifier<List<PaymentTransactionEntity>> {
  final Ref ref;
  final SupabasePaymentRepository? _liveRepo;

  PaymentNotifier(this.ref, this._liveRepo)
      : super(
          _liveRepo != null
              ? const []
              : List<PaymentTransactionEntity>.from(mockInitialPaymentsList),
        ) {
    if (_liveRepo != null) {
      Future.microtask(refresh);
    }
  }

  bool get isLiveMode => _liveRepo != null;

  Future<void> refresh() async {
    final repo = _liveRepo;
    if (repo == null) return;
    try {
      final rows = await repo.getPayments();
      state = rows;
    } catch (_) {
      // Preserve last fetched list on transient error
    }
  }

  /// Records a new payment transaction.
  PaymentTransactionEntity recordTransaction({
    required String orderId,
    required String orderCode,
    required String invoiceNumber,
    required double amount,
    required PaymentMethodType methodType,
    required PaymentLifecycleStatus status,
    required String referenceNumber,
    String? failureReason,
    String? collectorStaffName,
    String? settlementNote,
  }) {
    final now = DateTime.now();
    final newId = 'pay-${100 + state.length + 1}';
    final amountReceived = (status == PaymentLifecycleStatus.paid) ? amount : 0.00;

    final entry = PaymentTransactionEntity(
      id: newId,
      orderId: orderId,
      orderCode: orderCode,
      invoiceNumber: invoiceNumber,
      amount: amount,
      amountReceived: amountReceived,
      methodType: methodType,
      status: status,
      referenceNumber: referenceNumber,
      timestamp: now,
      failureReason: failureReason,
      collectorStaffName: collectorStaffName,
      settlementNote: settlementNote,
    );

    state = [entry, ...state];
    return entry;
  }

  /// Simulates admin manual cash recording for an active COD bill,
  /// immediately marking the invoice paid and unblocking new orders.
  void settleCodPayment(String paymentId, {String? receiptVoucher}) {
    final index = state.indexWhere((p) => p.id == paymentId || p.orderCode == paymentId);
    if (index < 0) return;

    final target = state[index];
    final refCode = receiptVoucher ?? 'COD-SETTLED-${DateTime.now().millisecondsSinceEpoch % 10000}';
    final updated = target.copyWith(
      status: PaymentLifecycleStatus.paid,
      amountReceived: target.amount,
      referenceNumber: refCode,
      settlementNote: 'Cash collection marked paid by admin · New orders unlocked.',
    );

    final updatedList = List<PaymentTransactionEntity>.from(state);
    updatedList[index] = updated;
    state = updatedList;

    // Cross-sync with order controller, invoice controller, and pending block flag
    ref.read(ordersProvider.notifier).updatePaymentStatus(target.orderId, PaymentLifecycleStatus.paid);
    ref.read(invoicesProvider.notifier).updateInvoicePaymentStatus(
          target.invoiceNumber,
          PaymentLifecycleStatus.paid,
          reference: refCode,
        );
    final stillHasPending = state.any((p) => p.status == PaymentLifecycleStatus.pending);
    ref.read(authControllerProvider.notifier).setPendingPaymentBlock(stillHasPending);
  }

  /// Voids pending payment records when their linked order is cancelled.
  void markCancelledForOrder(String orderId) {
    bool changed = false;
    final updatedList = [
      for (final p in state)
        if (p.orderId == orderId && p.status == PaymentLifecycleStatus.pending)
          (() {
            changed = true;
            return p.copyWith(
              status: PaymentLifecycleStatus.failed,
              settlementNote: 'Order cancelled — pending payment cleared.',
            );
          })()
        else
          p,
    ];
    if (changed) {
      state = updatedList;
    }
  }

  /// Calculates total volume of settled payments.
  double get totalSettledAmount {
    return state
        .where((p) => p.status == PaymentLifecycleStatus.paid)
        .fold<double>(0.0, (sum, p) => sum + p.amountReceived);
  }

  /// Calculates total pending COD debt balance.
  double get totalPendingAmount {
    return state
        .where((p) => p.status == PaymentLifecycleStatus.pending)
        .fold<double>(0.0, (sum, p) => sum + p.amountDue);
  }

  /// Finds any active blocking debt under Rule 4.4.
  PaymentTransactionEntity? get activeBlockingPayment {
    try {
      return state.firstWhere((p) => p.status == PaymentLifecycleStatus.pending);
    } catch (_) {
      return null;
    }
  }

  /// Retrieves payment transaction by ID or Order code.
  PaymentTransactionEntity? getPaymentById(String paymentId) {
    try {
      return state.firstWhere((p) => p.id == paymentId || p.orderCode == paymentId);
    } catch (_) {
      return null;
    }
  }
}

/// Global provider for payment ledger.
final paymentsProvider = StateNotifierProvider<PaymentNotifier, List<PaymentTransactionEntity>>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  final authState = ref.watch(authControllerProvider);
  final repo = (client != null && authState.isAuthenticated)
      ? SupabasePaymentRepository(client)
      : null;
  return PaymentNotifier(ref, repo);
});

