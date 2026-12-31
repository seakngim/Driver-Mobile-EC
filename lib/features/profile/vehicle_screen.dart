import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P2 · Vehicle information.
class VehicleScreen extends StatelessWidget {
  const VehicleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ProfileState.instance,
      builder: (context, _) {
        final p = ProfileState.instance;
        final v = p.vehicle;
        final reg = p.doc('Vehicle registration');
        final ins = p.doc('Vehicle insurance');
        return ProfilePage(
          title: 'Vehicle information',
          bottom: AppButton(
            label: p.vehicleChangeRequested ? 'Vehicle change requested' : 'Request vehicle change',
            type: ButtonType.ghost,
            icon: p.vehicleChangeRequested ? Icons.schedule_rounded : Icons.sync_rounded,
            onPressed: p.vehicleChangeRequested ? null : () => _requestChange(context),
          ),
          // Tablet: vehicle card + notice left | details right.
          side: [
            MenuCard(children: [
              KvRow('Vehicle type', v.type, translateValue: true),
              KvRow('Brand & model', '${v.make} ${v.model}'),
              KvRow('Year · colour', '${v.year} · ${tr(context, v.color)}'),
              KvRow('Registration expires', reg.expires),
              KvRow('Insurance', trn(context, 'Forte · until {d}', {'d': ins.expires})),
              const KvRow('Delivery box', 'Red Ant thermal box L', translateValue: true),
            ]),
          ],
          children: [
            _VehicleCard(title: '${v.make} ${v.model}', sub: '${v.year} · ${tr(context, v.color)} · ${tr(context, v.type)}', plate: v.plate),
            const SizedBox(height: 12),
            InfoAlert(p.vehicleChangeRequested
                ? 'Vehicle change sent. We review the new registration within 24 h — keep driving the approved one meanwhile.'
                : 'Changing vehicle? We review the new registration within 24 h. Keep driving the approved one meanwhile.'),
          ],
        );
      },
    );
  }

  static Future<void> _requestChange(BuildContext context) async {
    final plate = TextEditingController();
    final model = TextEditingController();
    final ok = await showCardSheet<bool>(
      context,
      scroll: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final valid = plate.text.trim().length >= 4 && model.text.trim().length >= 2;
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SheetHeader('Request vehicle change',
                subtitle: 'Tell us about the new vehicle. You’ll upload its registration after we confirm.',
                icon: Icons.sync_rounded,
                inline: true),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Brand & model',
              controller: model,
              hint: 'e.g. Honda Click 125i',
              icon: Icons.two_wheeler_outlined,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Plate number',
              controller: plate,
              hint: 'e.g. 2AB-6789',
              icon: Icons.pin_outlined,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            AppButton(label: 'Send request', onPressed: valid ? () => Navigator.pop(ctx, true) : null),
            const SizedBox(height: 8),
            AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
          ]);
        },
      ),
    );
    plate.dispose();
    model.dispose();
    if (ok == true && context.mounted) {
      ProfileState.instance.requestVehicleChange();
      showToast(context, 'Request sent · we’ll review it within 24 h');
    }
  }
}

/// Dark vehicle hero card with plate (dark in both modes).
class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.title, required this.sub, required this.plate});
  final String title, sub, plate;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: const Color(0xFF0F172A),
          child: Stack(children: [
            const Positioned(left: -90, top: -110, child: HeroGlow(size: 300, opacity: 0.8)),
            Padding(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                width: double.infinity,
                child: Column(children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: const Icon(Icons.pedal_bike_rounded, size: 44, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Text(title, textAlign: TextAlign.center, style: AppText.h2.copyWith(fontSize: 20, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(sub, textAlign: TextAlign.center, style: AppText.label.copyWith(color: const Color(0xFF94A3B8), fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  Container(
                    width: 170,
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF0EA5E9), width: 2),
                    ),
                    child: Column(children: [
                      Text('PHNOM PENH', style: AppText.overline.copyWith(fontSize: 11, height: 1, color: const Color(0xFF0EA5E9), letterSpacing: 1.2)),
                      Text(plate, style: mono(22, color: const Color(0xFF0F172A))),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Pill(trn(context, 'APPROVED · {d}', {'d': '12 MAR 2025'}), fg: const Color(0xFF50CD89), bg: const Color(0xFF14532D)),
                ]),
              ),
            ),
          ]),
        ),
      );
}
