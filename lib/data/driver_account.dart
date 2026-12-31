import 'models.dart';

/// Which driver is signed in (front-end only, mock accounts).
///
/// Each test login opens its own driver profile, so the name, driver ID,
/// zone, vehicle, payout account and stats across Home, Profile, the menu,
/// earnings, receipts and statements match the account you signed in with.
/// Any other valid login opens the demo driver (Sokha Chan).
/// Only the driver ID is remembered on the device — never a credential.
class DriverAccount {
  const DriverAccount({
    required this.id,
    required this.name,
    required this.firstName,
    required this.initials,
    required this.nameKm,
    required this.nameOnId,
    required this.zone,
    required this.memberSince,
    required this.phone,
    required this.email,
    required this.loginEmail,
    required this.loginPhone,
    required this.vehicleMake,
    required this.vehicleModel,
    required this.vehicleYear,
    required this.vehicleColor,
    required this.plate,
    required this.bankMasked,
    required this.rating,
    required this.deliveries,
    required this.acceptance,
    required this.completion,
    required this.emergencyName,
    required this.emergencyPhone,
  });

  /// "DRV-20931"
  final String id;
  final String name, firstName, initials, nameKm;

  /// "CHAN SOKHA" — as printed on the licence / ID card.
  final String nameOnId;
  final String zone, memberSince;

  /// Contact phone (after +855) and email shown in Personal information.
  final String phone, email;

  /// Test login: email, and phone digits after +855.
  final String loginEmail, loginPhone;
  final String vehicleMake, vehicleModel, vehicleColor, plate;
  final int vehicleYear;

  /// "••• 4821"
  final String bankMasked;
  final double rating;
  final int deliveries, acceptance, completion;
  final String emergencyName, emergencyPhone;

  Vehicle vehicle() =>
      Vehicle(type: 'Motorbike', make: vehicleMake, model: vehicleModel, year: vehicleYear, color: vehicleColor, plate: plate);

  /// "+855 12 ••• 678" (Wing Money on the phone number).
  String get walletMasked {
    final d = loginPhone;
    return '+855 ${d.substring(0, 2)} ••• ${d.substring(d.length - 3)}';
  }
}

abstract final class DriverAccounts {
  static const sokha = DriverAccount(
    id: 'DRV-20931',
    name: 'Sokha Chan',
    firstName: 'Sokha',
    initials: 'SC',
    nameKm: 'ចាន់ សុខា',
    nameOnId: 'CHAN SOKHA',
    zone: 'BKK1',
    memberSince: 'Mar 2025',
    phone: '12 345 678',
    email: 'sokha.chan@gmail.com',
    loginEmail: 'sokha.chan@redant.app',
    loginPhone: '12345678',
    vehicleMake: 'Honda',
    vehicleModel: 'Dream 125',
    vehicleYear: 2022,
    vehicleColor: 'Red',
    plate: '1AB-2345',
    bankMasked: '••• 4821',
    rating: 4.9,
    deliveries: 1284,
    acceptance: 96,
    completion: 99,
    emergencyName: 'Chan Dara',
    emergencyPhone: '98 765 432',
  );

  static const testDriver = DriverAccount(
    id: 'DRV-31207',
    name: 'Piseth Lim',
    firstName: 'Piseth',
    initials: 'PL',
    nameKm: 'លឹម ពិសិដ្ឋ',
    nameOnId: 'LIM PISETH',
    zone: 'Toul Kork',
    memberSince: 'Jan 2026',
    phone: '98 765 432',
    email: 'piseth.lim@gmail.com',
    loginEmail: 'test.driver@redant.app',
    loginPhone: '98765432',
    vehicleMake: 'Yamaha',
    vehicleModel: 'NMAX 155',
    vehicleYear: 2023,
    vehicleColor: 'Black',
    plate: '2BC-7781',
    bankMasked: '••• 3390',
    rating: 4.7,
    deliveries: 212,
    acceptance: 91,
    completion: 97,
    emergencyName: 'Lim Sophea',
    emergencyPhone: '12 880 214',
  );

  static const all = [sokha, testDriver];

  /// The driver signed in now.
  static DriverAccount current = sokha;

  /// Name saved in Edit profile (P7) — null = the account's own name.
  static String? editedName;

  /// Name shown everywhere (Home, menu, Profile, receipts).
  static String get displayName => editedName ?? current.name;
  static String get displayFirstName => displayName.trim().split(RegExp(r'\s+')).first;

  /// "PL" from "Piseth Lim" (first letters of the first two words).
  static String get displayInitials {
    final w = displayName.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (w.isEmpty) return current.initials;
    return (w.length == 1 ? w.first.substring(0, 1) : '${w[0][0]}${w[1][0]}').toUpperCase();
  }

  static DriverAccount? byId(String? id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Driver for a login: a test account's own profile, else the demo driver.
  static DriverAccount forLogin({required bool phone, required String id}) {
    final v = phone ? id.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0'), '') : id.trim().toLowerCase();
    for (final a in all) {
      if (phone ? a.loginPhone == v : a.loginEmail == v) return a;
    }
    return sokha;
  }
}
