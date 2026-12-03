library;

import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../invoices/invoice_pdf_builder.dart';
import '../invoices/supabase_invoice_repository.dart';
import '../supabase/supabase_config.dart';
import 'contracts/invoice_repository.dart';
import 'contracts/order_repository.dart';
import 'seed/mock_invoices.dart';

class InvoicesMetaState {
  final bool isLiveBacked;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final bool isAuthError;
  final String searchQuery;
  final String statusFilter; // ALL | PAID | ISSUED | VOIDED
  final String dateFilter; // ALL | TODAY | THIS_MONTH | LAST_30_DAYS
  final int currentPage;
  final InvoiceSummaryStats stats;

  const InvoicesMetaState({
    required this.isLiveBacked,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
    this.isAuthError = false,
    this.searchQuery = '',
    this.statusFilter = 'ALL',
    this.dateFilter = 'ALL',
    this.currentPage = 1,
    this.stats = const InvoiceSummaryStats(),
  });

  InvoicesMetaState copyWith({
    bool? isLiveBacked,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
    bool? isAuthError,
    String? searchQuery,
    String? statusFilter,
    String? dateFilter,
    int? currentPage,
    InvoiceSummaryStats? stats,
  }) {
    return InvoicesMetaState(
      isLiveBacked: isLiveBacked ?? this.isLiveBacked,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isAuthError: clearError ? false : (isAuthError ?? this.isAuthError),
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
      dateFilter: dateFilter ?? this.dateFilter,
      currentPage: currentPage ?? this.currentPage,
      stats: stats ?? this.stats,
    );
  }
}

class InvoicesMetaNotifier extends StateNotifier<InvoicesMetaState> {
  InvoicesMetaNotifier()
      : super(InvoicesMetaState(isLiveBacked: SupabaseBootstrap.isInitialized));

  void update(InvoicesMetaState Function(InvoicesMetaState current) fn) {
    state = fn(state);
  }
}

final invoiceMetaProvider =
    StateNotifierProvider<InvoicesMetaNotifier, InvoicesMetaState>((ref) {
  return InvoicesMetaNotifier();
});

final invoiceRepositoryProvider = Provider<SupabaseInvoiceRepository?>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  if (client == null) return null;
  return SupabaseInvoiceRepository(client);
});

/// StateNotifier for Non-GST Commercial Invoices (live Supabase when
/// initialized; deterministic mock seed ONLY for uninitialized unit/widget tests).
class InvoiceNotifier extends StateNotifier<List<CommercialInvoiceEntity>> {
  InvoiceNotifier(this._repo, this._metaNotifier)
      : super(
          _repo == null
              ? List<CommercialInvoiceEntity>.from(mockInitialInvoicesList)
              : const [],
        ) {
    if (_repo != null) {
      _subscribeRealtime();
      loadInvoices();
    }
  }

  final SupabaseInvoiceRepository? _repo;
  final InvoicesMetaNotifier _metaNotifier;
  RealtimeChannel? _channel;
  static const int _pageSize = 20;

  void _subscribeRealtime() {
    final repo = _repo;
    if (repo == null) return;
    _channel = repo.subscribeToInvoiceUpdates(() {
      refresh();
    });
  }

  @override
  void dispose() {
    final channel = _channel;
    final client = SupabaseBootstrap.clientOrNull;
    if (channel != null && client != null) {
      client.removeChannel(channel);
    }
    super.dispose();
  }

  Future<void> loadInvoices({
    String? searchQuery,
    String? statusFilter,
    String? dateFilter,
    bool reset = true,
  }) async {
    final repo = _repo;
    if (repo == null) return;

    final nextSearch = searchQuery ?? _metaNotifier.state.searchQuery;
    final nextStatus = statusFilter ?? _metaNotifier.state.statusFilter;
    final nextDate = dateFilter ?? _metaNotifier.state.dateFilter;
    final nextPage = reset ? 1 : _metaNotifier.state.currentPage + 1;

    _metaNotifier.update(
      (s) => s.copyWith(
        isLoading: reset,
        isLoadingMore: !reset,
        clearError: true,
        searchQuery: nextSearch,
        statusFilter: nextStatus,
        dateFilter: nextDate,
        currentPage: nextPage,
      ),
    );

    try {
      final pageFuture = repo.getInvoicesPage(
        searchQuery: nextSearch,
        statusFilter: nextStatus,
        dateFilter: nextDate,
        page: nextPage,
        pageSize: _pageSize,
      );
      final statsFuture = reset ? repo.getSummaryStats() : null;

      final pageRes = await pageFuture;
      final statsRes = statsFuture != null ? await statsFuture : null;

      if (!mounted) return;
      state = reset ? pageRes.invoices : [...state, ...pageRes.invoices];

      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          hasMore: pageRes.hasMore,
          stats: statsRes ?? s.stats,
        ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          isAuthError: true,
          errorMessage: e.message,
        ),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final isAuth = e.code == '42501' || e.code == 'PGRST301';
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          isAuthError: isAuth,
          errorMessage: e.message,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _metaNotifier.update(
        (s) => s.copyWith(
          isLoading: false,
          isLoadingMore: false,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> refresh() => loadInvoices(reset: true);

  Future<void> loadMore() {
    if (_metaNotifier.state.isLoadingMore || !_metaNotifier.state.hasMore) {
      return Future.value();
    }
    return loadInvoices(reset: false);
  }

  Future<CommercialInvoiceEntity?> fetchInvoiceDetail(String idOrRef) async {
    final repo = _repo;
    if (repo == null) {
      return state.cast<CommercialInvoiceEntity?>().firstWhere(
            (inv) =>
                inv?.invoiceNumber == idOrRef ||
                inv?.id == idOrRef ||
                inv?.orderCode == idOrRef,
            orElse: () => null,
          );
    }
    return repo.getInvoiceByIdOrRef(idOrRef);
  }

  /// Fetches real archived PDF bytes via a fresh short-lived signed URL when
  /// [invoice.hasArchivedPdf] is true; otherwise builds an on-demand Non-GST
  /// client PDF from historical [invoice] snapshots.
  Future<Uint8List> loadPdfBytes(CommercialInvoiceEntity invoice) async {
    final repo = _repo;
    if (repo != null && invoice.hasArchivedPdf) {
      return repo.downloadArchivedPdfBytes(invoice.id);
    }
    return InvoicePdfBuilder.buildPdfBytes(invoice);
  }

  /// Legacy mock helper preserved for offline/unit-test compatibility only.
  CommercialInvoiceEntity createInvoiceFromOrder({
    required OrderEntity order,
    required String retailerBusinessName,
    required String retailerOwnerName,
    required String retailerPhone,
  }) {
    final existing = state.cast<CommercialInvoiceEntity?>().firstWhere(
          (inv) => inv?.orderCode == order.orderCode,
          orElse: () => null,
        );
    if (existing != null) return existing;

    final invoiceNum =
        order.invoiceNumber ?? 'INV-2026-${1050 + state.length + 1}';
    final lineItems = order.items
        .map(
          (item) => InvoiceLineItemEntity(
            productId: item.productId,
            productName: item.productName,
            packSize: item.packSize,
            quantity: item.quantity,
            crateCount: item.crateCount,
            unitPrice: item.unitPrice,
            lineTotal: item.lineTotal,
          ),
        )
        .toList();

    final isPaid = order.paymentStatus == PaymentLifecycleStatus.paid;

    final invoice = CommercialInvoiceEntity(
      id: 'inv-${100 + state.length + 1}',
      invoiceNumber: invoiceNum,
      orderCode: order.orderCode,
      deliveryReference: order.deliveryReference,
      invoiceDate: order.orderDate,
      retailerBusinessName: retailerBusinessName,
      retailerOwnerName: retailerOwnerName,
      retailerAddress: order.deliveryAddress,
      retailerPhone: retailerPhone,
      items: lineItems,
      subtotal: order.subtotal,
      deliveryFee: order.deliveryCharge,
      totalAmount: order.totalPayable,
      paymentMethod: order.paymentMethod,
      paymentStatus: order.paymentStatus,
      paymentReference: isPaid
          ? 'RZP_PAY_${order.orderCode.replaceAll(RegExp(r'[^0-9]'), '')}'
          : null,
      amountReceived: isPaid ? order.totalPayable : 0.00,
    );

    state = [invoice, ...state];
    return invoice;
  }

  /// Updates payment status on invoice (mock/offline compatibility).
  void updateInvoicePaymentStatus(
    String invoiceNumber,
    PaymentLifecycleStatus status, {
    String? reference,
  }) {
    final index = state.indexWhere(
      (inv) =>
          inv.invoiceNumber == invoiceNumber ||
          inv.id == invoiceNumber ||
          inv.orderCode == invoiceNumber,
    );
    if (index < 0) return;

    final target = state[index];
    final isPaid = status == PaymentLifecycleStatus.paid;
    final updated = target.copyWith(
      paymentStatus: status,
      paymentReference: reference ?? target.paymentReference,
      amountReceived: isPaid ? target.totalAmount : 0.00,
    );

    final next = List<CommercialInvoiceEntity>.from(state);
    next[index] = updated;
    state = next;
  }

  double get totalBilledAmount {
    if (_repo != null) return _metaNotifier.state.stats.totalBilled;
    return state.fold(0.0, (sum, inv) => sum + inv.totalAmount);
  }

  int get paidCount {
    if (_repo != null) return _metaNotifier.state.stats.paidCount;
    return state
        .where((inv) => inv.paymentStatus == PaymentLifecycleStatus.paid)
        .length;
  }

  int get pendingCount {
    if (_repo != null) return _metaNotifier.state.stats.issuedCount;
    return state
        .where((inv) => inv.paymentStatus == PaymentLifecycleStatus.pending)
        .length;
  }
}

final invoicesProvider =
    StateNotifierProvider<InvoiceNotifier, List<CommercialInvoiceEntity>>((ref) {
  final repo = ref.watch(invoiceRepositoryProvider);
  final meta = ref.read(invoiceMetaProvider.notifier);
  return InvoiceNotifier(repo, meta);
});
