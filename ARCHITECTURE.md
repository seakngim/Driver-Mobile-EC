# Red Ant Driver — foundation contract (for everyone writing screens)

Flutter app at `/home/claude/red_ant_driver` (user's copy: `D:\Seakngim\red_ant_driver`). Front-end only: mock data,
no API, no new packages (only `flutter`, `flutter_localizations`, `google_fonts`). Material icons only
(prefer `*_outlined` / `*_rounded` to match the 2px-stroke Lucide icons in Figma). Dart 3.11 / Flutter stable.

Figma: file `Suyjl1tcR9UvdePOnSPn4P`, page `0:1` "Driver App". Light frames live in section `1140:585098`
(despite its name), dark frames in section `302:15300` (same names + " · Dark"). Build from the LIGHT frames;
dark mode comes from tokens (see below) — glance at a dark frame only if a light/dark difference is unclear.
Figma MCP: pass `sessionId: "547c9b98-4e7c-4403-a7a1-3737832f1e4c"` and `fileKey` on every call; use
`get_design_context` (clientFrameworks `flutter`, clientLanguages `dart`) / `get_screenshot` on frame ids.
The full page metadata (node ids, names, sizes) is in
`/tmp/claude-0/-home-claude/87f17c87-7ccb-5438-985e-c456bff8ed49/scratchpad/driver_meta.xml` — grep it for text/values.
Figma image downloads are blocked by the proxy: use icons / emoji / `MockMap` instead of photos.

## Imports (relative from lib/features/<x>/file.dart)
```dart
import '../../core/i18n/tr.dart';            // tr(context,'English'), trn(context,'Accept in {t}',{'t':..}), T('English', style:..)
import '../../core/theme/app_colors.dart';   // AppColors.* (getters → never `const` with them)
import '../../core/theme/app_text.dart';     // AppText.display/h1/h2/h3/title/bodyLarge/body/bodyStrong/label/caption/overline/button
import '../../core/theme/app_theme.dart';    // AppSpace.*, AppRadius.*
import '../../core/widgets/app_button.dart'; // AppButton(label:'Accept order', type: ButtonType.primary|secondary|ghost|destructive|dark|success, size:, icon:, trailingIcon:, loading:, expand:, onPressed:)
import '../../core/widgets/common.dart';     // see below
import '../../core/widgets/mock_map.dart';   // MockMap(route:[Offset fractions], pins:[MapPin(at:, icon:, color:, label:, sub:, dark:)], driver: Offset, driverHeading:, progress:, zones:, gpsLost:)
import '../../core/widgets/red_ant_logo.dart';// RedAntMark(height:), RedAntLogoTile(size:)
import '../../data/driver_store.dart';       // DriverStore.instance + money(3.25) "$3.25", khr(38.5) "157,850 KHR", mmss(25), hhmmss(Duration), hm(Duration) "5h 45m", km(3.2) "3.2 km"
import '../../data/models.dart';             // DeliveryJob, JobItem, JobStatus, OrderKind, CompletedDelivery, DriverNotice, NoticeKind, Payout, PayoutStatus, DriverDocument, DocStatus, Vehicle, ShiftState
import '../../data/mock_data.dart';          // Mock.driverName/firstName/initials/driverId/zone/today/shiftHours/vehicle()/documents() ...
import '../../data/app_settings.dart';       // AppSettings.instance.language/setLanguage(AppLanguage.km), darkMode/setDarkMode(bool), faceIdEnabled, deviceTrusted, touch()
```
AppButton, T, Pill, SectionHead, SheetHeader, OptionTile, AppTextField, EmptyState, FilterChips,
AppTopBar, SquareButton **translate their own label strings** — pass English. Read `lib/core/widgets/common.dart`
and `app_button.dart` once before you start (exact signatures).

## Tokens (Figma Semantic variables) — ALWAYS tokens, never raw hex for surfaces/text
action/primary `#DC2626` (AppColors.actionPrimary, all CTAs) · brand/red-600 `#AC2125` (brandLogo, logo only)
bg/muted `#F1F5F9` (page) · bgCanvas white (cards) · bgSubtle `#F8FAFC` · bgInverse `#0F172A` · bgInverseRaised `#1E293B`
textPrimary / textBody / textSecondary / textDisabled · borderDefault / borderStrong
success/successBg/successText · warning… · danger… · info… · violet/violetBg · star.
Every token flips for dark mode automatically (`AppColors.dark`). So: no `Colors.white` for surfaces (use bgCanvas),
no `const` around widgets that read tokens. The dark gradient hero (Home D1, Earnings E1, Profile P1 headers) is dark in
BOTH modes: use `Color(0xFF0F172A)` + red/blue radial glows there (that one is fine as literal), white text.
Cards: bgCanvas, 1px borderDefault, radius 16–20, padding 16. Page gutter 16. Font Inter; order ids / driver ids in JetBrains Mono → `mono(13)`.

## common.dart widgets
- `showToast(context, 'Order accepted', icon:, action:'Undo', onAction:)` — dark floating toast (translated).
- `AppCard(child:, padding:, onTap:, color:, borderColor:, borderWidth:, radius:)`
- `Pill('NEW', fg:, bg:)`, `Pill.success/warning/danger/info/neutral('Active', dot:, icon:)`
- `IconTile(Icons.x, fg:, bg:, size:40)`, `InitialsAvatar('SC', size:36)`
- `SectionHead('Available orders', badge:'3', action:'See all', onAction:)`
- `SquareButton(icon:, onTap:, tooltip:, filled:true, dark:, badge:)`
- `AppTopBar('Order details', actions:[...], subtitle:, showBack:, onBack:, bottom:)` — light header, 40×40 back square + centred bold title. Use as `appBar:`.
- `showCardSheet<T>(context, builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, ...), scroll:false)` — the "· Card" sheet frames (floating card, radius 24, handle). ALWAYS use this for sheets/overlays.
- `SheetHeader('Reject order?', subtitle:, icon:, iconFg:, iconBg:, center:, inline:)`
- `OptionTile(label:, sub:, selected:, onTap:, icon:)` — radio rows in sheets.
- `AppTextField(label:, controller:, hint:, icon:, prefixText:, suffix:, obscure:, error:, helper:, keyboard:, onChanged:)`
- `EmptyState(icon:, title:, body:, action:, onAction:)`
- `FilterChips(labels:[...], counts:[...], selected:, onSelected:, dark:false)`

## State — `DriverStore.instance` (lib/data/driver_store.dart). Listen with ListenableBuilder.
Shift: `shift` (ShiftState.off/on/onBreak), `online`, `shiftElapsed`, `shiftLeft`, `startShift()`, `takeBreak(min)`, `endBreak()`,
`breakLeft`, `breakMinutes`, `endShift()`. Today: `tripsToday`, `onlineToday`, `acceptance`, `rating`, `deliveryFeesToday`,
`tipsToday`, `bonusToday`, `earningsToday`. Wallet: `walletBalance`, `cashHeld`, `payoutAccount`, `cashOut(x)`, `settleCash()`.
Jobs: `available` (all), `offers` (still offered), `job(id)`, `current` (accepted job or null), `accept(id)`, `reject(id, reason)`,
`arriveAtStore()`, `pickedUp()`, `arrivedAtCustomer()`, `setProofPhoto(bool)`, `completeDelivery()`, `clearCurrent()`;
offered + `isNew` jobs tick `acceptWithin` (seconds) every second while online. `completed` (List<CompletedDelivery>, newest first).
Notices: `notices`, `unreadCount`, `markRead(id)`, `markAllRead()`. `touch()` after editing a model in place.
The store ticks every second while on shift → wrap only the parts that need live time in ListenableBuilder.
Do NOT edit files in lib/core/**, lib/data/**, lib/main.dart, lib/features/shell/**. If you need more state/helpers,
put them in your own feature folder (e.g. `features/profile/profile_state.dart` as a ChangeNotifier singleton).
If you truly need a foundation change, describe it in your final report instead.

## Navigation
App starts at `SignInScreen`. After sign-in: `Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const DriverShell()), (_) => false)` (features/shell/driver_shell.dart).
Tabs: 0 Home `HomeScreen`, 1 Orders `OrdersScreen`, 2 Earnings `EarningsScreen`, 3 Inbox `InboxScreen`, 4 Profile `ProfileScreen` —
each has a `const` no-arg constructor and its own Scaffold (no bottom bar: the shell draws it; leave ~110px bottom padding in scroll views).
Switch tab: `DriverShell.go(context, 2)`. Menu drawer: `DriverShell.openDrawer()`. Back arrow on a tab header: `DriverShell.backToHome(context)`.
Pushed screens: `Navigator.push(context, MaterialPageRoute(builder: (_) => X()))` — own Scaffold + AppTopBar, no tab bar.

## Public classes each module owns (exact names/signatures — others already import the placeholders)
- **auth** (features/auth/): `SignInScreen` (sign_in_screen.dart).
- **home** (features/home/): `HomeScreen` (home_screen.dart), `InboxScreen` (inbox_screen.dart), `DriverMenuDrawer` (menu_drawer.dart, a Drawer),
  `NotificationsScreen` (notifications_screen.dart), `Future<void> showTakeBreakSheet(BuildContext)` + `Future<void> showEndShiftSheet(BuildContext)` (shift_sheets.dart).
- **orders** (features/orders/): `OrdersScreen` (orders_screen.dart, tab), `AvailableOrdersScreen` (available_orders_screen.dart, AO1),
  `NewOrderScreen(jobId:)` (new_order_screen.dart, O1), `ActiveJobScreen()` (active_job_screen.dart — shows the step of `DriverStore.current`:
  O4 pickup / O5 delivering / T3 arrived / O6 proof / O7 done), `ChatScreen(jobId:)` (chat_screen.dart, C1).
- **earnings** (features/earnings/): `EarningsScreen` (earnings_screen.dart, tab), `WalletScreen` (wallet_screen.dart, E5 payment details),
  `PayoutHistoryScreen` (payout_history_screen.dart, E14).
- **profile** (features/profile/): `ProfileScreen` (profile_screen.dart, tab), `LanguageScreen`, `DocumentsScreen`, `VehicleScreen`,
  `Future<void> showLogOutSheet(BuildContext)` (log_out_sheet.dart → on confirm `pushAndRemoveUntil(SignInScreen)`).
Replace the placeholder file contents completely; keep the exact class/function names & constructor params.

## i18n — EN / ខ្មែរ / 中文
Every user-visible English string goes through `tr/trn/T` (or a widget above that translates). Add Khmer + Chinese for
ALL your strings to your dictionary `lib/core/i18n/dict_<module>.dart` (maps `km<Module>` / `zh<Module>` already exist, empty;
keys = exact English; km and zh must have IDENTICAL key sets; no duplicate keys inside a map; escape `$` as `\$`).
Natural Khmer (Red Ant = រ៉េតអាន; driver = អ្នកបើកបរ; shift = វេន; order = ការកុម្ម៉ង់). Don't translate names, ids, plates, prices.
Before adding a key, grep the other dict files — keys shared across modules (e.g. 'Cancel', 'Done') live in dict_common.dart; if it's
already defined elsewhere just use it (duplicates across files are allowed but keep translations identical).
Figma has a Khmer preview frame `1140:626524` (01-KM · Sign In) — use its wording where it overlaps.

## Rules
- Auth fields (email, phone, password, OTP) are ALWAYS empty when a screen opens; never pre-fill, never real credentials.
  Mock rules: any valid email / 8–10 digit phone + password ≥6 chars signs in; password `wrong` → error; OTP `000000` → wrong code, any other 6 digits OK.
- Status bar / safe areas: use SafeArea; the 9:41 status bar in Figma is NOT drawn.
- Long text must not overflow in Khmer (taller line height) — use Expanded/Flexible + ellipsis, Wrap for chip rows.
- Check your work with the real analyzer: `cd /home/claude/red_ant_driver && /opt/dartpkg/bin/dart analyze lib/features/<module> lib/core/i18n/dict_<module>.dart`
  → must print "No issues found!" (other modules are being written in parallel; ignore their errors, never touch their files).
  Also fix flutter_lints infos (prefer_const_constructors etc. are enabled).
