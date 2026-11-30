import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Mobile Home scroll container with a layered parallax depth effect:
/// the top greeting & Today's schedule block glides upward at ~0.45x speed
/// (with subtle scale/fade depth) while the Ongoing Task sheet scrolls at
/// normal 1.0x speed cleanly over it.
class HomeParallaxScroll extends StatefulWidget {
  final Widget header;
  final Widget scheduleSection;
  final Widget ongoingSection;
  final Key? scrollViewKey;

  const HomeParallaxScroll({
    super.key,
    required this.header,
    required this.scheduleSection,
    required this.ongoingSection,
    this.scrollViewKey,
  });

  @override
  State<HomeParallaxScroll> createState() => _HomeParallaxScrollState();
}

class _HomeParallaxScrollState extends State<HomeParallaxScroll> {
  late final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  double _positiveOffset(bool reduceMotion) {
    if (reduceMotion || !_scrollController.hasClients) return 0.0;
    final raw = _scrollController.offset;
    return raw > 0.0 ? raw : 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return CustomScrollView(
      key: widget.scrollViewKey,
      controller: _scrollController,
      paintOrder: SliverPaintOrder.lastIsTop,
      physics: const AlwaysScrollableScrollPhysics(),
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

              return Transform.translate(
                key: const ValueKey('home_schedule_parallax_layer'),
                offset: Offset(0, parallaxY),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: AnimatedBuilder(
            animation: _scrollController,
            child: widget.ongoingSection,
            builder: (context, child) {
              final offset = _positiveOffset(reduceMotion);
              final sheetProgress = (offset / 28.0).clamp(0.0, 1.0);
              final radius = 22.0 * sheetProgress;

              return Container(
                key: const ValueKey('home_ongoing_foreground_sheet'),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                decoration: BoxDecoration(
                  color: Color.lerp(
                    AppColors.bgPrimary,
                    const Color(0xFF2C323E),
                    sheetProgress,
                  )!,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(radius),
                  ),
                  boxShadow: sheetProgress > 0
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.45 * sheetProgress,
                            ),
                            offset: const Offset(0, -10),
                            blurRadius: 20,
                          ),
                        ]
                      : null,
                ),
                child: child,
              );
            },
          ),
        ),
      ],
    );
  }
}
