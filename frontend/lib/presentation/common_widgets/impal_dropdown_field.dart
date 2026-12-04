import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_context.dart';

/// Unified dropdown field styled with 3D origami Fold-Down Menu motion
/// (matching flutter_motion_studio FoldDownMenu) across all forms.
class ImpalDropdownField<T> extends StatefulWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hintText;
  final Color? headerColor;

  const ImpalDropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hintText,
    this.headerColor,
  });

  static InputDecoration decoration(
    BuildContext context, {
    String? hintText,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        color: AppColors.textMuted,
        fontSize: context.rFont(13.5, min: 12, max: 15),
        fontFamily: 'Inter',
      ),
      filled: true,
      fillColor: AppColors.bgCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  @override
  State<ImpalDropdownField<T>> createState() => _ImpalDropdownFieldState<T>();
}

class _ImpalDropdownFieldState<T> extends State<ImpalDropdownField<T>>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _overlayController = OverlayPortalController();
  final Object _tapRegionGroupId = Object();

  late final AnimationController _controller;
  late final Animation<double> _animation;

  bool _isOpen = false;
  bool _openUpward = false;
  double _maxMenuHeight = 240.0;
  double _headerWidth = 200.0;

  static const double _headerHeight = 48.0;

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
    _controller.addStatusListener(_handleAnimationStatus);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_isOpen) {
      if (_overlayController.isShowing) {
        _overlayController.hide();
      }
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (widget.onChanged == null || widget.items.isEmpty) return;
    if (_isOpen) {
      _close();
    } else {
      _open();
    }
  }

  void _open() {
    if (_isOpen) return;
    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _computePlacement();
    setState(() => _isOpen = true);
    if (!_overlayController.isShowing) {
      _overlayController.show();
    }
    if (reduceMotion) {
      _controller.value = 1.0;
    } else {
      _controller.forward(from: _controller.value);
    }
  }

  void _computePlacement() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      _openUpward = false;
      _maxMenuHeight = 240.0;
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero);
    final padding = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final safeTop = padding.top + 12.0;
    final safeBottom =
        size.height - math.max(padding.bottom, viewInsets.bottom) - 12.0;
    final spaceBelow = math.max(0.0, safeBottom - (topLeft.dy + _headerHeight));
    final spaceAbove = math.max(0.0, topLeft.dy - safeTop);

    final shouldFlipUp = spaceBelow < 160.0 && spaceAbove > spaceBelow;
    _openUpward = shouldFlipUp;
    final available = shouldFlipUp ? spaceAbove : spaceBelow;
    _maxMenuHeight = available.clamp(96.0, 240.0);
  }

  void _close() {
    if (!_isOpen) return;
    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() => _isOpen = false);
    if (reduceMotion) {
      _controller.value = 0.0;
      if (_overlayController.isShowing) {
        _overlayController.hide();
      }
    } else {
      _controller.reverse();
    }
  }

  DropdownMenuItem<T>? _findSelectedItem() {
    if (widget.value == null) return null;
    for (final item in widget.items) {
      if (item.value == widget.value) {
        return item;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selectedItem = _findSelectedItem();
    final isDisabled = widget.onChanged == null || widget.items.isEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
          _headerWidth = constraints.maxWidth;
        }

        return RepaintBoundary(
          child: CompositedTransformTarget(
            link: _layerLink,
            child: OverlayPortal(
              controller: _overlayController,
              overlayChildBuilder: (overlayContext) =>
                  _buildOverlayMenu(overlayContext),
              child: TapRegion(
                groupId: _tapRegionGroupId,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: isDisabled ? null : _toggle,
                  child: AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) {
                      final reduceMotion =
                          MediaQuery.maybeOf(context)?.disableAnimations ??
                              false;
                      final progress =
                          reduceMotion ? (_isOpen ? 1.0 : 0.0) : _animation.value;

                      return Container(
                        height: _headerHeight,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: widget.headerColor ?? AppColors.bgCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isOpen
                                ? AppColors.primary
                                : AppColors.borderSubtle,
                            width: _isOpen ? 1.5 : 1.0,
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
                          children: [
                            Expanded(
                              child: DefaultTextStyle(
                                style: TextStyle(
                                  color: selectedItem != null
                                      ? Colors.white
                                      : AppColors.textMuted,
                                  fontSize:
                                      context.rFont(13.5, min: 12, max: 15),
                                  fontFamily: 'Inter',
                                  fontWeight: selectedItem != null
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                child: selectedItem != null
                                    ? selectedItem.child
                                    : Text(
                                        widget.hintText ?? 'Select option',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedRotation(
                              turns: progress * 0.5,
                              duration: Duration.zero,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _isOpen
                                    ? Colors.white
                                    : AppColors.textMuted,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverlayMenu(BuildContext overlayContext) {
    final insetWidth = math.max(120.0, _headerWidth - 10.0);
    const dropdownBg = Color(0xFF242832);
    const dropdownBorder = AppColors.borderSubtle;
    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Positioned.fill(
      child: Stack(
        children: [
          CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: _openUpward ? Alignment.topLeft : Alignment.bottomLeft,
            followerAnchor:
                _openUpward ? Alignment.bottomLeft : Alignment.topLeft,
            offset: const Offset(5.0, 0.0),
            child: TapRegion(
              groupId: _tapRegionGroupId,
              onTapOutside: (_) => _close(),
              child: Material(
                color: Colors.transparent,
                child: AnimatedBuilder(
                  animation: _animation,
                  builder: (context, _) {
                    final progress = reduceMotion
                        ? (_isOpen ? 1.0 : 0.0)
                        : _animation.value;
                    if (progress <= 0.001) {
                      return const SizedBox.shrink();
                    }

                    final panelRadius = _openUpward
                        ? const BorderRadius.vertical(top: Radius.circular(12))
                        : const BorderRadius.vertical(
                            bottom: Radius.circular(12),
                          );
                    final innerClipRadius = _openUpward
                        ? const BorderRadius.vertical(top: Radius.circular(11))
                        : const BorderRadius.vertical(
                            bottom: Radius.circular(11),
                          );

                    return Container(
                      width: insetWidth,
                      decoration: BoxDecoration(
                        color: dropdownBg,
                        borderRadius: panelRadius,
                        border: Border(
                          top: _openUpward
                              ? const BorderSide(
                                  color: dropdownBorder,
                                  width: 1.0,
                                )
                              : BorderSide.none,
                          left: const BorderSide(
                            color: dropdownBorder,
                            width: 1.0,
                          ),
                          right: const BorderSide(
                            color: dropdownBorder,
                            width: 1.0,
                          ),
                          bottom: _openUpward
                              ? BorderSide.none
                              : const BorderSide(
                                  color: dropdownBorder,
                                  width: 1.0,
                                ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                Colors.black.withValues(alpha: 0.28 * progress),
                            blurRadius: 10,
                            offset: Offset(0, _openUpward ? -5 : 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: innerClipRadius,
                        child: ClipRect(
                          child: Align(
                            alignment: _openUpward
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            heightFactor: progress,
                            child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(maxHeight: _maxMenuHeight),
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                padding: const EdgeInsets.only(
                                  top: 4.0,
                                  bottom: 6.0,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int i = 0;
                                        i < widget.items.length;
                                        i++)
                                      _buildFoldRow(
                                        index: i,
                                        total: widget.items.length,
                                        progress: progress,
                                        item: widget.items[i],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoldRow({
    required int index,
    required int total,
    required double progress,
    required DropdownMenuItem<T> item,
  }) {
    final safeTotal = math.max(1, total);
    final staggerIdx = _openUpward ? (safeTotal - 1 - index) : index;
    final start = (staggerIdx / safeTotal) * 0.45;
    final end = math.min(1.0, start + 0.42);
    final span = math.max(0.01, end - start);
    final rowT = ((progress - start) / span).clamp(0.0, 1.0);
    final rowEase = Curves.easeOutCubic.transform(rowT);

    // 3D origami paper fold angle: unfolds downward (-pi/2 -> 0) or upward (+pi/2 -> 0)
    final foldAngle =
        (1.0 - rowEase) * (_openUpward ? (math.pi / 2) : (-math.pi / 2));
    final shadowOpacity = (1.0 - rowEase) * 0.45;
    final isSelected = item.value == widget.value;

    return Transform(
      alignment: _openUpward ? Alignment.bottomCenter : Alignment.topCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateX(foldAngle),
      child: Opacity(
        opacity: (rowT * 1.4).clamp(0.0, 1.0),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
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
                onTap: item.enabled
                    ? () {
                        widget.onChanged?.call(item.value);
                        _close();
                      }
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      // Left rounded square chip matching FoldDownMenu
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textMuted.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DefaultTextStyle(
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.92),
                            fontSize: context.rFont(12.5, min: 11.5, max: 14),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: item.child,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Right indicator pill bar matching FoldDownMenu
                      Container(
                        width: 14,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.9)
                              : const Color(0xFF4B5263),
                          borderRadius: BorderRadius.circular(2),
                        ),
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
                          begin: _openUpward
                              ? Alignment.bottomCenter
                              : Alignment.topCenter,
                          end: _openUpward
                              ? Alignment.topCenter
                              : Alignment.bottomCenter,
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
