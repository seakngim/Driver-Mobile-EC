import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import 'document_photo_screens.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P8 · Renew driving licence (works for any document) — mock upload.
/// Submitting sets the document to "In review" (P9) and pops back.
class RenewDocumentScreen extends StatefulWidget {
  const RenewDocumentScreen({super.key, required this.name});
  final String name;

  @override
  State<RenewDocumentScreen> createState() => _RenewDocumentScreenState();
}

class _RenewDocumentScreenState extends State<RenewDocumentScreen> {
  final _number = TextEditingController();
  DateTime? _expiry;
  bool _sending = false;

  /// Photo per side and its upload progress (null = not uploading).
  DocShot? _frontShot, _backShot;
  double? _frontUp, _backUp;
  bool get _front => _frontShot != null && _frontUp == null;
  bool get _back => _backShot != null && _backUp == null;

  bool get _isLicence => widget.name == 'Driving licence';
  bool get _valid => _front && _back && _number.text.trim().length >= 4 && _expiry != null;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _expiry ?? DateTime(now.year + 5, now.month, now.day),
      firstDate: now,
      lastDate: DateTime(now.year + 15),
    );
    if (d != null) setState(() => _expiry = d);
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final p = ProfileState.instance;
    p.submitRenewal(p.doc(widget.name), number: _number.text.trim(), expires: dMonY(_expiry!));
    showToast(context, _isLicence ? 'Licence sent for review' : 'Document sent for review');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ProfilePage(
      title: _isLicence ? 'Renew licence' : 'Renew document',
      loading: false, // a form: opens instantly, fields empty
      bottom: AppButton(label: 'Submit for review', loading: _sending, onPressed: _valid ? _submit : null),
      children: [
        T(
          _isLicence
              ? 'Take clear photos of your new driving licence. We’ll check it within 24 hours and your current licence keeps working until then.'
              : 'Take clear photos of your new document. We’ll check it within 24 hours and your current one keeps working until then.',
          style: AppText.body.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: _UploadTile(
              label: 'Front side',
              docName: widget.name,
              shot: _frontShot,
              progress: _frontUp,
              onTake: () => _shoot(true),
              onView: () => _view(true),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _UploadTile(
              label: 'Back side',
              docName: widget.name,
              shot: _backShot,
              progress: _backUp,
              onTake: () => _shoot(false),
              onView: () => _view(false),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        AppTextField(
          label: _isLicence ? 'Licence number' : 'Document number',
          controller: _number,
          hint: _isLicence ? 'e.g. DL-0417 2291' : 'e.g. 0108 2291',
          icon: Icons.key_outlined,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        PickerField(
          label: 'New expiry date',
          value: _expiry == null ? tr(context, 'DD / MM / YYYY') : dmy(_expiry!),
          icon: Icons.calendar_today_outlined,
          chevron: false,
          onTap: _pickDate,
        ),
        const SizedBox(height: 16),
        const InfoAlert('You can keep driving while we review. We’ll notify you when it’s approved.'),
      ],
    );
  }

  /// Camera (or recent photos) → check → upload with progress.
  Future<void> _shoot(bool front) async {
    final shot = await takeDocPhoto(context, docName: widget.name, front: front);
    if (shot == null || !mounted) return;
    void set(DocShot? sh, double? up) => setState(() {
          if (front) {
            _frontShot = sh;
            _frontUp = up;
          } else {
            _backShot = sh;
            _backUp = up;
          }
        });
    set(shot, 0);
    // Mock upload: ~1.2 s.
    for (var i = 1; i <= 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      if ((front ? _frontShot : _backShot) != shot) return; // replaced meanwhile
      set(shot, i == 10 ? null : i / 10);
    }
    showToast(context, front ? 'Front side uploaded' : 'Back side uploaded', icon: Icons.cloud_done_outlined);
  }

  Future<void> _view(bool front) async {
    final shot = front ? _frontShot : _backShot;
    if (shot == null) return;
    final a = await showDocPhoto(context, docName: widget.name, shot: shot);
    if (!mounted) return;
    switch (a) {
      case DocPhotoAction.retake:
        await _shoot(front);
      case DocPhotoAction.delete:
        setState(() => front ? _frontShot = null : _backShot = null);
        showToast(context, 'Photo removed', icon: Icons.delete_outline_rounded);
      case null:
        break;
    }
  }
}

class _UploadTile extends StatelessWidget {
  const _UploadTile({
    required this.label,
    required this.docName,
    required this.shot,
    required this.progress,
    required this.onTake,
    required this.onView,
  });
  final String label, docName;
  final DocShot? shot;
  final double? progress;
  final VoidCallback onTake, onView;

  @override
  Widget build(BuildContext context) {
    final uploading = progress != null;
    final done = shot != null && !uploading;
    return Material(
      color: AppColors.bgCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: done ? AppColors.success : AppColors.borderStrong, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: uploading ? null : (done ? onView : onTake),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          child: Column(children: [
            // Thumbnail / empty slot.
            AspectRatio(
              aspectRatio: 85.6 / 54,
              child: shot == null
                  ? Container(
                      decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(8)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.add_a_photo_outlined, size: 24, color: AppColors.actionPrimary),
                      ]),
                    )
                  : Stack(fit: StackFit.expand, children: [
                      Opacity(opacity: uploading ? 0.45 : 1, child: DocCard(docName: docName, front: shot!.front, tilt: shot!.tilt)),
                      if (done)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                            child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                          ),
                        ),
                      if (uploading) Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, value: progress, color: AppColors.actionPrimary))),
                    ]),
            ),
            const SizedBox(height: 8),
            T(label, style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            if (uploading)
              Text(trn(context, 'Uploading… {p}%', {'p': (progress! * 100).round()}), style: AppText.caption.copyWith(color: AppColors.textSecondary))
            else if (done)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _Link('View', onView),
                Text('  ·  ', style: AppText.caption),
                _Link('Retake', onTake),
              ])
            else
              T('Tap to take photo', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.actionPrimary)),
          ]),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: T(label, style: AppText.caption.copyWith(color: AppColors.actionPrimary, fontWeight: FontWeight.w700)),
        ),
      );
}
