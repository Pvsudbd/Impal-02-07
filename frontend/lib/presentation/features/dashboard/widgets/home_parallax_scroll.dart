import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Mobile scroll container with a layered parallax depth effect:
/// the top greeting & overview/schedule block glides upward at ~0.45x speed
/// (with subtle scale depth) while the foreground sheet scrolls at normal 1.0x
/// speed cleanly in front of it.
class HomeParallaxScroll extends StatefulWidget {
  final Widget header;
  final Widget scheduleSection;
  final Widget ongoingSection;
  final List<Widget>? ongoingSlivers;
  final Key? scrollViewKey;
  final Key parallaxLayerKey;
  final Key foregroundSheetKey;
  final EdgeInsetsGeometry foregroundPadding;
  final ScrollPhysics physics;
  final ScrollController? controller;

  const HomeParallaxScroll({
    super.key,
    required this.header,
    required this.scheduleSection,
    this.ongoingSection = const SizedBox.shrink(),
    this.ongoingSlivers,
    this.scrollViewKey,
    this.parallaxLayerKey = const ValueKey('home_schedule_parallax_layer'),
    this.foregroundSheetKey = const ValueKey('home_ongoing_foreground_sheet'),
    this.foregroundPadding = const EdgeInsets.fromLTRB(20, 12, 20, 116),
    this.physics = const AlwaysScrollableScrollPhysics(),
    this.controller,
  });

  @override
  State<HomeParallaxScroll> createState() => _HomeParallaxScrollState();
}

class _HomeParallaxScrollState extends State<HomeParallaxScroll> {
  ScrollController? _internalController;

  ScrollController get _scrollController =>
      widget.controller ?? (_internalController ??= ScrollController());

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  double _positiveOffset(bool reduceMotion) {
    if (reduceMotion || !_scrollController.hasClients) return 0.0;
    final raw = _scrollController.offset;
    if (raw <= 0.0) return 0.0;
    return raw > 400.0 ? 400.0 : raw;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return CustomScrollView(
      key: widget.scrollViewKey,
      controller: _scrollController,
      paintOrder: SliverPaintOrder.lastIsTop,
      physics: widget.physics,
      slivers: [
        SliverToBoxAdapter(
          child: AnimatedBuilder(
            animation: _scrollController,
            child: RepaintBoundary(
              child: Padding(
                // 4px bottom + 12px sheet top padding = 16px exact resting gap.
                // Horizontal 20dp padding is applied on header only so the
                // schedule carousel can span full-bleed across screen edges.
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: widget.header,
                    ),
                    const SizedBox(height: 16),
                    widget.scheduleSection,
                  ],
                ),
              ),
            ),
            builder: (context, child) {
              final offset = _positiveOffset(reduceMotion);
              // Compensate +0.55x downward so net upward scroll speed is 0.45x
              final parallaxY = offset * 0.55;
              final depthProgress = (offset / 240.0).clamp(0.0, 1.0);
              final scale = 1.0 - (0.035 * depthProgress);

              final matrix = Matrix4.translationValues(0.0, parallaxY, 0.0)
                ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));

              return Transform(
                key: widget.parallaxLayerKey,
                transform: matrix,
                alignment: Alignment.bottomCenter,
                child: child,
              );
            },
          ),
        ),
        if (widget.ongoingSlivers != null)
          DecoratedSliver(
            key: widget.foregroundSheetKey,
            decoration: const BoxDecoration(
              color: AppColors.bgPrimary,
            ),
            sliver: SliverPadding(
              padding: widget.foregroundPadding,
              sliver: SliverMainAxisGroup(
                slivers: widget.ongoingSlivers!,
              ),
            ),
          )
        else
          SliverToBoxAdapter(
            child: Container(
              key: widget.foregroundSheetKey,
              padding: widget.foregroundPadding,
              decoration: const BoxDecoration(
                color: AppColors.bgPrimary,
              ),
              child: widget.ongoingSection,
            ),
          ),
      ],
    );
  }
}
