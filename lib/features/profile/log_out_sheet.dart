import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import '../auth/sign_in_screen.dart';
import 'profile_widgets.dart';

/// P6 · Log out confirmation (card sheet). Confirm ends the shift and
/// returns to Sign in with the whole stack cleared.
Future<void> showLogOutSheet(BuildContext context) async {
  final nav = Navigator.of(context, rootNavigator: true);
  // Figma P6: checked by default.
  var trusted = true;
  final onShift = DriverStore.instance.shift != ShiftState.off;
  final ok = await showCardSheet<bool>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: IconTile(Icons.logout_rounded, size: 64, iconSize: 28, radius: 32)),
        const SizedBox(height: 14),
        T('Log out of Red Ant?', textAlign: TextAlign.center, style: AppText.h3.copyWith(fontWeight: FontWeight.w800, fontSize: 20)),
        const SizedBox(height: 14),
        if (onShift) ...[
          const InfoAlert(
            'You’re on shift. Logging out ends your shift and stops new order requests. Today’s earnings are saved.',
            tone: AlertTone.warning,
          ),
          const SizedBox(height: 12),
        ],
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => trusted = !trusted),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(value: trusted, onChanged: (v) => setState(() => trusted = v ?? false)),
              ),
              const SizedBox(width: 8),
              Flexible(child: T('Keep this device trusted for faster sign-in', style: AppText.body.copyWith(color: AppColors.textBody))),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        AppButton(label: onShift ? 'End shift & log out' : 'Log out', onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    ),
  );
  if (ok != true) return;
  AppSettings.instance.deviceTrusted = trusted;
  AppSettings.instance.touch();
  DriverStore.instance.endShift();
  AppSettings.instance.forgetSession();
  LoadingGate.reset(); // next sign-in loads the screens again
  nav.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const SignInScreen()), (_) => false);
}
