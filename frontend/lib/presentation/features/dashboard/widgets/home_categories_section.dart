import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../task/widgets/task_tag_picker.dart';
import '../models/dashboard_models.dart';

/// Compact root category tabs (`All`, `College`, `Personal`, `Team`) aligned
/// inline with the horizontally scrollable tag strip.
class HomeCategoriesSection extends StatelessWidget {
  final List<CategoryItem> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final List<String>? selectedTags;
  final ValueChanged<List<String>>? onSelectedTagsChanged;
  final Key? allTabKey;
  final int? totalCount;
  final int? collegeCount;
  final int? personalCount;
  final int? teamCount;
  final Set<String>? usedTagLabels;

  const HomeCategoriesSection({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
    this.selectedTags,
    this.onSelectedTagsChanged,
    this.allTabKey,
    this.totalCount,
    this.collegeCount,
    this.personalCount,
    this.teamCount,
    this.usedTagLabels,
  });

  String? get _activeTagFilter {
    final lower = selectedCategory.toLowerCase();
    if (lower == 'all' ||
        lower == 'college' ||
        lower == 'personal' ||
        lower == 'team') {
      return null;
    }
    return selectedCategory;
  }

  static final RegExp _digitRegex = RegExp(r'\d+');

  int? _countFor(CategoryItem category) {
    final lower = category.name.toLowerCase();
    if (lower == 'college' && collegeCount != null) return collegeCount;
    if (lower == 'personal' && personalCount != null) return personalCount;
    final match = _digitRegex.firstMatch(category.count);
    return match != null ? int.tryParse(match.group(0)!) : null;
  }

  @override
  Widget build(BuildContext context) {
    final bool hasMultiTags = selectedTags != null && selectedTags!.isNotEmpty;
    final rootPills = <Widget>[
      _buildRootTabPill(
        context,
        tabKey: allTabKey ?? const ValueKey('mobile_category_tab_all'),
        label: 'All',
        count: totalCount,
        isSelected: selectedCategory == 'All' && !hasMultiTags,
        onTap: () => onCategorySelected('All'),
      ),
      ...categories.map((cat) {
        return _buildRootTabPill(
          context,
          tabKey: ValueKey('mobile_category_tab_${cat.name.toLowerCase()}'),
          label: cat.name,
          count: _countFor(cat),
          isSelected: selectedCategory == cat.name,
          onTap: () => onCategorySelected(cat.name),
        );
      }),
      _buildRootTabPill(
        context,
        tabKey: const ValueKey('mobile_category_tab_team'),
        label: 'Team',
        count: teamCount,
        isSelected: selectedCategory == 'Team',
        onTap: () => onCategorySelected('Team'),
      ),
    ];

    // Single inline scrollable row: [All] [College] [Personal] [Team] + Tags
    return TagFilterStrip(
      selectedTag: onSelectedTagsChanged == null ? _activeTagFilter : null,
      selectedTags: selectedTags,
      onSelectedTagsChanged: onSelectedTagsChanged,
      scrollable: true,
      leadingChips: rootPills,
      visibleTagLabels: usedTagLabels,
      onTagSelected: onSelectedTagsChanged == null
          ? (tagLabel) {
              onCategorySelected(tagLabel ?? 'All');
            }
          : null,
    );
  }

  Widget _buildRootTabPill(
    BuildContext context, {
    required Key tabKey,
    required String label,
    required int? count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: tabKey,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.16)
                : AppColors.bgCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                  fontSize: context.rFont(12, min: 11, max: 13),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.25)
                        : AppColors.bgPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textMuted,
                      fontSize: context.rFont(10, min: 9.5, max: 11),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
