import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Inherited scope indicating a mobile form is currently presented inside
/// [showDesktopMobileFormPopup] on Desktop.
class DesktopMobileFormPopupScope extends InheritedWidget {
  final bool isPopup;

  const DesktopMobileFormPopupScope({
    super.key,
    required this.isPopup,
    required super.child,
  });

  static bool isPopupContext(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopMobileFormPopupScope>()
            ?.isPopup ??
        false;
  }

  @override
  bool updateShouldNotify(DesktopMobileFormPopupScope oldWidget) =>
      isPopup != oldWidget.isPopup;
}

/// Standardized top-right `[✕]` close button used when a mobile form is
/// displayed inside a Desktop pop-up dialog.
class DesktopPopupCloseButton extends StatelessWidget {
  final VoidCallback? onClose;

  const DesktopPopupCloseButton({super.key, this.onClose});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onClose ??
            () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).maybePop();
            },
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.close_rounded,
            color: AppColors.textMuted,
            size: 16,
          ),
        ),
      ),
    );
  }
}

/// Displays a mobile form page or widget inside a centered Desktop pop-up dialog.
///
/// Wraps [child] in a constrained [MediaQuery] sized to mobile dimensions ([width])
/// so [ResponsiveContext] (`isMobile`, `isDesktop`, `rFont`, `rSpacing`, `rIcon`)
/// and [SafeArea] behave identically to a mobile viewport without altering any
/// mobile-only source code.
Future<T?> showDesktopMobileFormPopup<T>(
  BuildContext context, {
  required Widget child,
  double width = 500.0,
  double? height = 620.0,
  double maxHeightFactor = 0.88,
}) {
  final screenSize = MediaQuery.sizeOf(context);
  final double dialogWidth = width.clamp(320.0, screenSize.width - 48.0);
  final double dialogMaxHeight =
      (screenSize.height * maxHeightFactor).clamp(440.0, 860.0);
  final double? dialogHeight = height?.clamp(440.0, dialogMaxHeight);
  final double effectiveMediaHeight = dialogHeight ?? dialogMaxHeight;

  return showDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (dialogContext) {
      final parentMedia = MediaQuery.of(dialogContext);
      return PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: Container(
            width: dialogWidth,
            height: dialogHeight,
            constraints: dialogHeight == null
                ? BoxConstraints(maxHeight: dialogMaxHeight)
                : null,
            decoration: BoxDecoration(
              color: AppColors.bgPrimary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.borderSubtle, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 36,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: DesktopMobileFormPopupScope(
                isPopup: true,
                child: MediaQuery(
                  data: parentMedia.copyWith(
                    size: Size(dialogWidth, effectiveMediaHeight),
                    padding: EdgeInsets.zero,
                    viewPadding: EdgeInsets.zero,
                  ),
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(dialogContext).copyWith(
                      scrollbars: false,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
