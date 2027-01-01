import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/swipe_hint_service.dart';
import '../theme/app_colors.dart';
import '../utils/responsive_context.dart';

/// Wraps a task card with silky 60 FPS left-swipe [RevealActions] (`Edit` +
/// `Done`/`Reopen`), an [InlineUndo] strip matching `reference_swipe_actions.dart`,
/// and an optional [PeekHint] animation for users who have not discovered swipe yet.
class TaskSwipeRevealAction extends StatefulWidget {
  final Widget child;
  final String taskTitle;
  final bool enabled;
  final bool isCompleted;
  final bool isActionLocked;
  final bool enablePeekHint;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onEdit;
  final VoidCallback? onDone;
  final VoidCallback? onLockedAttempt;
  final String? editLabel;
  final IconData? editIcon;
  final Color? editBackgroundColor;
  final Color? editForegroundColor;
  final String? doneLabel;
  final IconData? doneIcon;
  final Color? doneBackgroundColor;
  final Color? doneForegroundColor;
  final bool immediateDoneAction;
  final double borderRadius;

  const TaskSwipeRevealAction({
    super.key,
    required this.child,
    required this.taskTitle,
    this.enabled = true,
    this.isCompleted = false,
    this.isActionLocked = false,
    this.enablePeekHint = false,
    this.margin = EdgeInsets.zero,
    this.onEdit,
    this.onDone,
    this.onLockedAttempt,
    this.editLabel,
    this.editIcon,
    this.editBackgroundColor,
    this.editForegroundColor,
    this.doneLabel,
    this.doneIcon,
    this.doneBackgroundColor,
    this.doneForegroundColor,
    this.immediateDoneAction = false,
    this.borderRadius = 16.0,
  });

  @override
  State<TaskSwipeRevealAction> createState() => _TaskSwipeRevealActionState();
}

enum _UndoStage { none, active, restoring, collapsing }

class _TaskSwipeRevealActionState extends State<TaskSwipeRevealAction>
    with TickerProviderStateMixin {
  /// Ensures only one swiped card remains open at a time across any list.
  static final ValueNotifier<Object?> _activeOpenToken = ValueNotifier(null);

  static const Duration _undoDuration = Duration(milliseconds: 3500);
  static const Duration _undoMorphDuration = Duration(milliseconds: 450);
  static const Duration _undoRestoreDuration = Duration(milliseconds: 380);
  static const double _cardUnderlap = 18.0;
  static const double _undoStripHeight = 52.0;
  static const Color _undoAccentCyan = Color(0xFF32C9F4);

  final Object _token = Object();
  final GlobalKey _childBoxKey = GlobalKey();

  /// Drives horizontal card translation without rebuilding [widget.child].
  final ValueNotifier<double> _offsetNotifier = ValueNotifier<double>(0.0);

  late final AnimationController _slideController;
  AnimationController? _undoTransitionController;
  AnimationController? _undoClockController;
  AnimationController? _collapseController;

  double _slideStart = 0.0;
  double _slideEnd = 0.0;
  Curve _slideCurve = Curves.easeOutCubic;

  double _exitStartOffset = -144.0;
  double _capturedCardHeight = 84.0;
  double _capturedCardWidth = 340.0;

  bool _trayVisible = false;
  bool _isOpen = false;
  _UndoStage _undoStage = _UndoStage.none;
  bool _committedUndo = false;
  bool _peekScheduled = false;

  Timer? _undoTimer;
  final List<Timer> _peekTimers = [];

  bool get _hasEditAction => widget.onEdit != null;
  bool get _hasDoneAction =>
      widget.onDone != null || widget.onLockedAttempt != null;
  bool get _inUndoFlow => _undoStage != _UndoStage.none;

  double _buttonWidth(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    return screenW <= 360.0 ? 64.0 : 72.0;
  }

  double _maxRevealExtent(BuildContext context) {
    final btnW = _buttonWidth(context);
    final count = (_hasEditAction ? 1 : 0) + (_hasDoneAction ? 1 : 0);
    return count == 0 ? 0.0 : count * btnW;
  }

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(vsync: this)
      ..addListener(_handleSlideTick);
    _activeOpenToken.addListener(_handleExternalOpenChange);
    _schedulePeekHintIfEligible();
  }

  void _ensureUndoControllers() {
    _undoTransitionController ??= AnimationController(
      vsync: this,
      duration: _undoMorphDuration,
    )..addStatusListener(_handleUndoTransitionStatus);
    _undoClockController ??= AnimationController(
      vsync: this,
      duration: _undoDuration - _undoMorphDuration,
    );
    _collapseController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant TaskSwipeRevealAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enablePeekHint && !oldWidget.enablePeekHint) {
      _schedulePeekHintIfEligible();
    }
    if (!widget.enabled && _isOpen) {
      _closeActions(immediate: true);
    }
  }

  @override
  void dispose() {
    _cancelPeekTimers();
    _activeOpenToken.removeListener(_handleExternalOpenChange);
    if (_activeOpenToken.value == _token) {
      _activeOpenToken.value = null;
    }
    _undoTimer?.cancel();
    // Commit pending Done safely after tree teardown if user navigates away.
    if ((_undoStage == _UndoStage.active ||
            _undoStage == _UndoStage.collapsing) &&
        !_committedUndo) {
      _committedUndo = true;
      final commit = widget.onDone;
      if (commit != null) {
        Future.microtask(commit);
      }
    }
    _offsetNotifier.dispose();
    _slideController.dispose();
    _undoTransitionController?.dispose();
    _undoClockController?.dispose();
    _collapseController?.dispose();
    super.dispose();
  }

  void _setOffset(double next) {
    _offsetNotifier.value = next;
    final shouldShowTray = next < -0.5;
    if (shouldShowTray != _trayVisible && mounted) {
      setState(() => _trayVisible = shouldShowTray);
    }
  }

  void _handleSlideTick() {
    if (!mounted) return;
    final t = _slideCurve.transform(_slideController.value);
    _setOffset(_slideStart + (_slideEnd - _slideStart) * t);
  }

  void _handleUndoTransitionStatus(AnimationStatus status) {
    if (!mounted) return;
    if (_undoStage == _UndoStage.active &&
        status == AnimationStatus.completed) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _undoClockController?.forward(from: 0.0);
      }
    } else if (_undoStage == _UndoStage.restoring &&
        status == AnimationStatus.dismissed) {
      setState(() {
        _undoStage = _UndoStage.none;
        _committedUndo = false;
        _isOpen = false;
        _trayVisible = false;
      });
      _offsetNotifier.value = 0.0;
    }
  }

  void _handleExternalOpenChange() {
    if (!mounted) return;
    if (_activeOpenToken.value != _token &&
        (_isOpen || _offsetNotifier.value < -0.5)) {
      _closeActions();
    }
  }

  void _schedulePeekHintIfEligible() {
    if (_peekScheduled || !widget.enabled || !widget.enablePeekHint) return;
    _peekScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.enabled || !widget.enablePeekHint) return;
      if (MediaQuery.disableAnimationsOf(context)) return;
      if (!SwipeHintService.instance.shouldShowPeekHint()) return;

      unawaited(SwipeHintService.instance.markPeekHintShownThisSession());
      _runPeekSequence();
    });
  }

  void _runPeekSequence() {
    _cancelPeekTimers();
    void later(int ms, VoidCallback fn) {
      _peekTimers.add(Timer(Duration(milliseconds: ms), () {
        if (!mounted || _inUndoFlow || _isOpen) return;
        fn();
      }));
    }

    later(450, () => _animateOffsetTo(-40.0, const Duration(milliseconds: 220)));
    later(
      720,
      () => _animateOffsetTo(
        0.0,
        const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
    later(1220, () => _animateOffsetTo(-32.0, const Duration(milliseconds: 200)));
    later(
      1480,
      () => _animateOffsetTo(
        0.0,
        const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _cancelPeekTimers() {
    for (final timer in _peekTimers) {
      timer.cancel();
    }
    _peekTimers.clear();
  }

  void _animateOffsetTo(
    double target,
    Duration duration, {
    Curve curve = Curves.easeOutCubic,
  }) {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _slideController.stop();
      _setOffset(target);
      return;
    }
    _slideController.stop();
    _slideStart = _offsetNotifier.value;
    _slideEnd = target;
    _slideCurve = curve;
    _slideController.duration = duration;
    _slideController.forward(from: 0.0);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    if (!widget.enabled || _inUndoFlow) return;
    _cancelPeekTimers();
    _slideController.stop();
    _activeOpenToken.value = _token;
    unawaited(SwipeHintService.instance.markSwipeUsed());
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!widget.enabled || _inUndoFlow) return;
    final maxExtent = _maxRevealExtent(context);
    if (maxExtent <= 0) return;
    _setOffset((_offsetNotifier.value + details.delta.dx).clamp(-maxExtent, 0.0));
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (!widget.enabled || _inUndoFlow) return;
    final maxExtent = _maxRevealExtent(context);
    final velocity = details.primaryVelocity ?? 0.0;
    final current = _offsetNotifier.value;
    final shouldOpen = velocity < -240 ||
        (velocity <= 240 && current <= -maxExtent * 0.4);
    if (shouldOpen && maxExtent > 0) {
      _openActions();
    } else {
      _closeActions();
    }
  }

  void _openActions() {
    final maxExtent = _maxRevealExtent(context);
    _activeOpenToken.value = _token;
    if (!_isOpen) {
      setState(() => _isOpen = true);
    }
    _animateOffsetTo(-maxExtent, const Duration(milliseconds: 220));
  }

  void _closeActions({bool immediate = false}) {
    if (_activeOpenToken.value == _token) {
      _activeOpenToken.value = null;
    }
    if (mounted && _isOpen) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
    if (immediate) {
      _slideController.stop();
      _setOffset(0.0);
    } else {
      _animateOffsetTo(0.0, const Duration(milliseconds: 240));
    }
  }

  void _handleEditTap() {
    HapticFeedback.selectionClick();
    _closeActions();
    widget.onEdit?.call();
  }

  void _handleDoneOrReopenTap() {
    if (widget.isActionLocked) {
      _closeActions();
      widget.onLockedAttempt?.call();
      return;
    }

    if (widget.isCompleted || widget.immediateDoneAction) {
      HapticFeedback.lightImpact();
      _closeActions();
      widget.onDone?.call();
      return;
    }

    // Measure current card bounds so height & slide-out animate seamlessly.
    final renderBox =
        _childBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      final marginBottom = widget.margin.resolve(Directionality.of(context)).bottom;
      _capturedCardHeight =
          (renderBox.size.height - marginBottom).clamp(_undoStripHeight, 480.0);
      _capturedCardWidth = renderBox.size.width.clamp(220.0, 1200.0);
    }
    _exitStartOffset = _offsetNotifier.value;

    HapticFeedback.lightImpact();
    _slideController.stop();
    if (_activeOpenToken.value == _token) {
      _activeOpenToken.value = null;
    }
    _undoTimer?.cancel();
    _ensureUndoControllers();
    _collapseController!.value = 1.0;
    _undoClockController!.value = 0.0;

    setState(() {
      _isOpen = false;
      _undoStage = _UndoStage.active;
      _committedUndo = false;
    });

    if (MediaQuery.disableAnimationsOf(context)) {
      _undoTransitionController!.value = 1.0;
    } else {
      _undoTransitionController!.duration = _undoMorphDuration;
      _undoTransitionController!.forward(from: 0.0);
    }
    _undoTimer = Timer(_undoDuration, _beginCollapseAndCommit);
  }

  Future<void> _beginCollapseAndCommit() async {
    if (!mounted || _undoStage != _UndoStage.active || _committedUndo) return;
    _undoTimer?.cancel();
    _undoClockController?.stop();
    setState(() => _undoStage = _UndoStage.collapsing);

    if (!MediaQuery.disableAnimationsOf(context) && _collapseController != null) {
      await _collapseController!.reverse(from: 1.0);
    }
    if (!mounted || _committedUndo) return;

    _committedUndo = true;
    setState(() {
      _undoStage = _UndoStage.none;
      _trayVisible = false;
    });
    _offsetNotifier.value = 0.0;
    widget.onDone?.call();
  }

  void _cancelPendingDone() {
    if (_undoStage != _UndoStage.active) return;
    HapticFeedback.selectionClick();
    _undoTimer?.cancel();
    _undoClockController?.stop();

    if (MediaQuery.disableAnimationsOf(context) ||
        _undoTransitionController == null) {
      setState(() {
        _undoStage = _UndoStage.none;
        _committedUndo = false;
        _trayVisible = false;
      });
      _offsetNotifier.value = 0.0;
      return;
    }

    setState(() {
      _undoStage = _UndoStage.restoring;
      _committedUndo = false;
    });
    _undoTransitionController!.duration = _undoRestoreDuration;
    _undoTransitionController!.reverse(
      from: _undoTransitionController!.value.clamp(0.01, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || (!_hasEditAction && !_hasDoneAction)) {
      return widget.child;
    }

    if (_inUndoFlow) {
      return RepaintBoundary(
        child: _buildMorphingUndoTransition(context),
      );
    }

    final btnWidth = _buttonWidth(context);
    final colors = _resolveActionColors();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onTap: _isOpen ? _closeActions : null,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          if (_trayVisible)
            Positioned.fill(
              child: _buildRevealTray(context, btnWidth, colors),
            ),
          ValueListenableBuilder<double>(
            valueListenable: _offsetNotifier,
            child: RepaintBoundary(
              key: _childBoxKey,
              child: widget.child,
            ),
            builder: (context, offsetX, cachedChild) {
              return Transform.translate(
                offset: Offset(offsetX, 0.0),
                child: IgnorePointer(
                  ignoring: _isOpen,
                  child: cachedChild,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  _ActionColors _resolveActionColors() {
    const baseTraySurface = Color(0xFF232833);
    final editBg = widget.editBackgroundColor ??
        Color.alphaBlend(
          const Color(0xFF5B93FF).withValues(alpha: 0.16),
          baseTraySurface,
        );
    final editFg = widget.editForegroundColor ?? const Color(0xFF70A5FF);

    final doneBg = widget.doneBackgroundColor ??
        (widget.isCompleted
            ? Color.alphaBlend(
                const Color(0xFF5B93FF).withValues(alpha: 0.18),
                baseTraySurface,
              )
            : Color.alphaBlend(
                const Color(0xFF22C55E).withValues(alpha: 0.18),
                baseTraySurface,
              ));
    final doneFg = widget.doneForegroundColor ??
        (widget.isCompleted
            ? const Color(0xFF60A5FA)
            : const Color(0xFF22C55E));

    return _ActionColors(
      editBg: editBg,
      editFg: editFg,
      doneBg: doneBg,
      doneFg: doneFg,
    );
  }

  Widget _buildRevealTray(
    BuildContext context,
    double btnWidth,
    _ActionColors colors,
  ) {
    return Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: _hasEditAction ? colors.editBg : colors.doneBg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: AppColors.borderSubtle.withValues(alpha: 0.65),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasEditAction)
              _SwipeRevealButton(
                key: const ValueKey('swipe_reveal_edit_btn'),
                width: btnWidth + _cardUnderlap,
                leftUnderlapPadding: _cardUnderlap,
                backgroundColor: colors.editBg,
                foregroundColor: colors.editFg,
                icon: widget.editIcon ?? Icons.edit_rounded,
                label: widget.editLabel ?? 'Edit',
                onTap: _handleEditTap,
              ),
            if (_hasEditAction && _hasDoneAction)
              Container(
                width: 1,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            if (_hasDoneAction)
              _SwipeRevealButton(
                key: ValueKey(
                  widget.isCompleted
                      ? 'swipe_reveal_reopen_btn'
                      : 'swipe_reveal_done_btn',
                ),
                width: _hasEditAction ? btnWidth : btnWidth + _cardUnderlap,
                leftUnderlapPadding: _hasEditAction ? 0.0 : _cardUnderlap,
                backgroundColor: colors.doneBg,
                foregroundColor: colors.doneFg,
                icon: widget.doneIcon ??
                    (widget.isCompleted
                        ? Icons.refresh_rounded
                        : Icons.check_circle_rounded),
                label: widget.doneLabel ??
                    (widget.isCompleted ? 'Reopen' : 'Done'),
                onTap: _handleDoneOrReopenTap,
              ),
          ],
        ),
      ),
    );
  }

  /// Replicates `ReferenceSwipeActions` (`SwipeMotion.undo`) frame-by-frame:
  /// 1. Card slides out left while soft Done tint stays behind it.
  /// 2. Container smoothly shrinks to the compact Undo bar as it fades in.
  /// 3. Bottom cyan progress line counts down; tapping Undo expands & slides card back.
  Widget _buildMorphingUndoTransition(BuildContext context) {
    _ensureUndoControllers();
    final transitionCtrl = _undoTransitionController!;
    final collapseCtrl = _collapseController!;
    final colors = _resolveActionColors();
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final cachedCard = RepaintBoundary(child: widget.child);
    final cachedStrip = RepaintBoundary(
      child: _buildInlineUndoStripContent(
        context,
        disableMotion: disableMotion,
      ),
    );

    return SizeTransition(
      sizeFactor: CurvedAnimation(
        parent: collapseCtrl,
        curve: Curves.easeInOutCubic,
      ),
      alignment: Alignment.topCenter,
      child: AnimatedBuilder(
        animation: transitionCtrl,
        child: cachedCard,
        builder: (context, cardChild) {
          final rawT = transitionCtrl.value.clamp(0.0, 1.0);
          final isRestoring = _undoStage == _UndoStage.restoring;

          // Entering: 0..0.55 card exits left, 0.50..1.0 strip reveals & height shrinks.
          // Restoring: 1.0..0.0 strip fades quickly, height expands & card slides back to 0.
          final double cardOffsetX;
          final double cardOpacity;
          final double stripOpacity;
          final double heightT;

          if (isRestoring) {
            final restoreEase = Curves.easeOutCubic.transform(1.0 - rawT);
            cardOffsetX = -_capturedCardWidth * (1.0 - restoreEase);
            cardOpacity = restoreEase.clamp(0.0, 1.0);
            stripOpacity = (rawT * 2.0 - 1.0).clamp(0.0, 1.0);
            heightT = Curves.easeInOutCubic.transform(rawT);
          } else {
            final exitPhase = Curves.easeInOutCubic.transform(
              (rawT / 0.55).clamp(0.0, 1.0),
            );
            final revealPhase = Curves.easeOutCubic.transform(
              ((rawT - 0.50) / 0.50).clamp(0.0, 1.0),
            );
            cardOffsetX = _exitStartOffset +
                (-_capturedCardWidth - _exitStartOffset) * exitPhase;
            cardOpacity = (1.0 - exitPhase * 0.35).clamp(0.0, 1.0);
            stripOpacity = revealPhase;
            heightT = revealPhase;
          }

          final currentHeight = _capturedCardHeight +
              (_undoStripHeight - _capturedCardHeight) * heightT;
          final showCard = isRestoring ? cardOpacity > 0.01 : rawT < 0.99;

          return Padding(
            padding: widget.margin,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: double.infinity,
                height: currentHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Soft Done backdrop visible while the card slides out.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.doneBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    // Compact InlineUndo strip fading in smoothly.
                    FadeTransition(
                      opacity: AlwaysStoppedAnimation<double>(stripOpacity),
                      child: cachedStrip,
                    ),
                    // Exiting / restoring foreground card sliding left.
                    if (showCard)
                      IgnorePointer(
                        child: OverflowBox(
                          minWidth: 0,
                          maxWidth: double.infinity,
                          minHeight: 0,
                          maxHeight: double.infinity,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: _capturedCardWidth,
                            child: Transform.translate(
                              offset: Offset(cardOffsetX, 0.0),
                              child: FadeTransition(
                                opacity:
                                    AlwaysStoppedAnimation<double>(cardOpacity),
                                child: cardChild,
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
        },
      ),
    );
  }

  Widget _buildInlineUndoStripContent(
    BuildContext context, {
    required bool disableMotion,
  }) {
    return Container(
      key: const ValueKey('swipe_inline_undo_bar'),
      width: double.infinity,
      height: _undoStripHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF252936),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.borderSubtle.withValues(alpha: 0.8),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: context.rSpacing(16),
                right: context.rSpacing(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Task marked done',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFFC6BDD8),
                        fontSize: context.rFont(13, min: 11.5, max: 14.5),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 56, minHeight: 48),
                    child: InkWell(
                      key: const ValueKey('swipe_inline_undo_btn'),
                      onTap: _cancelPendingDone,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.rSpacing(12),
                        ),
                        child: Center(
                          child: Text(
                            'Undo',
                            style: TextStyle(
                              color: _undoAccentCyan,
                              fontSize: context.rFont(13.5, min: 12, max: 15),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!disableMotion && _undoClockController != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.rSpacing(12),
                0,
                context.rSpacing(12),
                6,
              ),
              child: AnimatedBuilder(
                animation: _undoClockController!,
                child: Container(
                  width: double.infinity,
                  height: 2.0,
                  decoration: BoxDecoration(
                    color: _undoAccentCyan,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                builder: (context, barChild) {
                  final remaining =
                      (1.0 - _undoClockController!.value).clamp(0.0, 1.0);
                  return Transform.scale(
                    scaleX: remaining,
                    alignment: Alignment.centerLeft,
                    child: barChild,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionColors {
  final Color editBg;
  final Color editFg;
  final Color doneBg;
  final Color doneFg;

  const _ActionColors({
    required this.editBg,
    required this.editFg,
    required this.doneBg,
    required this.doneFg,
  });
}

class _SwipeRevealButton extends StatelessWidget {
  final double width;
  final double leftUnderlapPadding;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SwipeRevealButton({
    super.key,
    required this.width,
    this.leftUnderlapPadding = 0.0,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Material(
          color: backgroundColor,
          child: InkWell(
            onTap: onTap,
            splashColor: foregroundColor.withValues(alpha: 0.16),
            highlightColor: foregroundColor.withValues(alpha: 0.08),
            child: Padding(
              padding: EdgeInsets.only(left: leftUnderlapPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: foregroundColor,
                    size: context.rIcon(20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foregroundColor,
                      fontSize: context.rFont(11.5, min: 10, max: 12.5),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
