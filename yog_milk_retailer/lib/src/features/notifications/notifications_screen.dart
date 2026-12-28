import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock_engine/contracts/notification_repository.dart';
import '../../core/mock_engine/notification_controller.dart';
import '../../core/design_system/tokens/app_colors.dart';
import '../../core/design_system/tokens/app_typography.dart';
import '../../core/localization/app_localizations.dart';
import 'widgets/notification_detail_sheet.dart';

/// Screen displaying the retailer's operational, billing, and order notifications.
/// Faithful implementation of Stitch `yog_milk_notifications`.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  NotificationCategory _selectedCategory = NotificationCategory.all;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final notifications = ref.watch(notificationsProvider);
    final meta = ref.watch(notificationMetaProvider);
    final notifier = ref.read(notificationsProvider.notifier);

    // Filter by selected category (live mode uses backend category filter;
    // offline/test mode filters local list)
    final filteredNotifications = meta.isLiveBacked
        ? notifications
        : notifications.where((n) {
            if (_selectedCategory == NotificationCategory.all) return true;
            return n.category == _selectedCategory;
          }).toList();

    // Group into Today and Earlier this week
    final now = DateTime.now();
    final todayNotifications = <NotificationEntity>[];
    final earlierNotifications = <NotificationEntity>[];

    for (final notif in filteredNotifications) {
      final diff = now.difference(notif.timestamp);
      if (diff.inHours < 24 && notif.timestamp.day == now.day) {
        todayNotifications.add(notif);
      } else {
        earlierNotifications.add(notif);
      }
    }

    final totalUnread = notifier.unreadCount;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n.tr('Notifications'),
          style: AppTypography.headlineMedium.copyWith(
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        actions: [
          if (totalUnread > 0)
            TextButton(
              onPressed: () {
                notifier.markAllAsRead();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l10n.tr('All notifications marked as read')),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              child: Text(
                l10n.tr('Mark all read'),
                style: AppTypography.titleSmall.copyWith(
                  color: const Color(0xFFFFC947),
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        color: AppColors.secondary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Daily Dawn Insight Sub-Banner
              _buildDailyInsightBanner(l10n),

              // Filter Chips Horizontal Row
              _buildFilterChipRow(l10n, notifications),

              const SizedBox(height: 8),

              // Notification stream
              if (meta.isLoading && filteredNotifications.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: List.generate(
                      4,
                      (_) => Container(
                        height: 84,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                )
              else if (meta.errorMessage != null && filteredNotifications.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          meta.isAuthError
                              ? Icons.lock_outline_rounded
                              : Icons.wifi_off_rounded,
                          size: 40,
                          color: AppColors.statusError,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          meta.isAuthError
                              ? l10n.tr('Session expired. Please sign in again.')
                              : l10n.tr('Unable to load notifications'),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.tr(meta.errorMessage!),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            if (meta.isAuthError) {
                              context.go('/welcome');
                            } else {
                              notifier.refresh();
                            }
                          },
                          child: Text(meta.isAuthError ? l10n.tr('Sign In') : l10n.tr('Retry')),
                        ),
                      ],
                    ),
                  ),
                )
              else if (filteredNotifications.isEmpty)
                _buildEmptyState(l10n)
              else ...[
                if (todayNotifications.isNotEmpty) ...[
                  _buildGroupHeader(
                    title: l10n.tr('Today'),
                    indicatorColor: AppColors.secondary,
                    subtext: l10n.trParams('{count} new alerts', {
                      'count': '${todayNotifications.where((n) => !n.isRead).length}',
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: todayNotifications
                          .map((n) => _buildNotificationCard(l10n, n, notifier))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (earlierNotifications.isNotEmpty) ...[
                  _buildGroupHeader(
                    title: l10n.tr('Earlier'),
                    indicatorColor: AppColors.outlineVariant,
                    subtext: l10n.trParams('{count} read', {
                      'count': '${earlierNotifications.where((n) => n.isRead).length}',
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: earlierNotifications
                          .map((n) => _buildNotificationCard(l10n, n, notifier))
                          .toList(),
                    ),
                  ),
                ],
                if (meta.hasMore)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: meta.isLoadingMore
                            ? null
                            : () => notifier.loadMore(),
                        child: Text(
                          meta.isLoadingMore
                              ? l10n.tr('Loading...')
                              : l10n.tr('Load More'),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 32),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyInsightBanner(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.infoLightBlue,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.infoLightBlueBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wb_sunny_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: l10n.tr('Morning milk deliveries leave the dairy at '),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.onInfoLightBlue,
                    height: 1.3,
                  ),
                  children: [
                    TextSpan(
                      text: l10n.tr('5:30 AM'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextSpan(
                      text: l10n.tr('. Pure Gir cow A2 milk tested Sattvic pure.'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChipRow(
    AppLocalizations l10n,
    List<NotificationEntity> allNotifications,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          _buildChip(
            category: NotificationCategory.all,
            label: l10n.tr('All'),
            count: allNotifications.length,
          ),
          const SizedBox(width: 8),
          _buildChip(
            category: NotificationCategory.ordersAndDelivery,
            label: l10n.tr('Orders & Delivery'),
            count: allNotifications
                .where((n) => n.category == NotificationCategory.ordersAndDelivery)
                .length,
          ),
          const SizedBox(width: 8),
          _buildChip(
            category: NotificationCategory.billing,
            label: l10n.tr('Billing'),
            count: allNotifications
                .where((n) => n.category == NotificationCategory.billing)
                .length,
          ),
          const SizedBox(width: 8),
          _buildChip(
            category: NotificationCategory.updates,
            label: l10n.tr('Updates'),
            count: allNotifications
                .where((n) => n.category == NotificationCategory.updates)
                .length,
          ),
        ],
      ),
    );
  }

  Widget _buildChip({
    required NotificationCategory category,
    required String label,
    required int count,
  }) {
    final isSelected = _selectedCategory == category;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = category;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.borderSubtle,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? AppColors.onPrimary
                    : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.secondary
                    : AppColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: AppTypography.labelSmall.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? AppColors.onPrimary
                      : AppColors.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupHeader({
    required String title,
    required Color indicatorColor,
    required String subtext,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: indicatorColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMedium.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(
            subtext,
            style: AppTypography.labelSmall.copyWith(
              fontWeight: FontWeight.w400,
              color: AppColors.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(
    AppLocalizations l10n,
    NotificationEntity notif,
    NotificationNotifier notifier,
  ) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: notif.isRead
                ? Colors.white
                : const Color(0xFFFAF6EE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                if (!notif.isRead) {
                  notifier.markAsRead(notif.id);
                }
                NotificationDetailSheet.show(context, notif);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Visual Avatar Icon
                _buildNotificationAvatar(notif),

                const SizedBox(width: 12),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.tr(notif.title),
                              style: AppTypography.titleSmall.copyWith(
                                fontWeight: notif.isRead ? FontWeight.w600 : FontWeight.bold,
                                color: notif.isRead
                                    ? AppColors.onSurface
                                    : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            _formatRelativeTime(l10n, notif.timestamp),
                            style: AppTypography.labelSmall.copyWith(
                              fontWeight: FontWeight.w400,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.tr(notif.body),
                        style: AppTypography.bodySmall.copyWith(
                          color: notif.isRead
                              ? AppColors.onSurfaceVariant
                              : AppColors.onSurface,
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (notif.actionLabel != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                l10n.tr(notif.actionLabel!),
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSmall.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 12,
                              color: AppColors.secondary,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Unread indicator dot or chevron
                if (!notif.isRead)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE89C1E),
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
        const Divider(height: 1, color: AppColors.borderSubtle),
      ],
    );
  }

  Widget _buildNotificationAvatar(NotificationEntity notif) {
    IconData icon;
    Color bgColor;
    Color iconColor;

    switch (notif.category) {
      case NotificationCategory.ordersAndDelivery:
        if (notif.title.toLowerCase().contains('dispatch') || notif.title.toLowerCase().contains('delivery')) {
          icon = Icons.local_shipping_rounded;
          bgColor = AppColors.surfaceContainerHigh;
          iconColor = AppColors.secondary;
        } else {
          icon = Icons.shopping_bag_rounded;
          bgColor = AppColors.primary;
          iconColor = AppColors.onPrimary;
        }
      case NotificationCategory.billing:
        if (notif.title.toLowerCase().contains('invoice') || notif.title.toLowerCase().contains('bill')) {
          icon = Icons.receipt_long_rounded;
          bgColor = AppColors.surfaceContainerHigh;
          iconColor = AppColors.onPrimaryContainer;
        } else {
          icon = Icons.currency_rupee_rounded;
          bgColor = AppColors.statusWarningContainer;
          iconColor = AppColors.onStatusWarning;
        }
      case NotificationCategory.updates:
        if (notif.title.toLowerCase().contains('schedule') || notif.title.toLowerCase().contains('window')) {
          icon = Icons.schedule_rounded;
          bgColor = AppColors.statusWarningContainer;
          iconColor = AppColors.onStatusWarning;
        } else if (notif.title.toLowerCase().contains('verified') || notif.title.toLowerCase().contains('account')) {
          icon = Icons.verified_user_rounded;
          bgColor = AppColors.infoLightBlue;
          iconColor = AppColors.onInfoLightBlue;
        } else {
          icon = Icons.spa_rounded;
          bgColor = AppColors.surfaceContainerHigh;
          iconColor = AppColors.secondary;
        }
      case NotificationCategory.all:
        icon = Icons.notifications_rounded;
        bgColor = AppColors.surfaceContainerHigh;
        iconColor = AppColors.secondary;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 20, color: iconColor),
    );
  }

  String _formatRelativeTime(AppLocalizations l10n, DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 60) {
      return l10n.trParams('{count}m ago', {'count': '${diff.inMinutes}'});
    } else if (diff.inHours < 24) {
      return l10n.trParams('{count}h ago', {'count': '${diff.inHours}'});
    } else if (diff.inDays == 1) {
      return l10n.tr('Yesterday');
    } else {
      return l10n.trParams('{count}d ago', {'count': '${diff.inDays}'});
    }
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 32,
              color: AppColors.outline,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.tr('No notifications here'),
            style: AppTypography.headlineMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.tr('You are completely up to date. New updates and alerts will appear here.'),
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 13,
              color: AppColors.outline,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () {
              setState(() {
                _selectedCategory = NotificationCategory.all;
              });
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.outlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.tr('Show All Notifications')),
          ),
        ],
      ),
    );
  }
}
