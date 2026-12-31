import 'package:flutter/foundation.dart';

import '../../data/driver_account.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';

/// One label/value row on a document detail screen (P10).
typedef DocField = ({String label, String value, bool translateValue});

/// Static detail data for a document (P10 frames), keyed by the document's
/// English name. Values that come from [DriverDocument] (number, expiry) are
/// filled in at build time so the screens stay data-driven.
class DocDetail {
  const DocDetail({required this.caption, required this.verifiedOn, required this.fields, this.numberLabel = 'Number', this.expiryLabel = 'Expires'});

  /// "Front & back · tap to view full size"
  final String caption;

  /// "02 Mar 2025" — shown as "Verified {d} by Red Ant verification".
  final String verifiedOn;

  /// Extra rows between the number row and the expiry row.
  final List<DocField> fields;
  final String numberLabel, expiryLabel;
}

/// Profile module state (mock, front-end only): documents, profile fields,
/// photo review, notification preferences, vehicle.
class ProfileState extends ChangeNotifier {
  ProfileState._();
  static final instance = ProfileState._();

  // ── Documents (P3 / P9 / P10) ────────────────────────────────
  List<DriverDocument> documents = Mock.documents();

  /// Driving licence renewal submitted today (P9).
  bool licenceRenewalSubmitted = false;

  DriverDocument doc(String name) => documents.firstWhere((d) => d.name == name);

  int get approvedCount => documents.where((d) => d.status == DocStatus.verified).length;
  int get expiringCount => documents.where((d) => d.status == DocStatus.expiring || d.status == DocStatus.expired).length;
  int get inReviewCount => documents.where((d) => d.status == DocStatus.inReview).length;

  /// P8 → P9: the renewed licence goes to review with its new number/expiry.
  void submitRenewal(DriverDocument d, {required String number, required String expires}) {
    d.status = DocStatus.inReview;
    d.expires = expires;
    renewedNumbers[d.name] = number;
    if (d.name == 'Driving licence') licenceRenewalSubmitted = true;
    notifyListeners();
  }

  /// New numbers entered on a renewal (the model's number is final).
  final Map<String, String> renewedNumbers = {};
  String numberOf(DriverDocument d) => renewedNumbers[d.name] ?? d.number;

  static Map<String, DocDetail> get details => <String, DocDetail>{
    'Driving licence': DocDetail(
      caption: 'Front & back · tap to view full size',
      verifiedOn: '12 Mar 2025',
      numberLabel: 'Licence number',
      fields: [
        (label: 'Category', value: 'A1', translateValue: false),
        (label: 'Name on licence', value: '${DriverAccounts.current.nameKm} · ${DriverAccounts.current.nameOnId}', translateValue: false),
      ],
    ),
    'National ID card': DocDetail(
      caption: 'Front & back · tap to view full size',
      verifiedOn: '02 Mar 2025',
      numberLabel: 'ID number',
      fields: [
        (label: 'Name on card', value: '${DriverAccounts.current.nameKm} · ${DriverAccounts.current.nameOnId}', translateValue: false),
        (label: 'Issued', value: '12 Jan 2021', translateValue: false),
      ],
    ),
    'Vehicle registration': DocDetail(
      caption: 'Registration card · tap to view full size',
      verifiedOn: '02 Mar 2025',
      numberLabel: 'Plate',
      fields: [
        (label: 'City', value: 'Phnom Penh', translateValue: true),
        (label: 'Registered', value: '12 Mar 2024', translateValue: false),
      ],
    ),
    'Vehicle insurance': DocDetail(
      caption: 'Policy certificate · tap to view full size',
      verifiedOn: '01 Dec 2025',
      numberLabel: 'Policy no.',
      expiryLabel: 'Valid until',
      fields: [
        (label: 'Insurer', value: 'Forte Insurance', translateValue: false),
        (label: 'Cover', value: 'Third-party + rider accident', translateValue: true),
      ],
    ),
    'Background check': DocDetail(
      caption: 'Police clearance · tap to view full size',
      verifiedOn: '14 Mar 2025',
      numberLabel: 'Reference',
      expiryLabel: 'Next check',
      fields: [
        (label: 'Result', value: 'Clear — no records', translateValue: true),
        (label: 'Checked', value: '14 Mar 2025', translateValue: false),
      ],
    ),
  };

  // ── Vehicle (P2) ────────────────────────────────────────────
  Vehicle vehicle = Mock.vehicle();
  bool vehicleChangeRequested = false;

  void requestVehicleChange() {
    vehicleChangeRequested = true;
    notifyListeners();
  }

  // ── Personal information (P7) ───────────────────────────────
  String nameEn = Mock.driverName;
  String nameKm = DriverAccounts.current.nameKm;
  DateTime dob = DateTime(1996, 3, 14);
  String gender = 'Male';
  String phone = DriverAccounts.current.phone;
  String email = DriverAccounts.current.email;
  String city = Mock.city;
  String emergencyName = DriverAccounts.current.emergencyName;
  String emergencyPhone = DriverAccounts.current.emergencyPhone;

  /// Load the signed-in driver's profile (name, contact, vehicle, documents).
  /// Called on sign-in and when a remembered session is restored.
  void applyAccount(DriverAccount a) {
    DriverAccounts.editedName = null;
    nameEn = a.name;
    nameKm = a.nameKm;
    phone = a.phone;
    email = a.email;
    city = Mock.city;
    emergencyName = a.emergencyName;
    emergencyPhone = a.emergencyPhone;
    vehicle = a.vehicle();
    vehicleChangeRequested = false;
    documents = Mock.documents();
    renewedNumbers.clear();
    licenceRenewalSubmitted = false;
    photoInReview = null;
    notifyListeners();
  }

  void saveProfile({
    required String nameEn,
    required String nameKm,
    required DateTime dob,
    required String gender,
    required String phone,
    required String email,
    required String city,
    required String emergencyName,
    required String emergencyPhone,
  }) {
    this.nameEn = nameEn;
    // Home greeting, menu, avatar initials and receipts use the new name.
    DriverAccounts.editedName = nameEn == DriverAccounts.current.name ? null : nameEn;
    this.nameKm = nameKm;
    this.dob = dob;
    this.gender = gender;
    this.phone = phone;
    this.email = email;
    this.city = city;
    this.emergencyName = emergencyName;
    this.emergencyPhone = emergencyPhone;
    notifyListeners();
  }

  // ── Profile photo (P7a → P7f) ───────────────────────────────
  /// New photo waiting for review: the driver's real photo (web camera /
  /// file) or a mock portrait (mobile mock screens).
  ProfilePhoto? photoInReview;

  void submitPhoto(ProfilePhoto photo) {
    photoInReview = photo;
    notifyListeners();
  }

  // ── Preferences (P1 / P5) ───────────────────────────────────
  String navigationApp = 'Google Maps';
  String newOrderSound = 'Red Ant ping (loud)';
  String voiceLanguage = 'Same as app language';

  /// P5 switches (English row title → on). Locked rows can't be turned off.
  final Map<String, bool> notify = {
    'New order requests': true,
    'Order updates': true,
    'Payouts': true,
    'Bonuses & peak hours': true,
    'Security alerts': true,
    'Document reminders': true,
    'Tips & promotions': false,
  };
  static const lockedNotifications = {'New order requests', 'Security alerts'};

  void setNotify(String key, bool v) {
    if (lockedNotifications.contains(key)) return;
    notify[key] = v;
    notifyListeners();
  }

  void set({String? navigationApp, String? newOrderSound, String? voiceLanguage}) {
    if (navigationApp != null) this.navigationApp = navigationApp;
    if (newOrderSound != null) this.newOrderSound = newOrderSound;
    if (voiceLanguage != null) this.voiceLanguage = voiceLanguage;
    notifyListeners();
  }

  // ── Driver level / performance (P21 / P22) ──────────────────
  static const points = 880;
  static const nextLevelAt = 1000;
  static int get deliveriesAllTime => DriverAccounts.current.deliveries;
  static int get completion => DriverAccounts.current.completion;
}

/// "14 / 03 / 1996"
String dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')} / ${d.month.toString().padLeft(2, '0')} / ${d.year}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "22 Oct 2031" (same format as Mock.documents expiry dates).
String dMonY(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

/// A profile photo: real bytes (JPEG / PNG from the camera or a file) or an
/// index into the mock portrait palette.
@immutable
class ProfilePhoto {
  const ProfilePhoto.mock(int this.portrait) : bytes = null;
  const ProfilePhoto.real(Uint8List this.bytes) : portrait = null;
  final int? portrait;
  final Uint8List? bytes;
}
