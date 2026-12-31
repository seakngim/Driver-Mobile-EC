import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'geo.dart';

/// Driver app models — front-end only (mock data, no API).

enum ShiftState { off, on, onBreak }

enum OrderKind { food, parcel, mart }

/// Life of one delivery job (Figma O1 → O7).
enum JobStatus {
  offered, // O1 new order request (countdown)
  toStore, // accepted, driving to the store
  atStore, // O4 pickup at store
  delivering, // O5 delivering to customer
  arrived, // T3 arrived at customer (geofence)
  delivered, // O7 delivery complete
  rejected,
  missed, // countdown ran out
}

class JobItem {
  const JobItem(this.name, this.qty, {this.note = ''});
  final String name;
  final int qty;
  final String note;
}

class DeliveryJob {
  DeliveryJob({
    required this.id,
    required this.kind,
    required this.store,
    required this.storeAddress,
    required this.pickupKm,
    required this.readyIn,
    required this.dropoff,
    required this.dropoffKm,
    required this.etaMin,
    required this.customer,
    required this.customerInitials,
    required this.items,
    required this.fee,
    this.peakBonus = 0,
    this.tip = 0,
    this.cashToCollect = 0,
    this.bonusLabel = '',
    this.weight = '',
    this.customerNote = '',
    this.dropoffDetail = '',
    this.acceptWithin = 25,
    this.status = JobStatus.offered,
    this.isNew = false,
    this.storeAt = Geo.heraBakery,
    this.dropAt = Geo.st315ToulKork,
    List<LatLng>? path,
  }) : path = path ?? [storeAt, dropAt];

  /// Real map positions (see geo.dart) and the store → customer path.
  final LatLng storeAt, dropAt;
  final List<LatLng> path;

  final String id; // "RA-48231"
  final OrderKind kind;
  final String store, storeAddress;
  final double pickupKm; // driver → store
  final String readyIn; // "ready in 4 min", "ready now"
  final String dropoff, dropoffDetail; // "St. 315, Toul Kork", "House 24B · gate is blue"
  final double dropoffKm; // store → customer
  final int etaMin;
  final String customer, customerInitials;
  final List<JobItem> items;
  final double fee, peakBonus, tip, cashToCollect;
  /// Promised delivery time — set when the order is offered and again when
  /// it's accepted (now + ride time + 15 min), so "Deliver by" and "On time"
  /// follow the real clock instead of a fixed time of day.
  DateTime? dueAt;

  /// "10:05", or '' before a time is set.
  String get deliverBy {
    final d = dueAt;
    return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  /// Dispatch rain bonus (+$0.30 for trips finished 14:00–19:00, see notice n4).
  double rainBonus = 0;
  final String bonusLabel; // "+$0.50 PEAK", "+$0.30 BUSY ZONE"
  final String weight; // parcel "6 kg"
  final String customerNote;

  /// Seconds left to accept (counts down in DriverStore while offered).
  int acceptWithin;
  JobStatus status;
  bool isNew;

  /// Proof of delivery photo taken (O6).
  bool proofPhoto = false;
  String rejectReason = '';

  bool get cash => cashToCollect > 0;
  int get itemCount => items.fold(0, (a, i) => a + i.qty);
  double get totalKm => pickupKm + dropoffKm;

  /// Driver earns fee + peak/busy bonus + rain bonus + tip.
  double get earnings => fee + peakBonus + rainBonus + tip;
  String get kindLabel => switch (kind) { OrderKind.food => 'Food', OrderKind.parcel => 'Parcel', OrderKind.mart => 'Mart' };
  bool get active => status == JobStatus.toStore || status == JobStatus.atStore || status == JobStatus.delivering || status == JobStatus.arrived;
}

/// A finished trip in Earnings (E4 / E4d).
class CompletedDelivery {
  const CompletedDelivery({
    required this.id,
    required this.day, // "Wed 23 Sep"
    required this.time, // "10:12"
    required this.store,
    required this.dropoff,
    required this.km,
    required this.minutes,
    required this.fee,
    this.tip = 0,
    this.bonus = 0,
    this.cash = false,
    this.rating = 5,
    this.kind = OrderKind.food,
  });
  final String id, day, time, store, dropoff;
  final double km;
  final int minutes;
  final double fee, tip, bonus;
  final bool cash;
  final int rating;
  final OrderKind kind;
  double get total => fee + tip + bonus;
}

enum NoticeKind { order, earnings, account }

class DriverNotice {
  DriverNotice({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.time,
    this.unread = true,
    this.icon = Icons.notifications_none_rounded,
  });
  final String id;
  final NoticeKind kind;
  final String title, body, time;
  final IconData icon;
  bool unread;
}

enum PayoutStatus { paid, processing, scheduled }

class Payout {
  const Payout({required this.date, required this.amount, required this.period, required this.status, this.method = 'ABA ••• 4821', this.trips = 0, this.cashOut = false});
  final String date; // "Tue 22 Sep"
  final double amount;
  final String period; // "14 – 20 Sep"
  final PayoutStatus status;
  final String method;
  final int trips;
  final bool cashOut;
}

enum DocStatus { verified, expiring, inReview, expired }

class DriverDocument {
  DriverDocument({required this.name, required this.number, required this.expires, required this.status, required this.icon});
  final String name; // English key: "Driving licence"
  final String number; // "DL-0081 2345"
  String expires; // "12 Oct 2026"
  DocStatus status;
  final IconData icon;
}

class Vehicle {
  Vehicle({required this.type, required this.make, required this.model, required this.year, required this.color, required this.plate});
  String type, make, model, color, plate;
  int year;
}
