// Semua aturan Tetes ada di sini, tanpa kode tampilan, supaya mudah diuji
// dan nanti mudah dipindahkan ke server.
import 'dart:math' as math;

import 'models.dart';

const maxAccuracy = 50.0;
const farDistance = 5000.0;
const farWindow = Duration(minutes: 10);
const selfieRetention = Duration(days: 30);

enum Gate { ok, outside, fake, inaccurate }

/// Jarak dua titik di permukaan bumi dalam meter (rumus haversine).
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const earth = 6371000.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earth * math.asin(math.min(1.0, math.sqrt(a)));
}

double distanceToOffice(Fix fix, Office office) =>
    distanceMeters(fix.lat, fix.lng, office.lat, office.lng);

/// Menentukan boleh tidaknya absen dari lokasi ini.
Gate checkGate(Fix fix, Office office) {
  if (fix.fake) return Gate.fake;
  final distance = distanceToOffice(fix, office);
  // Jelas di luar kantor walaupun GPS-nya kurang tepat.
  if (distance - fix.accuracy > office.radius) return Gate.outside;
  if (fix.accuracy > maxAccuracy) return Gate.inaccurate;
  if (distance > office.radius) return Gate.outside;
  return Gate.ok;
}

String gateMessage(Gate gate, double distance, Office office) => switch (gate) {
  Gate.ok => 'Kamu berada di area kantor.',
  Gate.outside =>
    'Kamu ${formatDistance(distance)} dari kantor. '
        'Batasnya ${office.radius.round()} m.',
  Gate.fake => 'iPhone melaporkan lokasi ini hasil simulasi, bukan GPS asli.',
  Gate.inaccurate =>
    'Sinyal GPS belum cukup tepat. Mendekatlah ke jendela, pastikan '
        '"Lokasi Akurat" aktif, lalu coba lagi.',
};

String formatDistance(double m) => m < 1000
    ? '${m.round()} m'
    : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

bool sameDay(DateTime a, DateTime b) => dayOf(a) == dayOf(b);

/// Hari kerja: Senin sampai Sabtu.
bool isWorkday(DateTime t) => t.weekday != DateTime.sunday;

bool isLate(DateTime t, Office office) =>
    t.hour * 60 + t.minute > office.startMinute + office.tolerance;

/// Mencari tanda mencurigakan. Absen tetap disimpan, HRD yang memutuskan.
List<String> findFlags({
  required String userId,
  required String deviceId,
  required DateTime now,
  required List<Attendance> attendances,
  required List<Attempt> attempts,
}) {
  final flags = <String>[];
  if (attendances.any(
    (a) =>
        a.deviceId == deviceId &&
        a.userId != userId &&
        sameDay(a.checkIn, now),
  )) {
    flags.add('HP ini sudah dipakai akun lain hari ini');
  }
  final mine = attendances.where((a) => a.userId == userId);
  if (mine.isNotEmpty && !mine.any((a) => a.deviceId == deviceId)) {
    flags.add('Absen dari HP yang belum pernah dipakai');
  }
  for (final a in attempts.reversed) {
    final age = now.difference(a.time);
    if (a.userId == userId &&
        a.distance > farDistance &&
        !age.isNegative &&
        age <= farWindow) {
      flags.add(
        'Mencoba absen ${formatDistance(a.distance)} dari kantor '
        '${age.inMinutes < 1 ? 'kurang dari 1' : age.inMinutes} menit sebelumnya',
      );
      break;
    }
  }
  return flags;
}

/// Jumlah hari kerja dari [start] sampai [end], termasuk keduanya.
int workdays(DateTime start, DateTime end) {
  var count = 0;
  var d = dayOf(start);
  final last = dayOf(end);
  while (!d.isAfter(last)) {
    if (isWorkday(d)) count++;
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return count;
}

bool _isActive(LeaveRequest l) =>
    l.status == LeaveStatus.pending || l.status == LeaveStatus.approved;

/// Hari cuti pada [year] milik satu karyawan.
int leaveDays(
  List<LeaveRequest> leaves,
  String userId,
  int year, {
  bool includePending = false,
}) {
  var total = 0;
  for (final l in leaves) {
    if (l.userId != userId ||
        l.type != LeaveType.annual ||
        l.start.year != year) {
      continue;
    }
    if (l.status == LeaveStatus.approved ||
        (includePending && l.status == LeaveStatus.pending)) {
      total += workdays(l.start, l.end);
    }
  }
  return total;
}

/// Mengembalikan pesan kesalahan, atau null kalau pengajuan boleh dikirim.
String? leaveProblem({
  required AppUser user,
  required LeaveType type,
  required DateTime start,
  required DateTime end,
  required String reason,
  required bool hasAttachment,
  required List<LeaveRequest> leaves,
}) {
  if (end.isBefore(start)) return 'Tanggal selesai mendahului tanggal mulai.';
  if (start.year != end.year) {
    return 'Buat pengajuan terpisah untuk setiap tahun.';
  }
  final days = workdays(start, end);
  if (days == 0) return 'Tanggal yang dipilih bukan hari kerja.';
  if (reason.trim().length < 5) return 'Tulis alasan minimal 5 huruf.';
  if (type == LeaveType.sick && !hasAttachment) return 'Lampirkan surat dokter.';
  final clash = leaves.any(
    (l) =>
        l.userId == user.id &&
        _isActive(l) &&
        !dayOf(l.start).isAfter(dayOf(end)) &&
        !dayOf(l.end).isBefore(dayOf(start)),
  );
  if (clash) return 'Tanggal ini bentrok dengan pengajuan lain.';
  if (type == LeaveType.annual) {
    final left =
        user.quota - leaveDays(leaves, user.id, start.year, includePending: true);
    if (days > left) return 'Sisa cuti $left hari, kamu mengajukan $days hari.';
  }
  return null;
}
