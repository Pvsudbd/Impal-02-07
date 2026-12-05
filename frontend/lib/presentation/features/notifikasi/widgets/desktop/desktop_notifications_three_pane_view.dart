import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../models/notification_model.dart';
import '../../models/notification_repository.dart';

enum _InboxStatusFilter { all, unread, read }

/// Desktop 3-pane Notifications / Inbox page.
///
/// Layout:
/// - Left (`240 dp`): Persistent filter sidebar (`Views` & `Categories`).
/// - Middle (`Expanded`): Searchable, date-grouped notification inbox list.
/// - Right (`340 dp`, collapsible): Full notification details & quick actions.
class DesktopNotificationsThreePaneView extends StatefulWidget {
  final VoidCallback? onOpenTasks;
  final VoidCallback? onOpenSchedule;
  final VoidCallback? onOpenTeam;
  final VoidCallback? onOpenSmartPriority;

  const DesktopNotificationsThreePaneView({
    super.key,
    this.onOpenTasks,
    this.onOpenSchedule,
    this.onOpenTeam,
    this.onOpenSmartPriority,
  });

  @override
  State<DesktopNotificationsThreePaneView> createState() =>
      _DesktopNotificationsThreePaneViewState();
}

class _DesktopNotificationsThreePaneViewState
    extends State<DesktopNotificationsThreePaneView> {
  final TextEditingController _searchController = TextEditingController();
  _InboxStatusFilter _statusFilter = _InboxStatusFilter.all;
  NotificationCategory _selectedCategory = NotificationCategory.all;
  String _searchQuery = '';
  String? _selectedNotificationId;
  bool _isDetailClosed = false;

  @override
  void initState() {
    super.initState();
    NotificationRepository.instance.init();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<NotificationModel> _applyFilters(List<NotificationModel> all) {
    final query = _searchQuery.trim().toLowerCase();
    return all.where((item) {
      if (_statusFilter == _InboxStatusFilter.unread && item.isRead) {
        return false;
      }
      if (_statusFilter == _InboxStatusFilter.read && !item.isRead) {
        return false;
      }
      if (_selectedCategory != NotificationCategory.all &&
          item.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack =
            '${item.title} ${item.description} ${item.categoryLabel} ${item.statusTag}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  NotificationModel? _resolveSelected(List<NotificationModel> filtered) {
    if (_isDetailClosed || filtered.isEmpty) return null;
    if (_selectedNotificationId != null) {
      for (final item in filtered) {
        if (item.id == _selectedNotificationId) return item;
      }
    }
    return filtered.first;
  }

  void _handleSelectNotification(NotificationModel item) {
    setState(() {
      _selectedNotificationId = item.id;
      _isDetailClosed = false;
    });
    if (!item.isRead) {
      NotificationRepository.instance.markAsRead(item.id);
    }
  }

  void _handlePrimaryAction(NotificationModel item) {
    if (!item.isRead) {
      NotificationRepository.instance.markAsRead(item.id);
    }
    switch (item.actionType) {
      case NotificationActionType.viewTask:
        widget.onOpenTasks?.call();
      case NotificationActionType.classroom:
      case NotificationActionType.sessionDetails:
        widget.onOpenSchedule?.call();
      case NotificationActionType.openTeam:
        widget.onOpenTeam?.call();
      case NotificationActionType.aiReason:
        widget.onOpenSmartPriority?.call();
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _statusFilter = _InboxStatusFilter.all;
      _selectedCategory = NotificationCategory.all;
      _searchQuery = '';
      _isDetailClosed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationRepository.instance,
      builder: (context, _) {
        final all = NotificationRepository.instance.notifications;
        final filtered = _applyFilters(all);
        final selected = _resolveSelected(filtered);

        return LayoutBuilder(
          builder: (context, constraints) {
            const leftWidth = 240.0;
            final rightWidth = (constraints.maxWidth * 0.34).clamp(
              320.0,
              430.0,
            );

            return Container(
              color: AppColors.bgPrimary,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildLeftFilterSidebar(all, width: leftWidth),
                  Expanded(
                    child: _buildMiddleInboxPane(
                      all: all,
                      filtered: filtered,
                      selected: selected,
                    ),
                  ),
                  if (selected != null)
                    _buildRightDetailPane(selected, width: rightWidth),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLeftFilterSidebar(
    List<NotificationModel> all, {
    double width = 240,
  }) {
    final unreadCount = all.where((n) => !n.isRead).length;
    final readCount = all.length - unreadCount;

    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          right: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        children: [
          _buildSidebarSectionTitle('Views'),
          const SizedBox(height: 8),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_view_all'),
            icon: Icons.all_inbox_rounded,
            label: 'All',
            count: all.length,
            isActive: _statusFilter == _InboxStatusFilter.all,
            onTap: () => setState(() {
              _statusFilter = _InboxStatusFilter.all;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_view_unread'),
            icon: Icons.mark_email_unread_outlined,
            label: 'Unread',
            count: unreadCount,
            highlightCount: unreadCount > 0,
            isActive: _statusFilter == _InboxStatusFilter.unread,
            onTap: () => setState(() {
              _statusFilter = _InboxStatusFilter.unread;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_view_read'),
            icon: Icons.mark_email_read_outlined,
            label: 'Read',
            count: readCount,
            isActive: _statusFilter == _InboxStatusFilter.read,
            onTap: () => setState(() {
              _statusFilter = _InboxStatusFilter.read;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 14),
          _buildSidebarSectionTitle('Categories'),
          const SizedBox(height: 8),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_cat_all'),
            icon: Icons.apps_rounded,
            label: 'All Categories',
            count: all.length,
            isActive: _selectedCategory == NotificationCategory.all,
            onTap: () => setState(() {
              _selectedCategory = NotificationCategory.all;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_cat_deadline'),
            dotColor: const Color(0xFFFA6144),
            label: 'Deadline',
            count: all
                .where((n) => n.category == NotificationCategory.deadline)
                .length,
            isActive: _selectedCategory == NotificationCategory.deadline,
            onTap: () => setState(() {
              _selectedCategory = NotificationCategory.deadline;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_cat_lecture'),
            dotColor: const Color(0xFF5B93FF),
            label: 'Lecture',
            count: all
                .where((n) => n.category == NotificationCategory.lecture)
                .length,
            isActive: _selectedCategory == NotificationCategory.lecture,
            onTap: () => setState(() {
              _selectedCategory = NotificationCategory.lecture;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_cat_team'),
            dotColor: const Color(0xFF8B5CF6),
            label: 'Team',
            count: all
                .where((n) => n.category == NotificationCategory.team)
                .length,
            isActive: _selectedCategory == NotificationCategory.team,
            onTap: () => setState(() {
              _selectedCategory = NotificationCategory.team;
              _isDetailClosed = false;
            }),
          ),
          const SizedBox(height: 2),
          _FilterSidebarItem(
            key: const ValueKey('notif_filter_cat_ai'),
            dotColor: const Color(0xFF10B981),
            label: 'AI System',
            count: all
                .where((n) => n.category == NotificationCategory.aiSystem)
                .length,
            isActive: _selectedCategory == NotificationCategory.aiSystem,
            onTap: () => setState(() {
              _selectedCategory = NotificationCategory.aiSystem;
              _isDetailClosed = false;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String get _activeFilterSummary {
    final statusLabel = switch (_statusFilter) {
      _InboxStatusFilter.all => 'All',
      _InboxStatusFilter.unread => 'Unread',
      _InboxStatusFilter.read => 'Read',
    };
    final catLabel = switch (_selectedCategory) {
      NotificationCategory.all => 'All Categories',
      NotificationCategory.deadline => 'Deadline',
      NotificationCategory.lecture => 'Lecture',
      NotificationCategory.team => 'Team',
      NotificationCategory.aiSystem => 'AI System',
    };
    return '$statusLabel • $catLabel';
  }

  Widget _buildMiddleInboxPane({
    required List<NotificationModel> all,
    required List<NotificationModel> filtered,
    required NotificationModel? selected,
  }) {
    final unreadCount = all.where((n) => !n.isRead).length;
    final hasActiveFilters = _statusFilter != _InboxStatusFilter.all ||
        _selectedCategory != NotificationCategory.all ||
        _searchQuery.trim().isNotEmpty;

    final rows = _buildGroupedEntries(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Integrated top toolbar (matching Home 3-pane header without divider)
        Container(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
          color: AppColors.bgPrimary,
          child: LayoutBuilder(
            builder: (context, toolbarConstraints) {
              final titleBlock = Row(
                children: [
                  const Flexible(
                    child: Text(
                      'Notifications',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      '${filtered.length}',
                      style: const TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 11.5,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      _activeFilterSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'Inter',
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              );

              final searchBox = SizedBox(
                height: 38,
                child: TextField(
                  key: const ValueKey('notif_inbox_search_field'),
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search notifications...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.bgCard,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.borderSubtle,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.borderSubtle,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              );

              final markAllBtn = SizedBox(
                height: 38,
                child: OutlinedButton.icon(
                  key: const ValueKey('notif_inbox_mark_all_read_btn'),
                  onPressed: unreadCount > 0
                      ? () => NotificationRepository.instance.markAllAsRead()
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: unreadCount > 0
                        ? Colors.white
                        : AppColors.textMuted,
                    backgroundColor: AppColors.bgCard,
                    side: const BorderSide(color: AppColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.done_all_rounded, size: 16),
                  label: const Text(
                    'Mark All Read',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );

              if (toolbarConstraints.maxWidth < 580) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: titleBlock),
                        const SizedBox(width: 12),
                        markAllBtn,
                      ],
                    ),
                    const SizedBox(height: 12),
                    searchBox,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12),
                  SizedBox(width: 240, child: searchBox),
                  const SizedBox(width: 12),
                  markAllBtn,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyState(hasActiveFilters: hasActiveFilters)
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(22, 2, 22, 24),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final entry = rows[index];
                    if (entry.header != null) {
                      final groupCount = filtered
                          .where(
                            (n) =>
                                _formatGroupLabel(n.dateGroup) == entry.header,
                          )
                          .length;
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          0,
                          index == 0 ? 4 : 16,
                          0,
                          8,
                        ),
                        child: Row(
                          children: [
                            Text(
                              entry.header!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$groupCount',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final item = entry.item!;
                    return _NotificationInboxRow(
                      key: ValueKey('notif_inbox_row_${item.id}'),
                      item: item,
                      isSelected: selected?.id == item.id,
                      onTap: () => _handleSelectNotification(item),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String _formatGroupLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Earlier';
    final lower = trimmed.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }

  List<_InboxListEntry> _buildGroupedEntries(List<NotificationModel> items) {
    final entries = <_InboxListEntry>[];
    String? currentGroup;
    for (final item in items) {
      final group = _formatGroupLabel(item.dateGroup);
      if (group != currentGroup) {
        currentGroup = group;
        entries.add(_InboxListEntry.header(group));
      }
      entries.add(_InboxListEntry.item(item));
    }
    return entries;
  }

  Widget _buildEmptyState({required bool hasActiveFilters}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.notifications_off_outlined,
                color: AppColors.textMuted,
                size: 26,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasActiveFilters
                  ? 'No notifications match your filter'
                  : 'You are all caught up',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasActiveFilters
                  ? 'Try clearing your search or switching category filters.'
                  : 'New deadline alerts, class updates, and team activity will appear here.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
            if (hasActiveFilters) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                key: const ValueKey('notif_inbox_reset_filters_btn'),
                onPressed: _resetFilters,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.borderSubtle),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Reset Filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _rightSectionLabel(String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildRightDetailPane(
    NotificationModel item, {
    double width = 340,
  }) {
    return Container(
      key: const ValueKey('notif_inbox_detail_pane'),
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header: Title vertically centered with Close button (matching Home _RightDetailContent)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 20, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('notif_inbox_close_detail_btn'),
                  tooltip: 'Close details',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _isDetailClosed = true),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Flat Detail Body (matching Home _RightDetailContent)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 20, 20),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: _rightSectionLabel('Notification Details')),
                    _DetailBadge(
                      label: item.statusTag,
                      bgColor: item.statusTagColor.withValues(alpha: 0.18),
                      textColor: item.statusTagColor,
                    ),
                    const SizedBox(width: 6),
                    _DetailBadge(
                      label: item.isRead ? 'Read' : 'Unread',
                      bgColor: item.isRead
                          ? AppColors.bgCard
                          : AppColors.primary.withValues(alpha: 0.18),
                      textColor:
                          item.isRead ? AppColors.textMuted : AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _MetaRow(label: 'Category', value: item.categoryLabel),
                const SizedBox(height: 10),
                _MetaRow(label: 'Date', value: item.dateFormatted),
                const SizedBox(height: 10),
                _MetaRow(
                  label: 'Time',
                  value: item.timestamp,
                  tabular: true,
                ),
                const SizedBox(height: 20),
                _rightSectionLabel('Description'),
                const SizedBox(height: 8),
                Text(
                  item.description,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    key: const ValueKey('notif_inbox_primary_action_btn'),
                    onPressed: () => _handlePrimaryAction(item),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(
                      item.actionLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (!item.isRead) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 38,
                    child: OutlinedButton(
                      key: const ValueKey('notif_inbox_mark_read_btn'),
                      onPressed: () =>
                          NotificationRepository.instance.markAsRead(item.id),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.borderSubtle),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Mark as Read',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InboxListEntry {
  final String? header;
  final NotificationModel? item;

  const _InboxListEntry._({this.header, this.item});

  factory _InboxListEntry.header(String header) =>
      _InboxListEntry._(header: header);

  factory _InboxListEntry.item(NotificationModel item) =>
      _InboxListEntry._(item: item);
}

class _FilterSidebarItem extends StatelessWidget {
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final int count;
  final bool highlightCount;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterSidebarItem({
    super.key,
    this.icon,
    this.dotColor,
    required this.label,
    required this.count,
    this.highlightCount = false,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? AppColors.bgCard : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 16,
                  color: isActive
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                )
              else if (dotColor != null)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? Colors.white : AppColors.textBody,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: (isActive || highlightCount)
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                  fontSize: 12,
                  fontFamily: 'Inter',
                  fontWeight:
                      (isActive || highlightCount) ? FontWeight.w700 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationInboxRow extends StatefulWidget {
  final NotificationModel item;
  final bool isSelected;
  final VoidCallback onTap;

  const _NotificationInboxRow({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NotificationInboxRow> createState() => _NotificationInboxRowState();
}

class _NotificationInboxRowState extends State<_NotificationInboxRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final borderColor = widget.isSelected
        ? AppColors.primary
        : (_isHovered ? AppColors.borderMedium : AppColors.borderSubtle);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: widget.isSelected ? 1.5 : 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: item.accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(item.icon, color: item.accentColor, size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!item.isRead) ...[
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: item.isRead
                                  ? AppColors.textBody
                                  : Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _DetailBadge(
                          label: item.statusTag,
                          bgColor: item.statusTagColor.withValues(alpha: 0.16),
                          textColor: item.statusTagColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            item.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'Inter',
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '•',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${item.categoryLabel} • ${item.timestamp}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'Inter',
                              color: AppColors.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _DetailBadge({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final bool tabular;

  const _MetaRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: const Color(0xFFCBD5E1),
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              height: 1.35,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ),
      ],
    );
  }
}
