import 'dart:async';

import 'package:flutter/material.dart';

import '../profile/document_photo_screens.dart' show DocShot;

/// Driver application (R1–R6) — in-memory draft, front-end only.
/// "Save & exit" keeps it; "Apply to drive" resumes it.

enum DocState { empty, uploading, uploaded, rejected }

class RegDoc {
  RegDoc({required this.name, required this.hint, required this.doneSub, required this.icon, this.required = true});
  final String name;

  /// Sub line before upload ("Front & back").
  final String hint;

  /// Sub line once uploaded ("Front & back · uploaded").
  final String doneSub;
  final IconData icon;
  final bool required;
  DocState state = DocState.empty;
  double progress = 0;

  /// Mock: the first upload of the vehicle registration comes back blurry.
  int uploads = 0;

  /// The photo kept in the camera / gallery flow (shown as the thumbnail).
  DocShot? shot;

  bool get selfie => name == 'Selfie with your ID';

  /// National ID: the camera asks for the front, then the back.
  bool get twoSided => hint == 'Front & back';
}

enum VehicleKind { motorbike, tuktuk, car }

class RegisterState extends ChangeNotifier {
  RegisterState._();
  static final instance = RegisterState._();

  // R2 · Personal information
  String nameEn = '', nameKm = '', phone = '', email = '';
  String countryCode = '+855';
  DateTime? dob;
  String? gender, city;

  // R3 · Driver information
  VehicleKind? vehicle;
  String plate = '', brandModel = '', licence = '';
  int? year;
  DateTime? licenceExpiry;
  final Set<String> zones = {};

  // R4 · Documents
  late final List<RegDoc> docs = _freshDocs();
  bool confirmed = false;

  // R5 / R6
  bool submitted = false;
  DateTime? submittedAt;
  final appId = 'APP-2026-08421';

  /// R6: review asked for a new vehicle registration photo (until re-uploaded).
  bool needsReupload = true;

  /// When all documents were approved (the re-upload) — starts the check.
  DateTime? docsApprovedAt;

  /// Mock: the background check clears this long after the documents.
  static const checkTakes = Duration(seconds: 40);
  bool get checkCleared => docsApprovedAt != null && DateTime.now().difference(docsApprovedAt!) >= checkTakes;
  int get checkSecondsLeft =>
      docsApprovedAt == null ? checkTakes.inSeconds : (checkTakes - DateTime.now().difference(docsApprovedAt!)).inSeconds.clamp(0, 999);

  /// Step 4: booked orientation session (null = not booked yet).
  DateTime? orientationAt;
  static const orientationPlace = 'Red Ant Hub · St. 278, BKK1';

  static const zoneOptions = ['BKK1', 'Toul Kork', 'Daun Penh', 'Sen Sok', 'Chamkarmon', 'Russey Keo'];
  static const maxZones = 3;

  static List<RegDoc> _freshDocs() => [
        RegDoc(name: 'National ID card', hint: 'Front & back', doneSub: 'Front & back · uploaded', icon: Icons.credit_card_outlined),
        RegDoc(name: 'Driving licence', hint: 'Category A1, A or B', doneSub: 'Licence photo · uploaded', icon: Icons.description_outlined),
        RegDoc(name: 'Vehicle registration', hint: 'Card issued for your vehicle', doneSub: 'Registration card · uploaded', icon: Icons.two_wheeler_outlined),
        RegDoc(name: 'Vehicle insurance', hint: 'Optional', doneSub: 'Optional · uploaded', icon: Icons.description_outlined, required: false),
        RegDoc(name: 'Selfie with your ID', hint: 'Hold your ID next to your face', doneSub: 'Selfie · uploaded', icon: Icons.photo_camera_outlined),
      ];

  bool get hasDraft => nameEn.isNotEmpty || phone.isNotEmpty || vehicle != null || docs.any((d) => d.state != DocState.empty);

  int get requiredDone => docs.where((d) => d.required && d.state == DocState.uploaded).length;
  int get requiredCount => docs.where((d) => d.required).length;
  bool get docsReady => requiredDone == requiredCount && !docs.any((d) => d.state == DocState.uploading);

  /// Mock upload: progress 0 → 100 % in ~1.5 s, then uploaded (or "too blurry"
  /// for the first vehicle registration photo).
  void upload(RegDoc d, [DocShot? shot]) {
    if (d.state == DocState.uploading) return;
    if (shot != null) d.shot = shot;
    d.uploads++;
    d.state = DocState.uploading;
    d.progress = 0;
    notifyListeners();
    Timer.periodic(const Duration(milliseconds: 120), (t) {
      d.progress += 0.08;
      if (d.progress >= 1) {
        t.cancel();
        d.progress = 1;
        d.state = d.name == 'Vehicle registration' && d.uploads == 1 ? DocState.rejected : DocState.uploaded;
      }
      notifyListeners();
    });
  }

  void submit() {
    submitted = true;
    submittedAt = DateTime.now();
    needsReupload = true;
    docsApprovedAt = null;
    orientationAt = null;
    notifyListeners();
  }

  void touch() => notifyListeners();
}
