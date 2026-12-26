import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../gloo.dart';
import '../models.dart';
import '../rules.dart';
import '../services.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Step { choose, locating, rejected, selfie, saving, done }

/// Layar check-in dan check-out: lokasi diperiksa dulu, baru selfie.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    super.key,
    required this.store,
    required this.user,
    required this.checkOut,
  });

  final AppStore store;
  final AppUser user;
  final bool checkOut;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _gloo = Gloo(tint: GlooTint.berry);
  final _device = DeviceService();

  late _Step _step;
  Fix? _fix;
  String _message = '';
  bool _canOpenSettings = false;
  Attendance? _result;

  AppStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _step = _store.demo ? _Step.choose : _Step.locating;
    if (!_store.demo) {
      _gloo.shape = GlooShape.ring;
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
    }
  }

  @override
  void dispose() {
    _gloo.dispose();
    super.dispose();
  }

  Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  /// Lokasi contoh, digeser ke utara sejauh [meters] dari titik kantor.
  Fix _sample(double meters, {double accuracy = 12, bool fake = false}) => Fix(
    lat: _store.office.lat + meters / 111195,
    lng: _store.office.lng,
    accuracy: accuracy,
    fake: fake,
    simulated: true,
  );

  Future<void> _locate({Fix? sample}) async {
    setState(() => _step = _Step.locating);
    _gloo.morph(GlooShape.ring, to: GlooTint.berry);
    try {
      final started = DateTime.now();
      final fix = sample ?? await _device.locate();
      final spent = DateTime.now().difference(started).inMilliseconds;
      if (spent < 1300) await _wait(1300 - spent);
      if (!mounted) return;
      final gate = await _store.tryGate(widget.user, fix);
      if (!mounted) return;
      if (gate != Gate.ok) {
        final d = distanceToOffice(fix, _store.office);
        return _reject(gateMessage(gate, d, _store.office));
      }
      _fix = fix;
      if (widget.checkOut) return await _save();
      HapticFeedback.lightImpact();
      _gloo.morph(GlooShape.blob, to: GlooTint.candy);
      setState(() => _step = _Step.selfie);
    } on DeviceProblem catch (e) {
      _reject(e.message, settings: e.openSettings);
    }
  }

  void _reject(String message, {bool settings = false}) {
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    _gloo.burst();
    setState(() {
      _message = message;
      _canOpenSettings = settings;
      _step = _Step.rejected;
    });
  }

  Future<bool> _askConsent() async {
    if (widget.user.selfieConsent) return true;
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 22),
                decoration: BoxDecoration(
                  color: T.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text('Izin menyimpan selfie', style: T.h1),
              const SizedBox(height: 12),
              const Text(
                'Selfie dipakai sebagai bukti kehadiran dan hanya bisa dilihat '
                'olehmu dan HRD. Fotonya dihapus otomatis setelah 30 hari.',
                style: T.small,
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Saya setuju'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Tidak sekarang'),
              ),
            ],
          ),
        ),
      ),
    );
    if (agreed != true) return false;
    await _store.giveSelfieConsent(widget.user);
    return true;
  }

  Future<void> _selfie({required bool sample}) async {
    if (!await _askConsent() || !mounted) return;
    if (sample) return _save(selfie: Attendance.sampleSelfie);
    try {
      final path = await _device.takeSelfie();
      if (path == null || !mounted) return;
      final name = await _store.keepPhoto(path);
      if (!mounted) return;
      await _save(selfie: name);
    } on DeviceProblem catch (e) {
      _reject(e.message, settings: e.openSettings);
    }
  }

  Future<void> _save({String? selfie}) async {
    setState(() => _step = _Step.saving);
    _gloo.morph(GlooShape.ring, to: GlooTint.berry);
    try {
      var fix = _fix!;
      // Dengan GPS asli, lokasi dibaca ulang setelah selfie.
      if (selfie != null && !fix.simulated) fix = await _device.locate();
      final result = widget.checkOut
          ? await _store.checkOut(widget.user, fix)
          : await _store.checkIn(widget.user, fix, selfie!);
      await _wait(800);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _gloo.morph(GlooShape.check, to: GlooTint.good);
      setState(() {
        _result = result;
        _step = _Step.done;
      });
    } on Rejected catch (e) {
      _reject(e.message);
    } on DeviceProblem catch (e) {
      _reject(e.message, settings: e.openSettings);
    }
  }

  void _retry() {
    if (_store.demo) {
      _gloo.morph(GlooShape.blob, to: GlooTint.berry);
      setState(() => _step = _Step.choose);
    } else {
      _locate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final busy = _step == _Step.locating || _step == _Step.saving;
    final verb = widget.checkOut ? 'Check-out' : 'Check-in';
    final r = _result;
    final (title, note) = switch (_step) {
      _Step.choose => (
        'Pilih\nlokasi',
        'Mode demo memakai lokasi contoh, bukan GPS.',
      ),
      _Step.locating => ('Mencari\nlokasi', 'Tetap di tempat sebentar'),
      _Step.rejected => ('$verb\nditolak', _message),
      _Step.selfie => ('Ambil\nselfie', 'Lokasi cocok. Pastikan wajahmu jelas.'),
      _Step.saving => ('Menyimpan\nabsen', 'Sebentar ya'),
      _Step.done => (
        '$verb\nberhasil',
        r == null
            ? ''
            : widget.checkOut
            ? 'Hati-hati di jalan!'
            : r.late
            ? 'Tercatat terlambat.'
            : 'Tepat waktu, mantap.',
      ),
    };
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: GlooLayer(gloo: _gloo, centerY: top + 190)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Tutup',
                          style: IconButton.styleFrom(
                            backgroundColor: T.surface,
                            side: const BorderSide(color: T.line),
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: busy ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                        const Spacer(),
                        if (_store.demo) const Pill('DEMO', T.amber),
                      ],
                    ),
                    const SizedBox(height: 300),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              liveRegion: true,
                              child: Text(title, style: T.display),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              note,
                              style: T.small.copyWith(
                                fontSize: 15,
                                color: _step == _Step.rejected
                                    ? T.redText
                                    : T.muted,
                              ),
                            ),
                            if (r != null && !widget.checkOut) ...[
                              const SizedBox(height: 18),
                              _receipt(r),
                            ],
                          ],
                        ),
                      ),
                    ),
                    ..._actions(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receipt(Attendance a) => Panel(
    accent: a.flags.isEmpty ? T.lime : T.amber,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Rincian absen', style: T.h2)),
            attendancePill(a),
          ],
        ),
        InfoRow('Jam masuk', clock(a.checkIn)),
        InfoRow('Jarak ke kantor', formatDistance(a.distance)),
        InfoRow('Akurasi GPS', '± ${a.accuracy.round()} m'),
        if (a.flags.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Akan ditinjau HRD',
            style: TextStyle(
              color: T.amber,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          for (final f in a.flags)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.flag_rounded, size: 15, color: T.amber),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(f, style: T.small)),
                ],
              ),
            ),
        ],
      ],
    ),
  );

  List<Widget> _actions() {
    const gap = SizedBox(height: 10);
    return switch (_step) {
      _Step.choose => [
        FilledButton.icon(
          onPressed: () => _locate(sample: _sample(24)),
          icon: const Icon(Icons.business_rounded, size: 20),
          label: const Text('Di kantor'),
        ),
        gap,
        OutlinedButton(
          onPressed: () => _locate(sample: _sample(400)),
          child: const Text('400 m dari kantor'),
        ),
        gap,
        OutlinedButton(
          onPressed: () => _locate(sample: _sample(7200)),
          child: const Text('7 km dari kantor'),
        ),
        gap,
        OutlinedButton(
          onPressed: () => _locate(sample: _sample(10, fake: true)),
          child: const Text('Memakai GPS palsu'),
        ),
      ],
      _Step.rejected => [
        if (_canOpenSettings) ...[
          FilledButton(
            onPressed: _device.openSettings,
            child: const Text('Buka Pengaturan'),
          ),
          gap,
        ],
        OutlinedButton(onPressed: _retry, child: const Text('Coba lagi')),
      ],
      _Step.selfie => [
        FilledButton.icon(
          onPressed: () => _selfie(sample: false),
          icon: const Icon(Icons.photo_camera_rounded, size: 20),
          label: const Text('Buka kamera'),
        ),
        if (_store.demo) ...[
          gap,
          OutlinedButton(
            onPressed: () => _selfie(sample: true),
            child: const Text('Pakai foto contoh'),
          ),
        ],
      ],
      _Step.done => [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: T.lime),
          onPressed: () => Navigator.pop(context),
          child: const Text('Selesai'),
        ),
      ],
      _ => const [],
    };
  }
}
