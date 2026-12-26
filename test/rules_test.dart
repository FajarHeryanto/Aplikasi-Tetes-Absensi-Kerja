import 'package:flutter_test/flutter_test.dart';
import 'package:tetes/models.dart';
import 'package:tetes/rules.dart';

const office = Office();

Fix at(double meters, {double accuracy = 10, bool fake = false}) => Fix(
  lat: office.lat + meters / 111195,
  lng: office.lng,
  accuracy: accuracy,
  fake: fake,
);

Attendance record(String user, String device, DateTime time) => Attendance(
  id: '$user$time',
  userId: user,
  deviceId: device,
  checkIn: time,
  distance: 10,
  accuracy: 10,
  late: false,
  flags: const [],
  review: Review.none,
  simulated: true,
);

void main() {
  final now = DateTime(2026, 12, 28, 8);

  group('Lokasi', () {
    test('di dalam radius diterima', () {
      expect(checkGate(at(95), office), Gate.ok);
    });
    test('di luar radius ditolak', () {
      expect(checkGate(at(105), office), Gate.outside);
      expect(checkGate(at(7200), office), Gate.outside);
    });
    test('lokasi palsu ditolak walaupun di kantor', () {
      expect(checkGate(at(0, fake: true), office), Gate.fake);
    });
    test('GPS yang tidak tepat diminta mencoba lagi', () {
      expect(checkGate(at(10, accuracy: 80), office), Gate.inaccurate);
    });
  });

  group('Tanda mencurigakan', () {
    List<String> flags(List<Attendance> a, [List<Attempt> t = const []]) =>
        findFlags(
          userId: 'budi',
          deviceId: 'hp1',
          now: now,
          attendances: a,
          attempts: t,
        );

    test('absen pertama tidak ditandai', () => expect(flags([]), isEmpty));
    test('satu HP dipakai dua akun', () {
      expect(flags([record('sari', 'hp1', now)]), hasLength(1));
    });
    test('HP baru', () {
      final old = now.subtract(const Duration(days: 1));
      expect(flags([record('budi', 'hp2', old)]), hasLength(1));
      expect(flags([record('budi', 'hp1', old)]), isEmpty);
    });
    test('baru saja mencoba dari tempat jauh', () {
      Attempt far(int minutes) => Attempt(
        userId: 'budi',
        time: now.subtract(Duration(minutes: minutes)),
        distance: 7200,
        reason: 'Di luar radius',
      );
      expect(flags([], [far(5)]), hasLength(1));
      expect(flags([], [far(30)]), isEmpty);
    });
  });

  test('toleransi terlambat 15 menit', () {
    expect(isLate(DateTime(2026, 12, 28, 8, 15), office), isFalse);
    expect(isLate(DateTime(2026, 12, 28, 8, 16), office), isTrue);
  });

  test('hari Minggu tidak dihitung', () {
    expect(workdays(DateTime(2026, 12, 25), DateTime(2026, 12, 28)), 3);
  });

  group('Pengajuan', () {
    final user = AppUser(
      id: 'budi',
      name: 'Budi',
      email: 'b',
      password: 'p',
      role: Role.employee,
      quota: 2,
    );
    String? problem(
      LeaveType type,
      int from,
      int to, {
      bool file = false,
      List<LeaveRequest> leaves = const [],
    }) => leaveProblem(
      user: user,
      type: type,
      start: DateTime(2027, 1, from),
      end: DateTime(2027, 1, to),
      reason: 'Acara keluarga',
      hasAttachment: file,
      leaves: leaves,
    );

    test('cuti tidak boleh melebihi saldo', () {
      expect(problem(LeaveType.annual, 4, 5), isNull);
      expect(problem(LeaveType.annual, 4, 6), contains('Sisa cuti'));
    });
    test('sakit wajib memakai surat dokter', () {
      expect(problem(LeaveType.sick, 4, 4), contains('surat dokter'));
      expect(problem(LeaveType.sick, 4, 4, file: true), isNull);
    });
    test('tanggal bentrok ditolak', () {
      final other = LeaveRequest(
        id: '1',
        userId: 'budi',
        type: LeaveType.permit,
        start: DateTime(2027, 1, 5),
        end: DateTime(2027, 1, 5),
        reason: 'x',
        createdAt: now,
      );
      expect(problem(LeaveType.permit, 4, 6, leaves: [other]), contains('bentrok'));
      other.status = LeaveStatus.rejected;
      expect(problem(LeaveType.permit, 4, 6, leaves: [other]), isNull);
    });
  });
}
