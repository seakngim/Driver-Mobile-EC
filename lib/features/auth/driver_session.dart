import '../../data/app_settings.dart';
import '../../data/driver_account.dart';
import '../../data/driver_store.dart';
import '../earnings/earnings_data.dart';
import '../profile/profile_state.dart';

/// Opens [a]'s driver profile everywhere (Home, Profile, menu, earnings,
/// receipts). [remember] = also save the driver ID on this device (password
/// sign-in); restoring a session at start-up passes false.
void openDriverAccount(DriverAccount a, {bool remember = true}) {
  DriverAccounts.current = a;
  ProfileState.instance.applyAccount(a);
  DriverStore.instance.applyAccount(a);
  EarningsState.instance.applyAccount(a);
  if (remember) AppSettings.instance.setAccount(a.id);
}

/// Start-up: the driver last signed in on this device (Face ID / Remember me).
void restoreDriverAccount() {
  final a = DriverAccounts.byId(AppSettings.instance.accountId);
  if (a != null) openDriverAccount(a, remember: false);
}
