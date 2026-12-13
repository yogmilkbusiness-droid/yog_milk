import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/order_repository.dart';
import '../mock_engine/contracts/payment_repository.dart';

/// Live Supabase repository for retailer payment records & immutable ledger.
/// Read-only for retailers (`payments_select_own_or_admin`,
/// `payment_transactions_select_own_or_admin`).
class SupabasePaymentRepository {
  SupabasePaymentRepository(this._client);

  final SupabaseClient _client;

  Future<List<PaymentTransactionEntity>> getPayments() async {
    final rows = await _client
        .from('payments')
        .select(
          'id, payment_code, order_id, payment_method, payment_status, amount, '
          'amount_received, provider_order_id, provider_payment_id, receipt_number, '
          'recorded_by_admin_name, failure_reason, notes, verified_at, created_at, '
          'orders(order_code, placed_at, invoices(invoice_number)), '
          'payment_transactions(id, tx_type, payment_method, tx_status, amount, '
          'receipt_number, provider_payment_id, recorded_by_admin_name, notes, created_at)',
        )
        .order('created_at', ascending: false)
        .limit(100) as List<dynamic>;

    return rows
        .map((r) => _mapPaymentRow(r as Map<String, dynamic>))
        .toList();
  }

  static PaymentTransactionEntity _mapPaymentRow(Map<String, dynamic> row) {
    final orderRaw = row['orders'];
    final orderMap = orderRaw is List
        ? (orderRaw.isNotEmpty ? orderRaw.first as Map<String, dynamic> : null)
        : orderRaw as Map<String, dynamic>?;

    final invRaw = orderMap?['invoices'];
    final invMap = invRaw is List
        ? (invRaw.isNotEmpty ? invRaw.first as Map<String, dynamic> : null)
        : invRaw as Map<String, dynamic>?;

    final txList = (row['payment_transactions'] as List<dynamic>?) ?? const [];
    Map<String, dynamic>? latestTx;
    if (txList.isNotEmpty) {
      latestTx = txList.last as Map<String, dynamic>;
    }

    final rawMethod = (latestTx?['payment_method'] as String?) ??
        (row['payment_method'] as String?) ??
        'COD';
    final methodType = switch (rawMethod.toUpperCase()) {
      'RAZORPAY' || 'MANUAL_UPI' || 'MANUAL_BANK_TRANSFER' =>
        PaymentMethodType.razorpayUpi,
      _ => PaymentMethodType.cod,
    };

    final txType = (latestTx?['tx_type'] as String?)?.toUpperCase() ?? '';
    final rawStatus = (row['payment_status'] as String?) ?? 'PENDING';
    final status = (txType == 'REFUND' || rawStatus.toUpperCase() == 'REFUNDED')
        ? PaymentLifecycleStatus.refunded
        : switch (rawStatus.toUpperCase()) {
            'PAID' => PaymentLifecycleStatus.paid,
            'PROCESSING' => PaymentLifecycleStatus.processing,
            'FAILED' || 'VOIDED' => PaymentLifecycleStatus.failed,
            'REFUNDED' => PaymentLifecycleStatus.refunded,
            _ => PaymentLifecycleStatus.pending,
          };

    final defaultNote = rawMethod.toUpperCase().startsWith('MANUAL_')
        ? 'Admin Recorded (${rawMethod.toUpperCase().replaceAll('_', ' ')})'
        : null;

    final ref = (row['receipt_number'] as String?) ??
        (latestTx?['receipt_number'] as String?) ??
        (row['provider_payment_id'] as String?) ??
        (latestTx?['provider_payment_id'] as String?) ??
        (row['provider_order_id'] as String?) ??
        (row['payment_code'] as String?) ??
        'PENDING-REF';

    final tsRaw = (row['verified_at'] as String?) ??
        (latestTx?['created_at'] as String?) ??
        (row['created_at'] as String?);
    final timestamp =
        tsRaw != null ? (DateTime.tryParse(tsRaw) ?? DateTime.now()) : DateTime.now();

    return PaymentTransactionEntity(
      id: row['id'] as String,
      orderId: row['order_id'] as String,
      orderCode: (orderMap?['order_code'] as String?) ?? 'ORDER',
      invoiceNumber: (invMap?['invoice_number'] as String?) ?? 'Pending Invoice',
      amount: ((row['amount'] as num?) ?? 0).toDouble(),
      amountReceived: ((row['amount_received'] as num?) ?? 0).toDouble(),
      methodType: methodType,
      status: status,
      referenceNumber: ref,
      timestamp: timestamp,
      failureReason: row['failure_reason'] as String?,
      collectorStaffName: (latestTx?['recorded_by_admin_name'] as String?) ??
          (row['recorded_by_admin_name'] as String?),
      settlementNote: (row['notes'] as String?) ??
          (latestTx?['notes'] as String?) ??
          defaultNote,
    );
  }
}
