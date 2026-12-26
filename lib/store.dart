// Penyimpanan data Tetes. Versi ini menyimpan semuanya di HP supaya aplikasi
// langsung bisa dicoba. Nanti isi kelas ini diganti dengan Supabase, sehingga
// aturan absen diperiksa di server.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'rules.dart';

class Rejected implements Exception {
  const Rejected(this.message);
  final String message;
}

class AppStore extends ChangeNotifier {
  AppStore._(this._prefs, this._folder);

  static const _key = 'tetes_v1';

  final SharedPreferences _prefs;
  final Directory _folder;

  List<AppUser> users = [];
  List<Attendance> attendances = [];
  List<Attempt> attempts = [];
  List<LeaveRequest> leaves = [];
  Office office = const Office();
  String deviceId = '';

  /// Lokasi dan foto contoh, supaya aplikasi bisa dicoba dari mana saja.
  bool demo = true;
  AppUser? current;

  /// [folder] hanya diisi saat pengujian.
  static Future<AppStore> load({Directory? folder}) async {
    final store = AppStore._(
      await SharedPreferences.getInstance(),
      folder ?? await getApplicationDocumentsDirectory(),
    );
    final raw = store._prefs.getString(_key);
    if (raw == null) {
      store._seed();
    } else {
      try {
        store._read(jsonDecode(raw) as Json);
      } catch (e) {
        debugPrint('Data lama tidak terbaca, memakai data awal: $e');
        store._seed();
      }
    }
    await store._deleteOldSelfies();
    await store._save();
    return store;
  }

  // ---- Akun ----------------------------------------------------------------

  AppUser? findUser(String email) {
    final e = email.trim().toLowerCase();
    for (final u in users) {
      if (u.email == e) return u;
    }
    return null;
  }

  AppUser? verify(String email, String password) {
    final u = findUser(email);
    return u != null && u.password == password ? u : null;
  }

  void signIn(AppUser user) {
    current = user;
    notifyListeners();
  }

  void signOut() {
    current = null;
    notifyListeners();
  }

  Future<void> changePassword(AppUser user, String password) {
    user.password = password;
    return _commit();
  }

  Future<void> giveSelfieConsent(AppUser user) {
    user.selfieConsent = true;
    return _commit();
  }

  AppUser userById(String id) => users.firstWhere((u) => u.id == id);

  List<AppUser> get employees =>
      users.where((u) => u.role == Role.employee).toList();

  // ---- Absensi -------------------------------------------------------------

  Attendance? today(String userId, DateTime now) {
    for (final a in attendances) {
      if (a.userId == userId && sameDay(a.checkIn, now)) return a;
    }
    return null;
  }

  List<Attendance> history(String userId) =>
      attendances.where((a) => a.userId == userId).toList()
        ..sort((a, b) => b.checkIn.compareTo(a.checkIn));

  List<Attendance> get toReview =>
      attendances.where((a) => a.review == Review.pending).toList()
        ..sort((a, b) => b.checkIn.compareTo(a.checkIn));

  LeaveRequest? leaveOn(String userId, DateTime day) {
    final d = dayOf(day);
    for (final l in leaves) {
      if (l.userId == userId &&
          l.status == LeaveStatus.approved &&
          !d.isBefore(dayOf(l.start)) &&
          !d.isAfter(dayOf(l.end))) {
        return l;
      }
    }
    return null;
  }

  /// Memeriksa lokasi. Kalau ditolak, percobaannya dicatat.
  Future<Gate> tryGate(AppUser user, Fix fix) async {
    final gate = checkGate(fix, office);
    if (gate == Gate.outside || gate == Gate.fake) {
      attempts.add(
        Attempt(
          userId: user.id,
          time: DateTime.now(),
          distance: distanceToOffice(fix, office),
          reason: gate == Gate.fake ? 'Lokasi palsu' : 'Di luar radius',
        ),
      );
      await _commit();
    }
    return gate;
  }

  Future<Attendance> checkIn(AppUser user, Fix fix, String selfie) async {
    final now = DateTime.now();
    if (today(user.id, now) != null) {
      throw const Rejected('Kamu sudah check-in hari ini.');
    }
    if (leaveOn(user.id, now) != null) {
      throw const Rejected('Hari ini kamu tercatat izin atau cuti.');
    }
    if (!fix.simulated && !isWorkday(now)) {
      throw const Rejected('Hari Minggu bukan hari kerja.');
    }
    // Lokasi diperiksa ulang tepat sebelum disimpan.
    final gate = await tryGate(user, fix);
    final distance = distanceToOffice(fix, office);
    if (gate != Gate.ok) throw Rejected(gateMessage(gate, distance, office));

    final flags = findFlags(
      userId: user.id,
      deviceId: deviceId,
      now: now,
      attendances: attendances,
      attempts: attempts,
    );
    final result = Attendance(
      id: _newId(),
      userId: user.id,
      deviceId: deviceId,
      checkIn: now,
      distance: distance,
      accuracy: fix.accuracy,
      late: isLate(now, office),
      flags: flags,
      review: flags.isEmpty ? Review.none : Review.pending,
      simulated: fix.simulated,
      selfie: selfie,
    );
    attendances.add(result);
    await _commit();
    return result;
  }

  Future<Attendance> checkOut(AppUser user, Fix fix) async {
    final now = DateTime.now();
    final a = today(user.id, now);
    if (a == null) throw const Rejected('Kamu belum check-in hari ini.');
    if (a.checkOut != null) throw const Rejected('Kamu sudah check-out.');
    final gate = await tryGate(user, fix);
    if (gate != Gate.ok) {
      throw Rejected(
        gateMessage(gate, distanceToOffice(fix, office), office),
      );
    }
    a.checkOut = now;
    await _commit();
    return a;
  }

  Future<void> decideAttendance(Attendance a, {required bool valid}) {
    a.review = valid ? Review.valid : Review.invalid;
    return _commit();
  }

  // ---- Izin dan cuti -------------------------------------------------------

  List<LeaveRequest> leavesOf(String userId) =>
      leaves.where((l) => l.userId == userId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<LeaveRequest> get pendingLeaves =>
      leaves.where((l) => l.status == LeaveStatus.pending).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  int leaveLeft(AppUser user, int year) =>
      user.quota - leaveDays(leaves, user.id, year);

  Future<void> requestLeave({
    required AppUser user,
    required LeaveType type,
    required DateTime start,
    required DateTime end,
    required String reason,
    String? attachment,
  }) async {
    final problem = leaveProblem(
      user: user,
      type: type,
      start: start,
      end: end,
      reason: reason,
      hasAttachment: attachment != null,
      leaves: leaves,
    );
    if (problem != null) throw Rejected(problem);
    leaves.add(
      LeaveRequest(
        id: _newId(),
        userId: user.id,
        type: type,
        start: dayOf(start),
        end: dayOf(end),
        reason: reason.trim(),
        createdAt: DateTime.now(),
        attachment: attachment,
      ),
    );
    await _commit();
  }

  Future<void> cancelLeave(LeaveRequest l) => _decide(l, LeaveStatus.cancelled);

  Future<void> approveLeave(LeaveRequest l) => _decide(l, LeaveStatus.approved);

  Future<void> rejectLeave(LeaveRequest l, String note) {
    if (note.trim().isEmpty) {
      throw const Rejected('Alasan penolakan wajib diisi.');
    }
    l.note = note.trim();
    return _decide(l, LeaveStatus.rejected);
  }

  Future<void> _decide(LeaveRequest l, LeaveStatus status) async {
    if (l.status != LeaveStatus.pending) return;
    l.status = status;
    await _commit();
  }

  // ---- Pengaturan ----------------------------------------------------------

  Future<void> setOffice(Office value) {
    office = value;
    return _commit();
  }

  Future<void> setDemo(bool value) {
    demo = value;
    return _commit();
  }

  Future<void> reset() async {
    for (final a in attendances) {
      await _deletePhoto(a.selfie);
    }
    for (final l in leaves) {
      await _deletePhoto(l.attachment);
    }
    final keep = deviceId;
    _seed();
    deviceId = keep;
    current = null;
    await _commit();
  }

  // ---- Foto ----------------------------------------------------------------

  /// Menyalin foto ke folder aplikasi dan mengembalikan nama filenya.
  Future<String> keepPhoto(String path) async {
    final name = '${_newId()}.jpg';
    await File(path).copy('${_folder.path}/$name');
    return name;
  }

  File? photo(String? name) {
    if (name == null || name == Attendance.sampleSelfie) return null;
    final f = File('${_folder.path}/$name');
    return f.existsSync() ? f : null;
  }

  Future<void> _deletePhoto(String? name) async {
    final f = photo(name);
    if (f != null) await f.delete();
  }

  Future<void> _deleteOldSelfies() async {
    final limit = DateTime.now().subtract(selfieRetention);
    for (final a in attendances) {
      if (a.selfie != null && a.checkIn.isBefore(limit)) {
        await _deletePhoto(a.selfie);
        a.selfie = null;
      }
    }
  }

  // ---- Simpan dan baca -----------------------------------------------------

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(99999)}';

  Future<void> _commit() async {
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    await _prefs.setString(
      _key,
      jsonEncode({
        'users': [for (final u in users) u.toJson()],
        'attendances': [for (final a in attendances) a.toJson()],
        'attempts': [for (final a in attempts) a.toJson()],
        'leaves': [for (final l in leaves) l.toJson()],
        'office': office.toJson(),
        'deviceId': deviceId,
        'demo': demo,
      }),
    );
  }

  void _read(Json j) {
    List<R> list<R>(String key, R Function(Json) parse) => [
      for (final e in j[key] as List) parse(e as Json),
    ];
    users = list('users', AppUser.fromJson);
    attendances = list('attendances', Attendance.fromJson);
    attempts = list('attempts', Attempt.fromJson);
    leaves = list('leaves', LeaveRequest.fromJson);
    office = Office.fromJson(j['office'] as Json);
    deviceId = j['deviceId'] as String;
    demo = j['demo'] as bool;
  }

  /// Data awal. Semua nama di sini fiktif.
  void _seed() {
    deviceId = 'hp-${_newId()}';
    demo = true;
    office = const Office();
    attempts = [];
    AppUser user(String id, String name, String email, Role role) => AppUser(
      id: id,
      name: name,
      email: email,
      password: 'tetes123',
      role: role,
    );
    users = [
      user('budi', 'Budi Santoso', 'budi@tetes.demo', Role.employee),
      user('sari', 'Sari Wijaya', 'sari@tetes.demo', Role.employee),
      user('dimas', 'Dimas Pratama', 'dimas@tetes.demo', Role.employee),
      user('rina', 'Rina Kartika', 'hrd@tetes.demo', Role.hrd),
    ];
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
    attendances = [
      for (var d = 1; d <= 7; d++)
        if (isWorkday(at(d, 8, 0)))
          Attendance(
            id: 'awal-$d',
            userId: 'budi',
            deviceId: deviceId,
            checkIn: at(d, d == 3 ? 8 : 7, d == 3 ? 27 : 44 + d),
            checkOut: at(d, 17, 2 + d),
            distance: 18.0 + d * 4,
            accuracy: 9,
            late: d == 3,
            flags: const [],
            review: Review.none,
            simulated: true,
            selfie: Attendance.sampleSelfie,
          ),
      Attendance(
        id: 'awal-sari',
        userId: 'sari',
        deviceId: 'hp-lain',
        checkIn: at(0, 7, 52),
        distance: 64,
        accuracy: 22,
        late: false,
        flags: const ['Absen dari HP yang belum pernah dipakai'],
        review: Review.pending,
        simulated: true,
        selfie: Attendance.sampleSelfie,
      ),
    ];
    final start = _nextWorkday(now);
    leaves = [
      LeaveRequest(
        id: 'awal-izin',
        userId: 'sari',
        type: LeaveType.permit,
        start: start,
        end: start,
        reason: 'Mengurus perpanjangan KTP di kelurahan.',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }

  static DateTime _nextWorkday(DateTime now) {
    var d = DateTime(now.year, now.month, now.day + 1);
    while (!isWorkday(d)) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }
}
