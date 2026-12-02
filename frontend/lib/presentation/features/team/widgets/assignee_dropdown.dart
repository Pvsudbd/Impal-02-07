import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../models/team_member_model.dart';

/// Expandable multi-select dropdown for assigning team tasks to one or more members,
/// styled with 3D origami Fold-Down Menu motion.
class AssigneeDropdown extends StatefulWidget {
  final List<TeamMemberModel> members;
  final List<TeamMemberModel> selectedMembers;
  final ValueChanged<List<TeamMemberModel>> onMembersChanged;

  const AssigneeDropdown({
    super.key,
    required this.members,
    required this.selectedMembers,
    required this.onMembersChanged,
  });

  @override
  State<AssigneeDropdown> createState() => _AssigneeDropdownState();
}

class _AssigneeDropdownState extends State<AssigneeDropdown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  bool _isExpanded = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.2, 0.9, 0.3, 1.0),
      reverseCurve: Curves.easeInOutCubic,
    );
    _controller.value = _isExpanded ? 1.0 : 0.0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    final disableMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    setState(() {
      _isExpanded = !_isExpanded;
      if (disableMotion) {
        _controller.value = _isExpanded ? 1.0 : 0.0;
      } else if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  void _toggleMember(TeamMemberModel member) {
    final isAlreadySelected =
        widget.selectedMembers.any((m) => m.id == member.id);
    final updatedList = List<TeamMemberModel>.from(widget.selectedMembers);

    if (isAlreadySelected) {
      updatedList.removeWhere((m) => m.id == member.id);
    } else {
      updatedList.add(member);
    }

    widget.onMembersChanged(updatedList);
  }

  String _getHeaderTitle() {
    if (widget.selectedMembers.isEmpty) {
      return 'Select Person';
    } else if (widget.selectedMembers.length == 1) {
      return widget.selectedMembers.first.name;
    } else if (widget.selectedMembers.length == 2) {
      final first = widget.selectedMembers[0].name.split(' ').first;
      final second = widget.selectedMembers[1].name.split(' ').first;
      return '$first, $second';
    } else {
      return '${widget.selectedMembers.length} People Selected';
    }
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = context.animationsDisabled;
    final hasSelection = widget.selectedMembers.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 24,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Assign To',
                style: TextStyle(
                  color: AppColors.textWhite,
                  fontSize: context.rFont(13, min: 11, max: 15),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.selectedMembers.length > 1)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    '${widget.selectedMembers.length} assigned',
                    style: TextStyle(
                      color: AppColors.primaryAccent,
                      fontSize: context.rFont(11, min: 10, max: 12),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: context.rSpacing(8)),
        RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final headerWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 280.0;
              final insetWidth = math.max(120.0, headerWidth - 10.0);

              return AnimatedBuilder(
                animation: _animation,
                builder: (context, _) {
                  final progress = disableMotion
                      ? (_isExpanded ? 1.0 : 0.0)
                      : _animation.value;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 1. Capped Rounded Header Button
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleExpanded,
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: AppColors.bgCard,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isExpanded
                                  ? AppColors.primary
                                  : AppColors.borderSubtle,
                              width: _isExpanded ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _getHeaderTitle(),
                                  style: TextStyle(
                                    color: hasSelection
                                        ? Colors.white
                                        : AppColors.textMuted,
                                    fontSize: context.rFont(13.5, min: 12, max: 15),
                                    fontFamily: 'Inter',
                                    fontWeight: hasSelection
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedRotation(
                                turns: progress * 0.5,
                                duration: Duration.zero,
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: _isExpanded
                                      ? Colors.white
                                      : AppColors.textMuted,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 2. Inset 3D Origami Unrolling Panel
                      if (progress > 0.001)
                        Container(
                          width: insetWidth,
                          decoration: BoxDecoration(
                            color: const Color(0xFF242832),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(12),
                            ),
                            border: const Border(
                              left: BorderSide(
                                color: AppColors.borderSubtle,
                                width: 1.0,
                              ),
                              right: BorderSide(
                                color: AppColors.borderSubtle,
                                width: 1.0,
                              ),
                              bottom: BorderSide(
                                color: AppColors.borderSubtle,
                                width: 1.0,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: 0.25 * progress),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(11),
                            ),
                            child: ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: progress,
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    top: 4.0,
                                    bottom: 6.0,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (int i = 0;
                                          i < widget.members.length;
                                          i++)
                                        _buildFoldMemberRow(
                                          index: i,
                                          total: widget.members.length,
                                          progress: progress,
                                          member: widget.members[i],
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFoldMemberRow({
    required int index,
    required int total,
    required double progress,
    required TeamMemberModel member,
  }) {
    final safeTotal = math.max(1, total);
    final start = (index / safeTotal) * 0.45;
    final end = math.min(1.0, start + 0.42);
    final span = math.max(0.01, end - start);
    final rowT = ((progress - start) / span).clamp(0.0, 1.0);
    final rowEase = Curves.easeOutCubic.transform(rowT);
    final foldAngle = (1.0 - rowEase) * (-math.pi / 2);
    final shadowOpacity = (1.0 - rowEase) * 0.45;

    final isSelected = widget.selectedMembers.any((m) => m.id == member.id);

    return Transform(
      alignment: Alignment.topCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateX(foldAngle),
      child: Opacity(
        opacity: (rowT * 1.4).clamp(0.0, 1.0),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _toggleMember(member),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: member.avatarColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.bgCard,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            member.initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          member.name,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.9),
                            fontSize: context.rFont(13, min: 11.5, max: 14.5),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.borderMedium,
                            width: 1.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                size: 12,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              if (shadowOpacity > 0.01)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: shadowOpacity),
                            Colors.black.withValues(alpha: shadowOpacity * 0.25),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
