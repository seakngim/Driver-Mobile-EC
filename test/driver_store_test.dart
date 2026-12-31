import 'package:flutter_test/flutter_test.dart';
import 'package:red_ant_driver/data/driver_store.dart';
import 'package:red_ant_driver/data/mock_data.dart';
import 'package:red_ant_driver/data/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('formatting', () {
    test('money', () {
      expect(money(3.25), r'$3.25');
      expect(money(2318.4), r'$2,318.40');
      expect(money(-1.5), r'−$1.50');
    });
    test('khr rounds to 50 riel', () => expect(khr(38.5), '157,850 KHR'));
    test('times', () {
      expect(mmss(25), '0:25');
      expect(hhmmss(const Duration(hours: 2, minutes: 14, seconds: 36)), '02:14:36');
      expect(hm(const Duration(hours: 5, minutes: 45)), '5h 45m');
      expect(km(3.2), '3.2 km');
    });
  });

  group('today matches Figma D1', () {
    final s = DriverStore.instance;
    test('6 trips · \$31.00 + \$5.50 + \$2.00 = \$38.50', () {
      expect(s.tripsToday, 6);
      expect(s.deliveryFeesToday, closeTo(31.00, 0.001));
      expect(s.tipsToday, closeTo(5.50, 0.001));
      expect(s.bonusToday, closeTo(2.00, 0.001));
      expect(s.earningsToday, closeTo(38.50, 0.001));
    });
  });

  group('order flow', () {
    test('accept → pickup → deliver → complete adds the trip to today', () {
      final s = DriverStore.instance;
      final before = s.earningsToday;
      final trips = s.tripsToday;
      final job = s.available.first;
      s.accept(job.id);
      expect(s.current?.id, job.id);
      expect(job.status, JobStatus.toStore);
      s.arriveAtStore();
      s.pickedUp();
      s.arrivedAtCustomer();
      expect(job.status, JobStatus.arrived);
      s.completeDelivery();
      expect(job.status, JobStatus.delivered);
      expect(s.tripsToday, trips + 1);
      expect(s.earningsToday, closeTo(before + job.earnings, 0.001));
      s.clearCurrent();
      expect(s.current, isNull);
    });

    test('reject keeps the reason', () {
      final s = DriverStore.instance;
      final job = s.available[1];
      s.reject(job.id, 'Too far');
      expect(job.status, JobStatus.rejected);
      expect(job.rejectReason, 'Too far');
    });
  });

  group('shift', () {
    test('break then end shift', () {
      final s = DriverStore.instance;
      s.takeBreak(15);
      expect(s.shift, ShiftState.onBreak);
      expect(s.breakLeft.inMinutes, inInclusiveRange(14, 15));
      s.endBreak();
      expect(s.shift, ShiftState.on);
      s.endShift();
      expect(s.shift, ShiftState.off);
      s.startShift();
      expect(s.online, isTrue);
    });
  });

  test('mock documents: one licence expiring', () {
    expect(Mock.documents().where((d) => d.status == DocStatus.expiring).length, 1);
  });
}
