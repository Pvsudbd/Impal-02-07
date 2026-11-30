import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_context.dart';

/// Smooth circle-to-pill expanding search toolbar adapted from
/// `flutter_motion_studio` (`reference_search.dart` -> `SearchMotion.iconExpand`).
///
/// Separates the standalone `✕` collapse button outside the search form pill
/// and defers `FocusNode.requestFocus()` until the expand morph finishes so the
/// mobile software keyboard rises once without blinking or dropping.
class IconExpandSearchToolbar extends StatefulWidget {
  final double maxWidth;
  final double height;
  final double collapsedSize;
  final double expandedHeight;
  final bool isExpanded;
  final FocusNode focusNode;
  final TextEditingController controller;
  final Widget leadingToolbar;
  final String hintText;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;
  final ValueChanged<String> onQueryChanged;
  final Key? expandButtonKey;
  final Key? expandedBoxKey;
  final Key? textFieldKey;
  final Key? clearButtonKey;
  final Key? collapseButtonKey;

  const IconExpandSearchToolbar({
    super.key,
    required this.maxWidth,
    this.height = 48.0,
    this.collapsedSize = 38.0,
    this.expandedHeight = 44.0,
    required this.isExpanded,
    required this.focusNode,
    required this.controller,
    required this.leadingToolbar,
    this.hintText = 'Search...',
    required this.onExpand,
    required this.onCollapse,
    required this.onQueryChanged,
    this.expandButtonKey,
    this.expandedBoxKey,
    this.textFieldKey,
    this.clearButtonKey,
    this.collapseButtonKey,
  });

  static final RegExp _wordSplit = RegExp(r'[\s\-_/.,()•]+');

  /// Matches [q] against starting boundaries of words inside [source].
  static bool matchesWordPrefix(String source, String q) {
    final trimmed = source.trim().toLowerCase();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith(q)) return true;
    return trimmed
        .split(_wordSplit)
        .any((word) => word.isNotEmpty && word.startsWith(q));
  }

  /// Live search matcher avoiding middle-of-word vowel hits on single letters
  /// while matching substrings across visible fields for 2+ characters.
  static bool matchesQuery({
    required String query,
    required String title,
    List<String> prefixTags = const [],
    String? leadingField,
    List<String?> substringFields = const [],
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    if (q.length == 1) {
      return matchesWordPrefix(title, q) ||
          (leadingField != null &&
              leadingField.trim().toLowerCase().startsWith(q)) ||
          prefixTags.any((tag) => matchesWordPrefix(tag, q));
    }

    if (title.toLowerCase().contains(q)) return true;
    if (leadingField != null && leadingField.toLowerCase().contains(q)) {
      return true;
    }
    if (prefixTags.any((tag) => tag.toLowerCase().contains(q))) return true;
    return substringFields
        .any((field) => field != null && field.toLowerCase().contains(q));
  }

  @override
  State<IconExpandSearchToolbar> createState() =>
      _IconExpandSearchToolbarState();
}

class _IconExpandSearchToolbarState extends State<IconExpandSearchToolbar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _morphCurve;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: widget.isExpanded ? 1.0 : 0.0,
    );
    _morphCurve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: Curves.easeInOutCubic,
    );
    _controller.addStatusListener(_onAnimationStatusChanged);
    widget.focusNode.addListener(_onFocusChanged);
    _hasFocus = widget.focusNode.hasFocus;
  }

  void _onAnimationStatusChanged(AnimationStatus status) {
    // Request focus only once the pill reaches final resting width/opacity so
    // mobile IME never attaches to a zero-opacity moving TextField and blinks.
    if (status == AnimationStatus.completed &&
        widget.isExpanded &&
        mounted &&
        !widget.focusNode.hasFocus) {
      widget.focusNode.requestFocus();
    }
  }

  void _onFocusChanged() {
    if (mounted && _hasFocus != widget.focusNode.hasFocus) {
      setState(() => _hasFocus = widget.focusNode.hasFocus);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableMotion) {
      _controller.duration = Duration.zero;
      _controller.value = widget.isExpanded ? 1.0 : 0.0;
    } else if (_controller.duration == Duration.zero) {
      _controller.duration = const Duration(milliseconds: 320);
    }
  }

  @override
  void didUpdateWidget(covariant IconExpandSearchToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChanged);
      widget.focusNode.addListener(_onFocusChanged);
      _hasFocus = widget.focusNode.hasFocus;
    }
    if (widget.isExpanded != oldWidget.isExpanded) {
      final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableMotion) {
        _controller.value = widget.isExpanded ? 1.0 : 0.0;
        if (widget.isExpanded) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && widget.isExpanded && !widget.focusNode.hasFocus) {
              widget.focusNode.requestFocus();
            }
          });
        }
      } else if (widget.isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onAnimationStatusChanged);
    widget.focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final double collapsedSize = widget.collapsedSize;
    final double expandedHeight = widget.expandedHeight;
    const double closeGap = 8.0;
    final double closeSlotWidth = collapsedSize + closeGap;
    final double fullWidth = math.max(collapsedSize, widget.maxWidth);
    final double expandedFormWidth =
        math.max(collapsedSize, fullWidth - closeSlotWidth);

    return RepaintBoundary(
      child: SizedBox(
        width: fullWidth,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final double t = disableMotion
                ? (widget.isExpanded ? 1.0 : 0.0)
                : _morphCurve.value.clamp(0.0, 1.0);
            final bool showCollapsed = t <= 0.03 && !widget.isExpanded;
            final double pillWidth =
                collapsedSize + (expandedFormWidth - collapsedSize) * t;
            final double pillHeight =
                collapsedSize + (expandedHeight - collapsedSize) * t;
            final double rightInset = closeSlotWidth * t;
            final double collapsedRadius = collapsedSize / 2.0;
            final double radius =
                collapsedRadius + (12.0 - collapsedRadius) * t;
            final double borderWidth = t > 0.35 && _hasFocus ? 1.2 : 0.8;
            final Color borderColor = t > 0.35 && _hasFocus
                ? AppColors.primary
                : AppColors.borderSubtle;
            final double headerOpacity = (1.0 - t * 1.8).clamp(0.0, 1.0);
            final double closeOpacity = ((t - 0.25) / 0.75).clamp(0.0, 1.0);

            return Stack(
              alignment: Alignment.centerRight,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.only(right: collapsedSize + 10),
                    child: IgnorePointer(
                      ignoring: widget.isExpanded || t > 0.05,
                      child: Opacity(
                        opacity: headerOpacity,
                        child: Transform.translate(
                          offset: Offset(-12.0 * t, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: widget.leadingToolbar,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Standalone X collapse button separated outside the search form
                if (!showCollapsed && closeOpacity > 0.02)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: collapsedSize + 4,
                    child: Opacity(
                      opacity: closeOpacity,
                      child: Transform.scale(
                        scale: 0.75 + 0.25 * closeOpacity,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            key: widget.collapseButtonKey,
                            canRequestFocus: false,
                            borderRadius: BorderRadius.circular(22),
                            onTap: widget.onCollapse,
                            child: Center(
                              child: Container(
                                width: collapsedSize,
                                height: collapsedSize,
                                decoration: BoxDecoration(
                                  color: AppColors.bgCard,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                    width: 0.8,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // Morphing Search Form (circle -> pill) separated from X
                Positioned(
                  right: rightInset,
                  top: (widget.height - expandedHeight) / 2,
                  width: math.max(collapsedSize, pillWidth),
                  height: expandedHeight,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      key: showCollapsed ? null : widget.expandedBoxKey,
                      width: pillWidth,
                      height: pillHeight,
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(
                          color: borderColor,
                          width: borderWidth,
                        ),
                      ),
                      child: showCollapsed
                          ? Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                key: widget.expandButtonKey,
                                canRequestFocus: false,
                                borderRadius: BorderRadius.circular(radius),
                                onTap: widget.onExpand,
                                child: const Center(
                                  child: Icon(
                                    Icons.search_rounded,
                                    size: 18,
                                    color: AppColors.textBody,
                                  ),
                                ),
                              ),
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(radius),
                              child: OverflowBox(
                                minWidth: expandedFormWidth - borderWidth * 2,
                                maxWidth: expandedFormWidth - borderWidth * 2,
                                alignment: Alignment.centerLeft,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 40,
                                        height: expandedHeight,
                                        child: Center(
                                          child: Icon(
                                            Icons.search_rounded,
                                            size: 19,
                                            color: t > 0.5 && _hasFocus
                                                ? AppColors.primaryAccent
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Opacity(
                                          opacity: ((t - 0.15) / 0.85)
                                              .clamp(0.0, 1.0),
                                          child: TextField(
                                            key: widget.textFieldKey,
                                            controller: widget.controller,
                                            focusNode: widget.focusNode,
                                            enabled: t > 0.4 || widget.isExpanded,
                                            textInputAction:
                                                TextInputAction.search,
                                            onChanged: (val) {
                                              widget.onQueryChanged(val);
                                              setState(() {});
                                            },
                                            style: TextStyle(
                                              color: AppColors.textWhite,
                                              fontSize: context.rFont(
                                                13,
                                                min: 11.5,
                                                max: 15,
                                              ),
                                              fontFamily: 'Inter',
                                              fontWeight: FontWeight.w400,
                                            ),
                                            cursorColor: AppColors.primary,
                                            decoration: InputDecoration(
                                              hintText: widget.hintText,
                                              hintStyle: TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: context.rFont(
                                                  12.5,
                                                  min: 11,
                                                  max: 14,
                                                ),
                                                fontFamily: 'Inter',
                                              ),
                                              border: InputBorder.none,
                                              enabledBorder: InputBorder.none,
                                              focusedBorder: InputBorder.none,
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 10,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (widget.controller.text.isNotEmpty)
                                        SizedBox(
                                          width: 38,
                                          height: expandedHeight,
                                          child: InkWell(
                                            key: widget.clearButtonKey,
                                            canRequestFocus: false,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            onTap: () {
                                              widget.controller.clear();
                                              widget.onQueryChanged('');
                                              widget.focusNode.requestFocus();
                                              setState(() {});
                                            },
                                            child: const Center(
                                              child: Icon(
                                                Icons.backspace_outlined,
                                                size: 16,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ),
                                        )
                                      else
                                        const SizedBox(width: 12),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Isolated bottom spacer reading `MediaQuery.viewInsetsOf(context).bottom`
/// locally so parent scroll views do not rebuild the whole page during keyboard
/// rise animations.
class KeyboardBottomSpacer extends StatelessWidget {
  final double minHeight;
  final double extraInsetPadding;

  const KeyboardBottomSpacer({
    super.key,
    required this.minHeight,
    this.extraInsetPadding = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return SizedBox(
      height: math.max(minHeight, inset + extraInsetPadding),
    );
  }
}
