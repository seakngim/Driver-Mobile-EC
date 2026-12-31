import 'package:flutter/material.dart';

import 'driver_account.dart';
import 'geo.dart';
import 'models.dart';

/// Sample data matching the Figma Driver frames (Sokha Chan, BKK1, Wed 23 Sep).
abstract final class Mock {
  // Signed-in driver (see DriverAccounts) — test logins open their own profile.
  static String get driverName => DriverAccounts.displayName;
  static String get firstName => DriverAccounts.displayFirstName;
  static String get initials => DriverAccounts.displayInitials;
  static String get driverId => DriverAccounts.current.id;
  static String get zone => DriverAccounts.current.zone;
  static const city = 'Phnom Penh';
  static const today = 'Wed 23 Sep';
  static const shiftHours = '07:00 – 15:00';
  static String get memberSince => DriverAccounts.current.memberSince;
  static String get payoutAccount => 'ABA ${DriverAccounts.current.bankMasked}';
  static const level = 'Gold';

  /// KHR per USD used for the "≈ 157,850 KHR" lines.
  static const khrRate = 4100;

  static Vehicle vehicle() => DriverAccounts.current.vehicle();

  static List<DriverDocument> documents() => [
        DriverDocument(name: 'Driving licence', number: 'DL-0081 2345', expires: '12 Oct 2026', status: DocStatus.expiring, icon: Icons.badge_outlined),
        DriverDocument(name: 'National ID card', number: '0108 •••• 4471', expires: '04 Jan 2031', status: DocStatus.verified, icon: Icons.credit_card_outlined),
        DriverDocument(name: 'Vehicle registration', number: DriverAccounts.current.plate, expires: '18 May 2028', status: DocStatus.verified, icon: Icons.two_wheeler_outlined),
        DriverDocument(name: 'Vehicle insurance', number: 'FORTE-MC-77120', expires: '31 Dec 2026', status: DocStatus.verified, icon: Icons.shield_outlined),
        DriverDocument(name: 'Background check', number: 'MOI-2025-1188', expires: '02 Mar 2027', status: DocStatus.verified, icon: Icons.verified_user_outlined),
      ];

  /// Available orders (AO1) — the first one is also the O1 request.
  static List<DeliveryJob> available() => [
        DeliveryJob(
          id: 'RA-48231',
          kind: OrderKind.food,
          store: 'Hera Co. Bakery',
          storeAddress: 'St. 278, BKK1',
          pickupKm: pathKm(Geo.approach(Geo.heraBakery)),
          readyIn: 'ready in 4 min',
          dropoff: 'St. 315, Toul Kork',
          dropoffDetail: 'House 24B · blue gate',
          dropoffKm: pathKm(Geo.heraToToulKork),
          etaMin: driveMin(pathKm(Geo.heraToToulKork)),
          customer: 'Dara K.',
          customerInitials: 'DK',
          items: const [JobItem('Croissant', 2, note: 'Warm'), JobItem('Iced latte', 1, note: 'Large · less sugar')],
          fee: 2.75,
          peakBonus: 0.50,
          cashToCollect: 12.40,
          customerNote: 'Please call when you arrive.',
          isNew: true,
          storeAt: Geo.heraBakery,
          dropAt: Geo.st315ToulKork,
          path: Geo.heraToToulKork,
        ),
        DeliveryJob(
          id: 'RA-48236',
          kind: OrderKind.parcel,
          store: 'Lucky Supermarket',
          storeAddress: 'Sihanouk Blvd',
          pickupKm: pathKm(Geo.approach(Geo.luckySihanouk)),
          readyIn: 'ready now',
          dropoff: 'Sen Sok City, Blk C',
          dropoffKm: pathKm(Geo.luckyToSenSok),
          etaMin: driveMin(pathKm(Geo.luckyToSenSok)),
          customer: 'Vannak S.',
          customerInitials: 'VS',
          items: const [JobItem('Grocery bag', 1)],
          fee: 3.10,
          peakBonus: 0.50,
          bonusLabel: '+\$0.50 PEAK',
          weight: '6 kg',
          storeAt: Geo.luckySihanouk,
          dropAt: Geo.senSokBlkC,
          path: Geo.luckyToSenSok,
        ),
        DeliveryJob(
          id: 'RA-48240',
          kind: OrderKind.mart,
          store: 'Brown Coffee BKK1',
          storeAddress: 'St. 57, BKK1',
          pickupKm: pathKm(Geo.approach(Geo.brownCoffeeBkk1)),
          readyIn: 'ready now',
          dropoff: 'St. 51, BKK1',
          dropoffKm: pathKm(Geo.brownToSt51),
          etaMin: driveMin(pathKm(Geo.brownToSt51)),
          customer: 'Lina T.',
          customerInitials: 'LT',
          items: const [JobItem('Cold brew', 2), JobItem('Banana bread', 1)],
          fee: 2.40,
          peakBonus: 0.30,
          bonusLabel: '+\$0.30 BUSY ZONE',
          storeAt: Geo.brownCoffeeBkk1,
          dropAt: Geo.st51Bkk1,
          path: Geo.brownToSt51,
        ),
      ];

  /// Completed today and earlier (E4).
  static List<CompletedDelivery> completed() => const [
        // Today (Wed 23 Sep) — adds up to the Figma D1 numbers: 6 trips,
        // fees $31.00 + tips $5.50 + bonus $2.00 = $38.50.
        CompletedDelivery(id: 'RA-48213', day: 'Wed 23 Sep', time: '10:12', store: 'Hera Co. Bakery', dropoff: 'St. 310, BKK1', km: 3.4, minutes: 16, fee: 5.75, tip: 1.50, bonus: 0.50, cash: true),
        CompletedDelivery(id: 'RA-48177', day: 'Wed 23 Sep', time: '09:41', store: 'Brown Coffee BKK1', dropoff: 'St. 63, BKK1', km: 1.8, minutes: 11, fee: 4.50, tip: 1.00),
        CompletedDelivery(id: 'RA-48102', day: 'Wed 23 Sep', time: '09:05', store: 'Lucky Supermarket', dropoff: 'Toul Tom Poung', km: 5.2, minutes: 24, fee: 6.25, bonus: 0.50, kind: OrderKind.mart),
        CompletedDelivery(id: 'RA-48066', day: 'Wed 23 Sep', time: '08:38', store: 'Mok Mok Noodle', dropoff: 'St. 294, BKK1', km: 2.1, minutes: 13, fee: 4.25, tip: 1.00, cash: true, rating: 4),
        CompletedDelivery(id: 'RA-48019', day: 'Wed 23 Sep', time: '08:02', store: 'Hera Co. Bakery', dropoff: 'Olympic Stadium', km: 4.6, minutes: 21, fee: 5.50, tip: 1.50, bonus: 0.50),
        CompletedDelivery(id: 'RA-47951', day: 'Wed 23 Sep', time: '07:08', store: 'Malis Express', dropoff: 'Russian Market', km: 4.1, minutes: 19, fee: 4.75, tip: 0.50, bonus: 0.50, cash: true),
        CompletedDelivery(id: 'RA-47988', day: 'Tue 22 Sep', time: '15:31', store: 'Tube Coffee', dropoff: 'St. 360, BKK3', km: 2.9, minutes: 15, fee: 2.75, kind: OrderKind.parcel, cash: true),
        CompletedDelivery(id: 'RA-47904', day: 'Tue 22 Sep', time: '14:22', store: 'Brown Coffee BKK1', dropoff: 'St. 51, BKK1', km: 1.4, minutes: 9, fee: 2.40, tip: 0.50),
        CompletedDelivery(id: 'RA-47881', day: 'Tue 22 Sep', time: '13:10', store: 'Lucky Supermarket', dropoff: 'Sen Sok City', km: 6.8, minutes: 31, fee: 4.10, bonus: 0.50, kind: OrderKind.mart, cash: true),
        CompletedDelivery(id: 'RA-47856', day: 'Tue 22 Sep', time: '11:47', store: 'Hera Co. Bakery', dropoff: 'Wat Phnom', km: 3.9, minutes: 18, fee: 3.00, tip: 1.00),
        CompletedDelivery(id: 'RA-47833', day: 'Tue 22 Sep', time: '10:05', store: 'Mok Mok Noodle', dropoff: 'St. 19, Daun Penh', km: 2.6, minutes: 14, fee: 2.75, rating: 4),
        CompletedDelivery(id: 'RA-47812', day: 'Mon 21 Sep', time: '15:30', store: 'Tube Coffee', dropoff: 'AEON Mall 1', km: 3.1, minutes: 16, fee: 2.75, tip: 0.50, kind: OrderKind.parcel),
        CompletedDelivery(id: 'RA-47795', day: 'Mon 21 Sep', time: '12:12', store: 'Malis Express', dropoff: 'St. 240, Daun Penh', km: 2.2, minutes: 12, fee: 2.50, cash: true),
      ];

  static List<DriverNotice> notices() => [
        DriverNotice(id: 'n1', kind: NoticeKind.order, title: 'New order nearby', body: 'Hera Co. Bakery · 0.8 km · \$3.25', time: 'now', icon: Icons.delivery_dining_outlined),
        DriverNotice(id: 'n2', kind: NoticeKind.earnings, title: 'Bonus unlocked', body: 'You finished 5 trips before 10:00 — \$2.00 added', time: '15m', icon: Icons.emoji_events_outlined),
        DriverNotice(id: 'n3', kind: NoticeKind.account, title: 'Licence expires soon', body: 'Your driving licence expires on 12 Oct. Renew to keep driving.', time: '1h', icon: Icons.badge_outlined),
        DriverNotice(id: 'n4', kind: NoticeKind.order, title: 'Rain bonus this afternoon', body: '+\$0.30 on every trip finished 14:00–19:00 · all zones', time: '2h', unread: false, icon: Icons.umbrella_outlined),
        DriverNotice(id: 'n5', kind: NoticeKind.earnings, title: 'You got a 5-star rating', body: '“Fast and friendly, thank you!” — Dara K.', time: '3h', unread: false, icon: Icons.star_outline_rounded),
        DriverNotice(id: 'n6', kind: NoticeKind.earnings, title: 'Payout sent \$214.60', body: 'To ABA ••• 4821 · for 14 – 20 Sep', time: '1d', unread: false, icon: Icons.account_balance_wallet_outlined),
      ];

  static List<Payout> payouts() => const [
        Payout(date: 'Tue 22 Sep', amount: 214.60, period: '14 – 20 Sep', status: PayoutStatus.paid, trips: 58),
        Payout(date: 'Thu 18 Sep', amount: 40.00, period: 'Cash out', status: PayoutStatus.paid, cashOut: true),
        Payout(date: 'Tue 15 Sep', amount: 198.25, period: '7 – 13 Sep', status: PayoutStatus.paid, trips: 54),
        Payout(date: 'Sat 13 Sep', amount: 25.00, period: 'Cash out', status: PayoutStatus.paid, cashOut: true),
        Payout(date: 'Tue 8 Sep', amount: 205.80, period: '31 Aug – 6 Sep', status: PayoutStatus.paid, trips: 57),
        Payout(date: 'Tue 1 Sep', amount: 187.40, period: '24 – 30 Aug', status: PayoutStatus.paid, trips: 51),
        Payout(date: 'Tue 25 Aug', amount: 176.95, period: '17 – 23 Aug', status: PayoutStatus.paid, trips: 49),
      ];
}
