import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/invoice_repository.dart';
import '../mock_engine/contracts/order_repository.dart';

class InvoiceSummaryStats {
  final double totalBilled;
  final double totalPaid;
  final double totalDue;
  final int totalCount;
  final int paidCount;
  final int issuedCount;
  final int voidedCount;

  const InvoiceSummaryStats({
    this.totalBilled = 0,
    this.totalPaid = 0,
    this.totalDue = 0,
    this.totalCount = 0,
    this.paidCount = 0,
    this.issuedCount = 0,
    this.voidedCount = 0,
  });
}

class InvoiceFetchPageResult {
  final List<CommercialInvoiceEntity> invoices;
  final bool hasMore;

  const InvoiceFetchPageResult({
    required this.invoices,
    required this.hasMore,
  });
}

/// Live Supabase repository for retailer Non-GST commercial invoices.
/// Enforces ownership via PostgreSQL RLS (`invoices_select_own_or_admin`,
/// `invoice_items_select_own_or_admin`) and private Storage `invoices` policies.
class SupabaseInvoiceRepository {
  SupabaseInvoiceRepository(this._client, {http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final SupabaseClient _client;
  final http.Client _httpClient;

  static const String _invoiceSelect = '''
    id, invoice_number, order_id, retailer_id, invoice_date,
    supplier_snapshot, retailer_snapshot,
    subtotal, delivery_fee, total_payable, amount_received, balance_due,
    status, is_gst_exempt, pdf_storage_path, version, created_at,
    orders (
      order_code, payment_method, payment_status, scheduled_slot,
      deliveries ( delivery_code )
    ),
    retailers (
      business_name, owner_name, area, phone
    ),
    invoice_items (
      product_id, product_name, pack_size, quantity, crate_count, unit_price, line_total
    )
  ''';

  Future<InvoiceFetchPageResult> getInvoicesPage({
    String searchQuery = '',
    String statusFilter = 'ALL', // ALL | PAID | ISSUED | VOIDED
    String dateFilter = 'ALL', // ALL | TODAY | THIS_MONTH | LAST_30_DAYS
    int page = 1,
    int pageSize = 20,
  }) async {
    dynamic query = _client.from('invoices').select(_invoiceSelect);

    if (statusFilter != 'ALL') {
      query = query.eq('status', statusFilter);
    }

    final cleanSearch = searchQuery.trim().replaceAll(RegExp(r'[%_,]'), '');
    if (cleanSearch.isNotEmpty) {
      query = query.ilike('invoice_number', '%$cleanSearch%');
    }

    final istNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final todayStr =
        '${istNow.year.toString().padLeft(4, '0')}-${istNow.month.toString().padLeft(2, '0')}-${istNow.day.toString().padLeft(2, '0')}';
    if (dateFilter == 'TODAY') {
      query = query.eq('invoice_date', todayStr);
    } else if (dateFilter == 'THIS_MONTH') {
      final monthStart =
          '${istNow.year.toString().padLeft(4, '0')}-${istNow.month.toString().padLeft(2, '0')}-01';
      query = query.gte('invoice_date', monthStart);
    } else if (dateFilter == 'LAST_30_DAYS') {
      final past = istNow.subtract(const Duration(days: 30));
      final pastStr =
          '${past.year.toString().padLeft(4, '0')}-${past.month.toString().padLeft(2, '0')}-${past.day.toString().padLeft(2, '0')}';
      query = query.gte('invoice_date', pastStr);
    }

    final from = (page - 1) * pageSize;
    final to = from + pageSize; // fetch 1 extra row to detect hasMore

    final rows = await query
        .order('invoice_date', ascending: false)
        .order('created_at', ascending: false)
        .range(from, to) as List<dynamic>;

    final hasMore = rows.length > pageSize;
    final sliced = hasMore ? rows.sublist(0, pageSize) : rows;

    return InvoiceFetchPageResult(
      invoices: sliced
          .map((r) => mapInvoiceRow(r as Map<String, dynamic>))
          .toList(),
      hasMore: hasMore,
    );
  }

  Future<InvoiceSummaryStats> getSummaryStats() async {
    final rows = await _client
        .from('invoices')
        .select('status, total_payable, amount_received, balance_due') as List<dynamic>;

    double totalBilled = 0;
    double totalPaid = 0;
    double totalDue = 0;
    int paidCount = 0;
    int issuedCount = 0;
    int voidedCount = 0;

    for (final raw in rows) {
      final r = raw as Map<String, dynamic>;
      final status = (r['status'] as String?) ?? 'ISSUED';
      if (status == 'PAID') paidCount++;
      if (status == 'ISSUED') issuedCount++;
      if (status == 'VOIDED') {
        voidedCount++;
        continue;
      }
      totalBilled += _toDouble(r['total_payable']);
      totalPaid += _toDouble(r['amount_received']);
      totalDue += _toDouble(r['balance_due']);
    }

    return InvoiceSummaryStats(
      totalBilled: totalBilled,
      totalPaid: totalPaid,
      totalDue: totalDue,
      totalCount: rows.length,
      paidCount: paidCount,
      issuedCount: issuedCount,
      voidedCount: voidedCount,
    );
  }

  Future<CommercialInvoiceEntity?> getInvoiceByIdOrRef(String ref) async {
    final cleanRef = ref.trim();
    if (cleanRef.isEmpty) return null;

    final isUuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(cleanRef);

    if (isUuid) {
      final row = await _client
          .from('invoices')
          .select(_invoiceSelect)
          .eq('id', cleanRef)
          .maybeSingle();
      if (row != null) return mapInvoiceRow(row);
    }

    if (cleanRef.toUpperCase().startsWith('INV-')) {
      final row = await _client
          .from('invoices')
          .select(_invoiceSelect)
          .eq('invoice_number', cleanRef)
          .maybeSingle();
      if (row != null) return mapInvoiceRow(row);
    }

    // Fallback: match by originating order_code (RLS still scopes to own retailer)
    final orderRow = await _client
        .from('orders')
        .select('id')
        .eq('order_code', cleanRef)
        .maybeSingle();

    if (orderRow != null) {
      final orderId = orderRow['id'] as String;
      final row = await _client
          .from('invoices')
          .select(_invoiceSelect)
          .eq('order_id', orderId)
          .maybeSingle();
      if (row != null) return mapInvoiceRow(row);
    }

    return null;
  }

  /// Generates a short-lived (300s) signed URL after re-verifying ownership
  /// via RLS on `public.invoices`. Never persists or logs the signed URL.
  Future<String> createAuthorizedSignedPdfUrl(String invoiceId) async {
    final row = await _client
        .from('invoices')
        .select('id, pdf_storage_path')
        .eq('id', invoiceId)
        .maybeSingle();

    if (row == null) {
      throw StateError('Invoice not found or access denied.');
    }

    final path = (row['pdf_storage_path'] as String?)?.trim() ?? '';
    if (path.isEmpty) {
      throw StateError('PDF has not been archived for this invoice yet.');
    }

    return _client.storage.from('invoices').createSignedUrl(path, 300);
  }

  /// Downloads raw PDF bytes using a fresh short-lived signed URL.
  Future<Uint8List> downloadArchivedPdfBytes(String invoiceId) async {
    final signedUrl = await createAuthorizedSignedPdfUrl(invoiceId);
    final response = await _httpClient.get(Uri.parse(signedUrl));
    if (response.statusCode != 200) {
      throw Exception(
        'Failed to retrieve invoice PDF (HTTP ${response.statusCode}).',
      );
    }
    return response.bodyBytes;
  }

  RealtimeChannel subscribeToInvoiceUpdates(void Function() onChanged) {
    return _client
        .channel('retailer-invoices-orders-sync')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'orders',
          callback: (_) => onChanged(),
        )
        .subscribe();
  }

  static CommercialInvoiceEntity mapInvoiceRow(Map<String, dynamic> row) {
    final order = _firstMap(row['orders']);
    final retailer = _firstMap(row['retailers']);
    final delivery = _firstMap(order?['deliveries']);
    final sup = _asMap(row['supplier_snapshot']);
    final retSnap = _asMap(row['retailer_snapshot']);
    final rawItems = (row['invoice_items'] as List<dynamic>?) ?? const [];

    final items = rawItems.map((raw) {
      final it = raw as Map<String, dynamic>;
      return InvoiceLineItemEntity(
        productId: (it['product_id'] as String?) ?? '',
        productName: (it['product_name'] as String?) ?? 'Dairy Product',
        packSize: (it['pack_size'] as String?) ?? '',
        quantity: (it['quantity'] as num?)?.toInt() ?? 0,
        crateCount: (it['crate_count'] as num?)?.toInt() ?? 1,
        unitPrice: _toDouble(it['unit_price']),
        lineTotal: _toDouble(it['line_total']),
      );
    }).toList();

    final invoiceStatus = (row['status'] as String?) ?? 'ISSUED';
    final orderPaymentStatus = (order?['payment_status'] as String?) ?? 'PENDING';
    final mappedPaymentStatus = invoiceStatus == 'PAID' || orderPaymentStatus == 'PAID'
        ? PaymentLifecycleStatus.paid
        : PaymentLifecycleStatus.pending;

    final parsedDate =
        DateTime.tryParse((row['invoice_date'] as String?) ?? '') ??
            DateTime.tryParse((row['created_at'] as String?) ?? '') ??
            DateTime.now();

    final supplierName = _cleanStr(sup?['legal_entity_name']).isNotEmpty
        ? _cleanStr(sup?['legal_entity_name'])
        : (_cleanStr(sup?['firm_name']).isNotEmpty
            ? _cleanStr(sup?['firm_name'])
            : 'YOG MILK');

    return CommercialInvoiceEntity(
      id: (row['id'] as String?) ?? '',
      invoiceNumber: (row['invoice_number'] as String?) ?? '',
      orderId: (row['order_id'] as String?) ?? '',
      orderCode: (order?['order_code'] as String?) ?? '—',
      deliveryReference: (delivery?['delivery_code'] as String?) ?? '—',
      invoiceDate: parsedDate,
      supplierBusinessName: supplierName,
      supplierTagline: 'FROM NATURE TO NOURISH YOU',
      supplierAddress: _cleanStr(sup?['address']),
      supplierFssaiNumber: _cleanStr(sup?['fssai']),
      supplierEmail: _cleanStr(sup?['email']),
      supplierPhone: _cleanStr(sup?['phone']),
      retailerBusinessName: _cleanStr(retSnap?['business_name']).isNotEmpty
          ? _cleanStr(retSnap?['business_name'])
          : ((retailer?['business_name'] as String?) ?? 'Retailer'),
      retailerOwnerName: _cleanStr(retSnap?['owner_name']).isNotEmpty
          ? _cleanStr(retSnap?['owner_name'])
          : ((retailer?['owner_name'] as String?) ?? ''),
      retailerAddress: _cleanStr(retSnap?['address']).isNotEmpty
          ? _cleanStr(retSnap?['address'])
          : _cleanStr(retSnap?['full_address']),
      retailerPhone: _cleanStr(retSnap?['phone']).isNotEmpty
          ? _cleanStr(retSnap?['phone'])
          : ((retailer?['phone'] as String?) ?? ''),
      items: items,
      subtotal: _toDouble(row['subtotal']),
      deliveryFee: _toDouble(row['delivery_fee']),
      discountAmount: 0.0,
      totalAmount: _toDouble(row['total_payable']),
      paymentMethod: (order?['payment_method'] as String?) ?? 'COD',
      paymentStatus: mappedPaymentStatus,
      invoiceStatus: invoiceStatus,
      amountReceived: _toDouble(row['amount_received']),
      backendBalanceDue: _toDouble(row['balance_due']),
      pdfStoragePath: row['pdf_storage_path'] as String?,
      isGstExempt: (row['is_gst_exempt'] as bool?) ?? true,
    );
  }

  static String _cleanStr(dynamic val) {
    if (val is! String) return '';
    final s = val.trim();
    if (s.isEmpty || s.toUpperCase() == 'PENDING_CONFIGURATION') return '';
    return s;
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return (val * 100).roundToDouble() / 100;
    final parsed = double.tryParse(val.toString()) ?? 0.0;
    return (parsed * 100).roundToDouble() / 100;
  }

  static Map<String, dynamic>? _firstMap(dynamic val) {
    if (val is Map<String, dynamic>) return val;
    if (val is List && val.isNotEmpty && val.first is Map<String, dynamic>) {
      return val.first as Map<String, dynamic>;
    }
    return null;
  }

  static Map<String, dynamic>? _asMap(dynamic val) {
    return val is Map<String, dynamic> ? val : null;
  }
}
