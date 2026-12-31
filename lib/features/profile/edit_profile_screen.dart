import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/mock_data.dart';
import 'photo_screens.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

void openEditProfile(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const EditProfileScreen()),
    );

/// P7 · Edit profile (P7f when a new photo is in review).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final p = ProfileState.instance;
  late final _nameEn = TextEditingController(text: p.nameEn);
  late final _nameKm = TextEditingController(text: p.nameKm);
  late final _phone = TextEditingController(text: p.phone);
  late final _email = TextEditingController(text: p.email);
  late final _emName = TextEditingController(text: p.emergencyName);
  late final _emPhone = TextEditingController(text: p.emergencyPhone);
  late DateTime _dob = p.dob;
  late String _gender = p.gender;
  late String _city = p.city;
  String? _emailError, _phoneError, _nameError;

  static const genders = ['Male', 'Female', 'Prefer not to say'];
  static const cities = ['Phnom Penh', 'Siem Reap', 'Battambang', 'Sihanoukville', 'Kampot'];

  @override
  void dispose() {
    for (final c in [_nameEn, _nameKm, _phone, _email, _emName, _emPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  static bool _validPhone(String s) {
    final digits = s.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 8 && digits.length <= 10;
  }

  void _save() {
    final email = _email.text.trim();
    setState(() {
      _nameError = _nameEn.text.trim().length < 2 ? 'Enter your full name' : null;
      _emailError = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) ? null : 'Enter a valid email';
      _phoneError = _validPhone(_phone.text) ? null : 'Enter 8–10 digits';
    });
    if (_nameError != null || _emailError != null || _phoneError != null) return;
    final changed = _nameEn.text.trim() != p.nameEn ||
        _nameKm.text.trim() != p.nameKm ||
        _dob != p.dob ||
        _gender != p.gender ||
        _phone.text.trim() != p.phone ||
        email != p.email ||
        _city != p.city ||
        _emName.text.trim() != p.emergencyName ||
        _emPhone.text.trim() != p.emergencyPhone;
    if (!changed) {
      // Nothing edited (a new photo is sent for review on its own).
      showToast(context, p.photoInReview != null ? 'No changes to save · your new photo is in review' : 'No changes to save',
          icon: Icons.info_outline_rounded);
      Navigator.pop(context);
      return;
    }
    p.saveProfile(
      nameEn: _nameEn.text.trim(),
      nameKm: _nameKm.text.trim(),
      dob: _dob,
      gender: _gender,
      phone: _phone.text.trim(),
      email: email,
      city: _city,
      emergencyName: _emName.text.trim(),
      emergencyPhone: _emPhone.text.trim(),
    );
    showToast(context, 'Profile saved');
    Navigator.pop(context);
  }

  Future<void> _pickDob() async {
    final d = await showDatePicker(context: context, initialDate: _dob, firstDate: DateTime(1940), lastDate: DateTime(DateTime.now().year - 18));
    if (d != null) setState(() => _dob = d);
  }

  Future<void> _pick(String title, List<String> options, String current, ValueChanged<String> onPick) => showCardSheet<void>(
        context,
        // Long lists (e.g. 25 provinces) scroll inside the sheet.
        scroll: options.length > 5,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(title),
          const SizedBox(height: 16),
          for (final o in options)
            OptionTile(
              label: o,
              selected: o == current,
              onTap: () {
                onPick(o);
                Navigator.pop(ctx);
              },
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppTopBar('Edit profile', actions: [
        TextButton(onPressed: _save, child: Text(tr(context, 'Save'), style: AppText.label.copyWith(color: AppColors.textLink, fontSize: 14))),
      ]),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: LoadingGate(
              id: 'edit-profile',
              skeleton: const FormSkeleton(),
              child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                ListenableBuilder(listenable: p, builder: (context, _) => _PhotoHeader(inReview: p.photoInReview)),
                const SizedBox(height: 18),
                AppTextField(label: 'Full name (English)', controller: _nameEn, icon: Icons.person_outline_rounded, error: _nameError),
                const SizedBox(height: 14),
                AppTextField(label: 'Full name (Khmer)', controller: _nameKm, icon: Icons.person_outline_rounded),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 11,
                    child: PickerField(label: 'Date of birth', value: dmy(_dob), icon: Icons.calendar_today_outlined, chevron: false, onTap: _pickDob),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 10,
                    child: PickerField(
                      label: 'Gender',
                      value: _gender,
                      translateValue: true,
                      onTap: () => _pick('Gender', genders, _gender, (v) => setState(() => _gender = v)),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Phone number',
                  controller: _phone,
                  prefixText: '+855',
                  keyboard: TextInputType.phone,
                  error: _phoneError,
                  suffix: const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: Center(widthFactor: 1, child: Pill.success('Verified', uppercase: true)),
                  ),
                ),
                const SizedBox(height: 14),
                AppTextField(label: 'Email', controller: _email, icon: Icons.mail_outline_rounded, keyboard: TextInputType.emailAddress, error: _emailError),
                const SizedBox(height: 14),
                PickerField(
                  label: 'City / Province',
                  value: _city,
                  translateValue: true,
                  icon: Icons.location_on_outlined,
                  onTap: () => _pick('City / Province', cities, _city, (v) => setState(() => _city = v)),
                ),
                const SizedBox(height: 22),
                const GroupLabel('Emergency contact'),
                AppTextField(label: 'Contact name', controller: _emName, icon: Icons.contact_emergency_outlined),
                const SizedBox(height: 14),
                AppTextField(label: 'Contact phone', controller: _emPhone, prefixText: '+855', keyboard: TextInputType.phone),
              ],
            ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: AppButton(label: 'Save changes', onPressed: _save),
          ),
        ]),
      ),
    );
  }
}

/// Avatar + "Change photo" (+ "New photo in review" pill on P7f).
class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({required this.inReview});
  final ProfilePhoto? inReview;

  @override
  Widget build(BuildContext context) {
    final review = inReview;
    return Column(children: [
      SizedBox(
        width: 72,
        height: 72,
        child: Stack(clipBehavior: Clip.none, children: [
          if (review != null)
            SizedBox(width: 72, height: 72, child: ProfilePhotoView(review, circle: true))
          else
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0EA5E9), Color(0xFF0369A1)]),
              ),
              child: Text(Mock.initials, style: AppText.h1.copyWith(fontSize: 24, color: Colors.white)),
            ),
          Positioned(
            left: 50,
            top: 50,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: review != null ? AppColors.warning : AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.bgCanvas, width: 3),
              ),
              child: Icon(review != null ? Icons.schedule_rounded : Icons.check_rounded, size: 12, color: Colors.white),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Material(
        color: AppColors.actionPrimarySubtle,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => showChangePhotoSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: T('Change photo', style: AppText.label.copyWith(color: AppColors.textLink)),
          ),
        ),
      ),
      if (review != null) ...[
        const SizedBox(height: 8),
        const Pill.warning('New photo in review', icon: Icons.schedule_rounded),
      ],
    ]);
  }
}
