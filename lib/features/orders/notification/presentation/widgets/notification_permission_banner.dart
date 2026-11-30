import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whats_order/core/localization/app_localizations.dart';
import 'package:whats_order/features/orders/notification/presentation/bloc/notification_permission_cubit.dart';

/// Floating warning shown while notifications are disabled; empty otherwise.
/// Tapping it opens the app settings; the close button hides it until the app
/// is opened again.
class NotificationPermissionBanner extends StatelessWidget {
  const NotificationPermissionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationPermissionCubit, bool>(
      builder: (context, disabled) {
        if (!disabled) return const SizedBox.shrink();

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final background = isDark
            ? const Color(0xFF332910)
            : const Color(0xFFFFF8E6);
        final border = isDark
            ? const Color(0xFF6B5520)
            : const Color(0xFFF5DFA6);
        final accent = isDark
            ? const Color(0xFFFFCF66)
            : const Color(0xFF8A5600);
        final text = isDark ? const Color(0xFFF3EBDA) : const Color(0xFF4A3A14);
        final radius = BorderRadius.circular(14);

        // Capped so a floating card cannot grow to cover the whole screen.
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Material(
              color: background,
              // Lifts it off the content it floats over.
              elevation: 6,
              shadowColor: Colors.black.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: border),
              ),
              child: Stack(
                children: [
                  Semantics(
                    button: true,
                    child: InkWell(
                      borderRadius: radius,
                      onTap: context
                          .read<NotificationPermissionCubit>()
                          .openSettings,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_off_outlined,
                                color: accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    // Clear of the close button.
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 28,
                                    ),
                                    child: Text(
                                      context.tr(
                                        'notifications_disabled_title',
                                      ),
                                      style: TextStyle(
                                        color: text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    context.tr(
                                      'notifications_disabled_message',
                                    ),
                                    style: TextStyle(
                                      color: text,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.tr('enable_notifications'),
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      decoration: TextDecoration.underline,
                                      decorationColor: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: IconButton(
                      onPressed: context
                          .read<NotificationPermissionCubit>()
                          .dismiss,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close_rounded, color: text, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
