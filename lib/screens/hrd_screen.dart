import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../gloo.dart';
import '../models.dart';
import '../rules.dart';
import '../services.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class HrdScreen extends StatefulWidget {
  const HrdScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<HrdScreen> createState() => _HrdScreenState();
}

class _HrdScreenState extends State<HrdScreen> {
  final _gloo = Gloo(shape: GlooShape.corner, tint: GlooTint.berry)
    ..fade = 0.5;
  final _scroll = ScrollController();

  int _tab = 0;
  bool _locating = false;

  AppStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _gloo.scroll = _scroll.offset * 0.5);
  }

  @override
  void dispose() {
    _gloo.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _goTab(int i) {
    setState(() => _tab = i);
    _gloo.scroll = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final leaveCount = _store.pendingLeaves.length;
    final reviewCount = _store.toReview.length;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: GlooLayer(gloo: _gloo, centerY: top + 40)),
          ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(24, top + 24, 24, 40),
            children: switch (_tab) {
              0 => _today(),
              1 => _leaves(),
              _ => _settings(),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTab,
        destinations: [
          NavigationDestination(
            icon: _badge(const Icon(Icons.today_rounded), reviewCount),
            label: 'Absensi',
          ),
          NavigationDestination(
            icon: _badge(const Icon(Icons.event_available_rounded), leaveCount),
            label: 'Pengajuan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }

  Widget _badge(Widget icon, int count) => Badge(
    isLabelVisible: count > 0,
    backgroundColor: T.pink,
    textColor: Colors.white,
    label: Text('$count'),
    child: icon,
  );

  // ---- Absensi -------------------------------------------------------------

  List<Widget> _today() {
    final now = DateTime.now();
    final staff = _store.employees;
    final present = [
      for (final u in staff)
        if (_store.today(u.id, now) case final a?) a,
    ];
    final late = present.where((a) => a.late).length;
    final away = staff.where((u) => _store.leaveOn(u.id, now) != null).length;
    final missing = staff.length - present.length - away;
    final review = _store.toReview;
    return [
      ScreenTitle('Absensi\nhari ini', note: longDate(now)),
      Row(
        children: [
          StatBox(present.length - late, 'Tepat waktu', T.lime),
          StatBox(late, 'Telat', T.amber),
          StatBox(away, 'Izin', T.pink),
          StatBox(missing < 0 ? 0 : missing, 'Belum absen', T.faint),
        ],
      ),
      SectionTitle(
        'Perlu ditinjau',
        trailing: review.isEmpty ? null : Pill('${review.length}', T.amber),
      ),
      if (review.isEmpty)
        const EmptyNote(
          'Tidak ada absen mencurigakan saat ini.',
          icon: Icons.verified_rounded,
        ),
      for (final a in review) _reviewPanel(a),
      const SectionTitle('Semua karyawan'),
      for (final u in staff) _staffPanel(u, now),
    ];
  }

  Widget _staffPanel(AppUser u, DateTime now) {
    final a = _store.today(u.id, now);
    final leave = _store.leaveOn(u.id, now);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [T.pink, T.violet],
              ),
            ),
            child: Text(
              u.name.substring(0, 1),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.name,
                  style: T.small.copyWith(
                    color: T.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a == null
                      ? 'Belum check-in'
                      : 'Masuk ${clock(a.checkIn)} · '
                            '${formatDistance(a.distance)}',
                  style: T.tiny,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (leave != null)
            Pill(leave.type.label, T.pink)
          else if (a != null)
            attendancePill(a)
          else
            const Pill('Belum', T.faint),
        ],
      ),
    );
  }

  Widget _reviewPanel(Attendance a) {
    final u = _store.userById(a.userId);
    final initial = u.name.substring(0, 1);
    return Panel(
      accent: T.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(u.name, style: T.h2)),
              const Pill('Ditinjau', T.amber, icon: Icons.flag_rounded),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${longDate(a.checkIn)} · ${clock(a.checkIn)}',
            style: T.tiny,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              PhotoBox(
                store: _store,
                name: a.selfie,
                initial: initial,
                label: 'Selfie absen',
              ),
              const SizedBox(width: 12),
              PhotoBox(
                store: _store,
                name: null,
                initial: initial,
                label: 'Foto profil',
              ),
            ],
          ),
          const SizedBox(height: 6),
          InfoRow('Jarak ke kantor', formatDistance(a.distance)),
          InfoRow('Akurasi GPS', '± ${a.accuracy.round()} m'),
          InfoRow(
            'Sumber lokasi',
            a.simulated ? 'Contoh (demo)' : 'GPS asli',
            color: a.simulated ? T.amber : T.lime,
          ),
          const SizedBox(height: 16),
          for (final f in a.flags)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.flag_rounded, size: 15, color: T.amber),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(f, style: T.small.copyWith(color: T.text))),
                ],
              ),
            ),
          const SizedBox(height: 10),
          DecideRow(
            no: 'Tidak sah',
            yes: 'Sah',
            onNo: () => _store.decideAttendance(a, valid: false),
            onYes: () => _store.decideAttendance(a, valid: true),
          ),
        ],
      ),
    );
  }

  // ---- Pengajuan -----------------------------------------------------------

  List<Widget> _leaves() {
    final pending = _store.pendingLeaves;
    final done =
        _store.leaves.where((l) => l.status != LeaveStatus.pending).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [
      const ScreenTitle('Izin dan\ncuti'),
      SectionTitle(
        'Menunggu keputusan',
        trailing: pending.isEmpty ? null : Pill('${pending.length}', T.amber),
      ),
      if (pending.isEmpty)
        const EmptyNote(
          'Semua pengajuan sudah diputuskan.',
          icon: Icons.verified_rounded,
        ),
      for (final l in pending)
        Panel(
          accent: T.amber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LeaveSummary(leave: l, title: _store.userById(l.userId).name),
              if (l.type == LeaveType.annual)
                InfoRow(
                  'Sisa cuti setelah ini',
                  '${_store.leaveLeft(_store.userById(l.userId), l.start.year) - workdays(l.start, l.end)} hari',
                ),
              if (l.attachment != null) ...[
                const SizedBox(height: 14),
                PhotoBox(
                  store: _store,
                  name: l.attachment,
                  initial: '+',
                  label: 'Lampiran',
                  size: 84,
                ),
              ],
              const SizedBox(height: 16),
              DecideRow(
                no: 'Tolak',
                yes: 'Setujui',
                onNo: () => _reject(l),
                onYes: () => _store.approveLeave(l),
              ),
            ],
          ),
        ),
      if (done.isNotEmpty) const SectionTitle('Sudah diputuskan'),
      for (final l in done)
        Panel(
          child: LeaveSummary(leave: l, title: _store.userById(l.userId).name),
        ),
    ];
  }

  Future<void> _reject(LeaveRequest l) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (note != null) await _store.rejectLeave(l, note);
  }

  // ---- Pengaturan ----------------------------------------------------------

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    String message;
    try {
      final fix = await DeviceService().locate();
      if (fix.fake) {
        message = 'Lokasi ini hasil simulasi, jadi tidak disimpan.';
      } else if (fix.accuracy > maxAccuracy) {
        message = 'Sinyal GPS belum cukup tepat. Coba lagi di tempat terbuka.';
      } else {
        await _store.setOffice(
          _store.office.copyWith(lat: fix.lat, lng: fix.lng),
        );
        message = 'Titik kantor dipindahkan ke lokasimu sekarang.';
      }
    } on DeviceProblem catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _locating = false);
    showNote(context, message);
  }

  Future<void> _reset() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus semua data?'),
        content: const Text(
          'Absen, foto, dan pengajuan di HP ini akan dihapus dan diganti data '
          'awal. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: T.redText),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (sure == true) await _store.reset();
  }

  List<Widget> _settings() {
    final o = _store.office;
    return [
      const ScreenTitle('Pengaturan'),
      Panel(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mode demo', style: T.h2),
                  const SizedBox(height: 4),
                  Text(
                    _store.demo
                        ? 'Memakai lokasi contoh dan foto contoh.'
                        : 'Memakai GPS dan kamera asli.',
                    style: T.tiny,
                  ),
                ],
              ),
            ),
            Switch(value: _store.demo, onChanged: _store.setDemo),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Titik kantor', style: T.h2),
            const SizedBox(height: 4),
            Text(
              '${o.lat.toStringAsFixed(5)}, ${o.lng.toStringAsFixed(5)}',
              style: T.tiny,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _locating ? null : _useMyLocation,
              icon: const Icon(Icons.my_location_rounded, size: 19),
              label: Text(_locating ? 'Mencari…' : 'Pakai lokasi saya'),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Text('Radius', style: T.h2)),
                Pill('${o.radius.round()} m', T.orange),
              ],
            ),
            Slider(
              value: o.radius,
              min: 50,
              max: 500,
              divisions: 9,
              label: '${o.radius.round()} m',
              onChanged: (v) => _store.setOffice(o.copyWith(radius: v)),
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Jam kerja', style: T.h2),
            const SizedBox(height: 4),
            Text(
              'Senin–Sabtu · ${clockOf(o.startMinute)}–${clockOf(o.endMinute)}',
              style: T.tiny,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Text('Toleransi terlambat', style: T.h2)),
                Pill('${o.tolerance} menit', T.orange),
              ],
            ),
            Slider(
              value: o.tolerance.toDouble(),
              max: 60,
              divisions: 12,
              label: '${o.tolerance} menit',
              onChanged: (v) =>
                  _store.setOffice(o.copyWith(tolerance: v.round())),
            ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      OutlinedButton.icon(
        onPressed: _reset,
        icon: const Icon(Icons.restart_alt_rounded, size: 20),
        label: const Text('Kembalikan data awal'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: _store.signOut,
        icon: const Icon(Icons.logout_rounded, size: 19),
        label: const Text('Keluar'),
      ),
    ];
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_note.text.trim().isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }
    Navigator.pop(context, _note.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tolak pengajuan'),
    content: TextField(
      controller: _note,
      autofocus: true,
      maxLength: 200,
      style: T.body,
      decoration: InputDecoration(hintText: 'Alasan', errorText: _error),
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(foregroundColor: T.muted),
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: T.redText),
        onPressed: _submit,
        child: const Text('Tolak'),
      ),
    ],
  );
}
