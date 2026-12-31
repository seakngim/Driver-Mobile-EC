# Red Ant Express — Driver app (Flutter, front-end only)

Built from the Figma page **Driver App** (file `Suyjl1tcR9UvdePOnSPn4P`, page `0:1`, light frames in section 1140:585098).
UI only: mock data in `lib/data/`, no API, no real SMS/OTP/GPS/camera. English · ខ្មែរ · 中文 via `lib/core/i18n/`.
Light + dark mode (Profile › Appearance, or the menu drawer).

## Run
```bash
cd red_ant_driver
flutter create . --project-name red_ant_driver   # generates android/ ios/ web/ … (keeps lib/)
flutter pub get
flutter run -d chrome        # or an emulator / phone
flutter test                 # i18n + store logic tests
```

## Maps
Order, tracking and hot-zone maps are a real street map of Phnom Penh (`flutter_map` + standard OpenStreetMap
tiles — no API key, needs internet; dark mode uses the same tiles through a dark filter). Mock places and the store → customer paths are in `lib/data/geo.dart`; routes follow
the real roads — they were fetched once from the OSRM router and saved in `lib/data/geo_routes.dart` (no API call at runtime). For Android release builds keep the INTERNET
permission in `AndroidManifest.xml`. Run `flutter pub get` after updating.

**Live tracking (mock GPS):** after you accept an order the driver dot drives along the road route (to the store, then
to the customer) like a real motorbike in Phnom Penh: it pulls away from 0, cruises at 26–38 km/h (slower blocks of
14–22 km/h for traffic), slows to ~15 km/h for turns (~22 km/h for slight turns), sometimes stops at a red light (6–25 s, traffic-light icon on the
control) and brakes to 0 at the destination. At **1× (default) it is real time** — the dot moves at exactly the km/h
shown. 2× / 5× / 10× only speed up playback; the km/h stays the real-world speed. Pause / play and replay are on the same
control. The map follows the driver (drag to look around → Re-center), the driven part turns dashed grey, and the turn
banner (Turn left / right, Slight left / right, measured over ±30 m and ±80 m so curved roads count too), distance and
minutes left update live.

**Distances and ETAs:** every distance is the real road length of the route (`pathKm`), shown as "680 m" under 1 km and
"4.9 km" above. Every ETA uses one rule, `driveMin()` = distance at 22 km/h average city speed (incl. lights and turns);
the live drive averages about the same, so the minutes count down honestly. Defaults are in `DriveSim`
(`lib/features/orders/drive_sim.dart`) and `avgCityKmh` (`lib/data/geo.dart`). The GPS-lost screen pauses it.

## Test accounts (mock — no server)
No real account exists; the app does not check credentials against anything.
Fields always open empty — type these yourself.

| Field | Use this | Gives you |
|---|---|---|
| Email | `driver@redant.app` | any valid email works |
| Phone | `+855` then `12 345 678` | any 8–10 digit number works |
| Password | `Demo1234` | anything 6+ characters signs in |
| Code (2-step / forgot password) | `123456` | any 6 digits work |

### No-verification test accounts (skip the 2-step code)
These sign straight in (as if this device were already verified). Mock only — not real accounts.

| Sign in with | Email or phone | Password |
|---|---|---|
| Email | `test.driver@redant.app` | `RedAnt@2026` |
| Email | `sokha.chan@redant.app` | `RedAnt@2026` |
| Phone | `+855` then `12 345 678` | `RedAnt@2026` |
| Phone | `+855` then `98 765 432` | `RedAnt@2026` |

A test account with any other password shows the wrong-password error. Any other email/phone still gets the
2-step code the first time on a device.

Each test account opens **its own driver profile** (Home greeting, Profile, menu, earnings, payout receipts,
statements, support chat):

| Login | Driver | ID | Zone | Vehicle | Payout | Rating · deliveries |
|---|---|---|---|---|---|---|
| `sokha.chan@redant.app` / `+855 12 345 678` | Sokha Chan | DRV-20931 | BKK1 | Honda Dream 125 · 1AB-2345 | ABA ••• 4821 | 4.9 · 1,284 |
| `test.driver@redant.app` / `+855 98 765 432` | Piseth Lim | DRV-31207 | Toul Kork | Yamaha NMAX 155 · 2BC-7781 | ABA ••• 3390 | 4.7 · 212 |

Any other valid login opens the demo driver (Sokha Chan). Only the driver ID is saved on the device (so a
reload / Face ID opens the same driver) — never the email, phone or password. Signing in as a different driver
turns Face ID off (it belonged to the previous driver).

**Profile › Sign in with Face ID:** switching it **on** opens Enable Face ID (permission + device check); it
stays off if you choose Don’t Allow / Not now. Switching it **off** asks to confirm, then Face ID is forgotten on
this device — the next sign-in uses the password.
**Face ID:** tap "Sign in with Face ID". If it isn't on yet → "Set up Face ID now" → confirm your password → Enable
Face ID → allow (OK). It never signs in by itself:
- **Web on a device with Windows Hello / Touch ID / Face ID / Android screen lock** (Chrome, Edge, Safari on
  `localhost` or https): the app creates a passkey for this device and every Face ID sign-in opens the **system prompt**
  — look at the camera, touch the sensor or type your device PIN. Cancel or no match → "Face Not Recognized".
  Front-end only: no server checks the passkey, so this proves the person at this device passed the OS check, nothing
  more. Only a yes/no flag is stored; no face data ever reaches the app.
- **No biometric hardware (or a phone build without the local_auth plugin):** a labelled **demo** — the HUD waits for
  you to tap **Face matches** or **Not my face**.
3 failures lock Face ID until a password sign-in.

### Reload / refresh
Tick **Remember me** when you sign in to stay signed in for 30 days: a reload opens Home instead of Sign in. Without it
you sign in again after a reload (as the success screen says). Language, dark mode, Face ID and "device trusted" are
always kept. Only these flags are saved (browser localStorage on web) — never your email, phone, password or codes.
Log out clears the session. A reload always starts on Home (open orders and screens are mock data and reset).

### Error cases
- Password `wrong` (or under 6 characters) → wrong-password banner with attempts left; 5 wrong → account locked (15:00 countdown).
- Code `000000` → wrong code; 3 wrong → send a new code.
- Proof of delivery PIN `0000` → wrong PIN (boxes shake, then clear); 3 wrong → "Don’t hand over the order" with Call / Message the customer / Try again. Any other 4 digits → Verified (tap Change to re-enter).

### Flows
- **Sign in:** email/phone + `Demo1234` → Verifying → 2-step code `123456` (first time on this device only; the code goes to
  the email or phone you signed in with) → Enable Face ID offer (once) → Signed in & shift started → Home.
- **Face ID:** works after you enable it. A scan is recognised after ~2 s; tap the face frame while scanning to simulate
  "Not recognised"; 3 failures lock Face ID until a password sign-in.
- **Forgot password:** SMS or email → `12 345 678` / `driver@redant.app` → `123456` → new password (8+ chars, upper + lower, a number) → success.
- **Apply to drive:** R1 → personal info → driver & vehicle info → documents (the first vehicle-registration photo comes back
  "too blurry" — tap Retake) → submitted → application status.
- **Shift:** Home › Take a break (15–60 min, countdown, End break) · End shift → shift summary → off-shift Home → Start shift.
- **Orders:** Home or Orders tab → new order (countdown) → Accept → navigate → arrived at store (tick the checklist) → picked up
  → delivering → arrived → hand over → proof of delivery (cash amount + PIN) → delivery complete → rate.
  Decline / X → reject with reason. Map buttons: live map, delivery status timeline, ⋮ → simulate GPS lost. Call / chat the customer.
- **Earnings:** Day / Week / Month, tiles open detail screens, download report (PDF/CSV), weekly goal, completed deliveries
  (filter & sort) → delivery detail. Wallet: add payout method (ACLEDA / Canadia / Prince), cash out, settle cash (KHQR /
  deduct from payout / pay at hub), payout history → payout detail.
- **Hot zones:** Home › Hot zones → the map draws the real road route to the selected zone (BKK1 shows "You're here"
  because the mock GPS is inside it) → **Navigate to Sen Sok · 8.7 km · 24 min** → turn-by-turn drive with the same mock
  GPS, speed control and live km / minutes as orders → "You're in Sen Sok" → Done. End navigation stops it; an order
  being driven always keeps the GPS drive. Routes were fetched once from OSRM (`GeoRoutes.driverTo…`).
- **Payout receipt:** Earnings › Wallet › a payout (or the ⤓ on a history row) → Download receipt (PDF) → paper
  preview → **Download PDF** saves a real one-page A5 PDF (`RedAnt_Receipt_<ref>.pdf`; web: browser download, desktop:
  Downloads folder) · **Copy details** copies the same receipt as text. The PDF is always in English — it uses the PDF
  reader's built-in Latin fonts, so no font files or packages are needed (`lib/core/utils/pdf_writer.dart`).
- **Terms & privacy:** Profile › Terms & privacy → Terms of Service / Privacy Policy / Driver code of conduct;
  personalised offers + crash reports switches; Download my data → pick what to include → Request → request received
  (mock: the file is ready after ~10 s, the row shows READY) → Download ZIP → Saved to Files / Delete this copy;
  Delete account sheet (mock: signs you out).
- **Safety toolkit:** Profile › Safety toolkit → Emergency SOS (Police 117 / Ambulance 119 / Fire 118 → mock call screen,
  connects after 3 s) · Trusted contacts (add from phone contacts or manually, remove with Undo, max 5, auto-share) ·
  Share live trip · Report a safety issue · safety tips.
- **Help center:** Profile or menu › Help center → search, 6 topics → common questions → all articles (search inside a
  topic) → article (was this helpful?, related) · top-questions accordion · chat with support (quick replies, mock agent
  answers in ~2 s) · call 1234 (mock call screen). Home › Support and payout “Contact support” open the same chat/call.
- **Profile:** edit profile + change photo, vehicle, documents → renew licence (In review), language, notifications,
  appearance (light/dark), Face ID, driver level, performance, log out.

## Not built yet (next phase)
navigation-app screen P14, document replacement flows (P11–P13), statements & sharing (E15–E25).
Those buttons show "Coming soon".

## Structure
- `lib/core/` theme (Semantic tokens, light/dark), i18n (`tr`, `trn`, `T`, dict_*.dart), shared widgets, `MockMap`
- `lib/data/` models, mock data, `DriverStore` (shift, jobs, wallet, notifications), `AppSettings` (language, dark mode, Face ID)
- `lib/features/auth` · `home` · `orders` · `earnings` · `profile` · `shell`
- `ARCHITECTURE.md` — widget/state contract used by every screen.
#   D r i v e r - M o b i l e - E C  
 