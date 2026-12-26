// Bentuk data Tetes. Setiap kelas bisa disimpan sebagai JSON.
enum Role { employee, hrd }

/// Hasil tinjauan HRD untuk absen yang ditandai.
enum Review { none, pending, valid, invalid }

enum LeaveType {
  annual('Cuti'),
  permit('Izin'),
  sick('Sakit');

  const LeaveType(this.label);
  final String label;
}

enum LeaveStatus {
  pending('Menunggu'),
  approved('Disetujui'),
  rejected('Ditolak'),
  cancelled('Dibatalkan');

  const LeaveStatus(this.label);
  final String label;
}

typedef Json = Map<String, dynamic>;

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    this.quota = 12,
    this.selfieConsent = false,
  });

  final String id;
  final String name;
  final String email;

  /// Hanya untuk data demo. Saat memakai Supabase, kata sandi tidak disimpan
  /// di aplikasi.
  String password;
  final Role role;
  final int quota;
  bool selfieConsent;

  String get firstName => name.split(' ').first;

  Json toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'password': password,
    'role': role.name,
    'quota': quota,
    'consent': selfieConsent,
  };

  factory AppUser.fromJson(Json j) => AppUser(
    id: j['id'] as String,
    name: j['name'] as String,
    email: j['email'] as String,
    password: j['password'] as String,
    role: Role.values.byName(j['role'] as String),
    quota: j['quota'] as int,
    selfieConsent: j['consent'] as bool,
  );
}

class Attendance {
  Attendance({
    required this.id,
    required this.userId,
    required this.deviceId,
    required this.checkIn,
    required this.distance,
    required this.accuracy,
    required this.late,
    required this.flags,
    required this.review,
    required this.simulated,
    this.selfie,
    this.checkOut,
  });

  final String id;
  final String userId;
  final String deviceId;
  final DateTime checkIn;
  final double distance;
  final double accuracy;
  final bool late;

  /// Alasan absen ini ditandai mencurigakan. Kosong berarti aman.
  final List<String> flags;
  Review review;
  final bool simulated;

  /// Nama file selfie, atau [sampleSelfie], atau null kalau sudah dihapus.
  String? selfie;
  DateTime? checkOut;

  static const sampleSelfie = 'contoh';

  Json toJson() => {
    'id': id,
    'userId': userId,
    'deviceId': deviceId,
    'checkIn': checkIn.toIso8601String(),
    'distance': distance,
    'accuracy': accuracy,
    'late': late,
    'flags': flags,
    'review': review.name,
    'simulated': simulated,
    'selfie': selfie,
    'checkOut': checkOut?.toIso8601String(),
  };

  factory Attendance.fromJson(Json j) => Attendance(
    id: j['id'] as String,
    userId: j['userId'] as String,
    deviceId: j['deviceId'] as String,
    checkIn: DateTime.parse(j['checkIn'] as String),
    distance: (j['distance'] as num).toDouble(),
    accuracy: (j['accuracy'] as num).toDouble(),
    late: j['late'] as bool,
    flags: List<String>.from(j['flags'] as List),
    review: Review.values.byName(j['review'] as String),
    simulated: j['simulated'] as bool,
    selfie: j['selfie'] as String?,
    checkOut: _date(j['checkOut']),
  );
}

/// Percobaan absen yang ditolak.
class Attempt {
  Attempt({
    required this.userId,
    required this.time,
    required this.distance,
    required this.reason,
  });

  final String userId;
  final DateTime time;
  final double distance;
  final String reason;

  Json toJson() => {
    'userId': userId,
    'time': time.toIso8601String(),
    'distance': distance,
    'reason': reason,
  };

  factory Attempt.fromJson(Json j) => Attempt(
    userId: j['userId'] as String,
    time: DateTime.parse(j['time'] as String),
    distance: (j['distance'] as num).toDouble(),
    reason: j['reason'] as String,
  );
}

class LeaveRequest {
  LeaveRequest({
    required this.id,
    required this.userId,
    required this.type,
    required this.start,
    required this.end,
    required this.reason,
    required this.createdAt,
    this.attachment,
    this.status = LeaveStatus.pending,
    this.note,
  });

  final String id;
  final String userId;
  final LeaveType type;
  final DateTime start;
  final DateTime end;
  final String reason;
  final DateTime createdAt;
  final String? attachment;
  LeaveStatus status;

  /// Alasan HRD saat menolak.
  String? note;

  Json toJson() => {
    'id': id,
    'userId': userId,
    'type': type.name,
    'start': start.toIso8601String(),
    'end': end.toIso8601String(),
    'reason': reason,
    'createdAt': createdAt.toIso8601String(),
    'attachment': attachment,
    'status': status.name,
    'note': note,
  };

  factory LeaveRequest.fromJson(Json j) => LeaveRequest(
    id: j['id'] as String,
    userId: j['userId'] as String,
    type: LeaveType.values.byName(j['type'] as String),
    start: DateTime.parse(j['start'] as String),
    end: DateTime.parse(j['end'] as String),
    reason: j['reason'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    attachment: j['attachment'] as String?,
    status: LeaveStatus.values.byName(j['status'] as String),
    note: j['note'] as String?,
  );
}

class Office {
  const Office({
    this.lat = -6.1754,
    this.lng = 106.8272,
    this.radius = 100,
    this.startMinute = 8 * 60,
    this.endMinute = 17 * 60,
    this.tolerance = 15,
  });

  final double lat;
  final double lng;
  final double radius;
  final int startMinute;
  final int endMinute;
  final int tolerance;

  Office copyWith({double? lat, double? lng, double? radius, int? tolerance}) =>
      Office(
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        radius: radius ?? this.radius,
        startMinute: startMinute,
        endMinute: endMinute,
        tolerance: tolerance ?? this.tolerance,
      );

  Json toJson() => {
    'lat': lat,
    'lng': lng,
    'radius': radius,
    'startMinute': startMinute,
    'endMinute': endMinute,
    'tolerance': tolerance,
  };

  factory Office.fromJson(Json j) => Office(
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    radius: (j['radius'] as num).toDouble(),
    startMinute: j['startMinute'] as int,
    endMinute: j['endMinute'] as int,
    tolerance: j['tolerance'] as int,
  );
}

/// Satu hasil pembacaan lokasi.
class Fix {
  const Fix({
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.fake,
    this.simulated = false,
  });

  final double lat;
  final double lng;
  final double accuracy;

  /// true kalau iPhone melaporkan lokasi ini hasil simulasi.
  final bool fake;

  /// true kalau lokasi dipilih dari mode demo.
  final bool simulated;
}
