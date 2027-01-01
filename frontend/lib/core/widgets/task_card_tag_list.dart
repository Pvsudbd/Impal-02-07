import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'task_accordion_reveal.dart';

/// Displays up to [maxVisible] task tags in a single horizontal row on mobile
/// task cards, appending a `+N` overflow badge on the same row when more tags exist.
///
/// Tapping `+N` (or expanding the parent card via [isExpanded]) reveals all tags.
class TaskCardTagList extends StatefulWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int maxVisible;
  final bool isExpanded;
  final bool isMuted;
  final double badgeFontSize;
  final EdgeInsetsGeometry badgePadding;

  const TaskCardTagList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.maxVisible = 2,
    this.isExpanded = false,
    this.isMuted = false,
    this.badgeFontSize = 10.5,
    this.badgePadding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
  });

  @override
  State<TaskCardTagList> createState() => _TaskCardTagListState();
}

class _TaskCardTagListState extends State<TaskCardTagList> {
  bool _showAllInline = false;

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount <= 0) return const SizedBox.shrink();

    final hasOverflow = widget.itemCount > widget.maxVisible;
    final showAll = widget.isExpanded || _showAllInline || !hasOverflow;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Widget wrapWithSmoothResize(Widget content) {
      return AnimatedSize(
        duration: reduceMotion
            ? Duration.zero
            : OneAtATimeAccordionMixin.glideDuration,
        curve: OneAtATimeAccordionMixin.smoothGlide,
        alignment: Alignment.topLeft,
        clipBehavior: Clip.hardEdge,
        child: content,
      );
    }

    if (showAll) {
      return wrapWithSmoothResize(
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (int i = 0; i < widget.itemCount; i++)
              widget.itemBuilder(context, i),
          ],
        ),
      );
    }

    final remaining = widget.itemCount - widget.maxVisible;
    final overflowBadge = Semantics(
      button: true,
      label: 'Show $remaining more tags',
      child: GestureDetector(
        key: const ValueKey('task_tags_overflow_badge'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showAllInline = true),
        child: Container(
          padding: widget.badgePadding,
          decoration: BoxDecoration(
            color: widget.isMuted
                ? const Color(0xFF2B303C)
                : const Color(0xFF434A59),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.isMuted
                  ? const Color(0xFF383E4C)
                  : AppColors.borderSubtle,
              width: 0.8,
            ),
          ),
          child: Text(
            '+$remaining',
            style: TextStyle(
              color: widget.isMuted
                  ? const Color(0xFF7E8696)
                  : AppColors.textBody,
              fontSize: widget.badgeFontSize,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );

    return wrapWithSmoothResize(
      LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < widget.maxVisible; i++) ...[
                  widget.itemBuilder(context, i),
                  const SizedBox(width: 6),
                ],
                overflowBadge,
              ],
            );
          }

          final firstCap = math.max(56.0, constraints.maxWidth * 0.42);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < widget.maxVisible; i++) ...[
                if (i == widget.maxVisible - 1)
                  Flexible(
                    fit: FlexFit.loose,
                    child: widget.itemBuilder(context, i),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: firstCap),
                    child: widget.itemBuilder(context, i),
                  ),
                const SizedBox(width: 6),
              ],
              overflowBadge,
            ],
          );
        },
      ),
    );
  }
}
