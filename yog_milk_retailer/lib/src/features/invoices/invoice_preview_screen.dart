library;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_spacing.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/design_system/widgets/yog_button.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/mock_engine/contracts/invoice_repository.dart';
import '../../core/mock_engine/invoice_controller.dart';

/// Native Non-GST Commercial Invoice PDF Preview, Download, Print & Share Screen.
/// Fetches real archived PDF bytes via fresh short-lived signed URLs when
/// available, or builds an on-demand Non-GST PDF from historical snapshots.
class InvoicePreviewScreen extends ConsumerStatefulWidget {
  final String invoiceId;

  const InvoicePreviewScreen({
    super.key,
    required this.invoiceId,
  });

  @override
  ConsumerState<InvoicePreviewScreen> createState() =>
      _InvoicePreviewScreenState();
}

class _InvoicePreviewScreenState extends ConsumerState<InvoicePreviewScreen> {
  CommercialInvoiceEntity? _invoice;
  Uint8List? _pdfBytes;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInvoiceAndPdf();
  }

  Future<void> _loadInvoiceAndPdf() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final notifier = ref.read(invoicesProvider.notifier);
      final inv = await notifier.fetchInvoiceDetail(widget.invoiceId);
      if (inv == null) {
        if (!mounted) return;
        setState(() {
          _invoice = null;
          _pdfBytes = null;
          _isLoading = false;
        });
        return;
      }
      final bytes = await notifier.loadPdfBytes(inv);
      if (!mounted) return;
      setState(() {
        _invoice = inv;
        _pdfBytes = bytes;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadToDevice() async {
    final inv = _invoice;
    final bytes = _pdfBytes;
    if (inv == null || bytes == null || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/${inv.invoiceNumber}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).trParams('Saved {file}', {
              'file': '${inv.invoiceNumber}.pdf',
            }),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).trParams('Save failed: {error}', {
              'error': '$e',
            }),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _sharePdf() async {
    final inv = _invoice;
    final bytes = _pdfBytes;
    if (inv == null || bytes == null) return;
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${inv.invoiceNumber}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inv = _invoice;
    final bytes = _pdfBytes;

    return Scaffold(
      backgroundColor: AppColors.statusNeutralContainer,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.previewInvoiceLabel,
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            if (inv != null)
              Text(
                '${inv.invoiceNumber}.pdf · ${inv.hasArchivedPdf ? l10n.pdfAvailableLabel : l10n.pdfOnDemandLabel}',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.primaryContainer,
                  fontSize: 10,
                ),
              ),
          ],
        ),
        actions: [
          if (bytes != null) ...[
            IconButton(
              icon: const Icon(Icons.download_rounded, color: Colors.white),
              tooltip: l10n.downloadPdfLabel,
              onPressed: _isSaving ? null : _downloadToDevice,
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              tooltip: l10n.shareInvoiceLabel,
              onPressed: _sharePdf,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            size: 44, color: AppColors.statusError),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.somethingWentWrongLabel,
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.tr(_errorMessage!),
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall
                              .copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        YogButton(
                          label: l10n.retryLabel,
                          onPressed: _loadInvoiceAndPdf,
                        ),
                      ],
                    ),
                  ),
                )
              : (inv == null || bytes == null)
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.receipt_long_outlined,
                              size: 48, color: AppColors.textMuted),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            l10n.invoiceUnavailableLabel,
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          YogButton.outline(
                            label: l10n.retryLabel,
                            onPressed: _loadInvoiceAndPdf,
                          ),
                        ],
                      ),
                    )
                  : PdfPreview(
                      build: (_) async => bytes,
                      pdfFileName: '${inv.invoiceNumber}.pdf',
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      allowPrinting: false,
                      allowSharing: false,
                      useActions: false,
                    ),
    );
  }
}
