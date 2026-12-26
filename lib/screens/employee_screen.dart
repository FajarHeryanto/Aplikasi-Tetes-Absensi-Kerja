import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../gloo.dart';
import '../models.dart';
import '../rules.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'attendance_screen.dart';
import 'leave_form_screen.dart';

class EmployeeScreen extends StatefulWidget {
  const EmployeeScreen({super.key, required this.store, required this.user});

  final AppStore store;
  final AppUser user;

  @override
  State<EmployeeScreen> createState() => _EmployeeScreenState();
}

class _EmployeeScreenState extends State<EmployeeScreen> {
  final _gloo = Gloo(shape: GlooShape.corner)..fade = 0.5;
  final _scroll = ScrollController();

  AppStore get _store => widget.store;
  AppUser get _user => widget.user;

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

  Future<void> _open(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final top = MediaQuery.paddingOf(context).top;
    final history = _store.history(_user.id);
    final leaves = _store.leavesOf(_user.id);
    final month = history
        .where((a) => a.checkIn.year == now.year && a.checkIn.month == now.month)
        .toList();
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: GlooLayer(gloo: _gloo, centerY: top + 40)),
          ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(24, top + 24, 24, 48),
            children: [
              ScreenTitle(
                'Halo,\n${_user.firstName}',
                note: longDate(now),
                action: IconButton(
                  tooltip: 'Keluar',
                  style: IconButton.styleFrom(
                    backgroundColor: T.surface,
                    side: const BorderSide(color: T.line),
                    minimumSize: const Size(44, 44),
                  ),
                  onPressed: _store.signOut,
                  icon: const Icon(Icons.logout_rounded, size: 19),
                ),
              ),
              _todayCard(now),
              const SectionTitle('Izin dan cuti'),
              _leaveCard(now),
              for (final l in leaves)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LeaveSummary(leave: l),
                      if (l.status == LeaveStatus.pending)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => _store.cancelLeave(l),
                            child: const Text('Batalkan pengajuan'),
                          ),
                        ),
                    ],
                  ),
                ),
              SectionTitle(
                'Riwayat absen',
                trailing: Text(
                  '${month.length} hadir · ${month.where((a) => a.late).length} terlambat',
                  style: T.tiny,
                ),
              ),
              if (history.isEmpty) const EmptyNote('Belum ada riwayat absen.'),
              for (final a in history) _historyRow(a),
            ],
          ),
        ],
      ),
    );
  }

  Widget _todayCard(DateTime now) {
    final a = _store.today(_user.id, now);
    final leave = _store.leaveOn(_user.id, now);
    final office = _store.office;
    final String status;
    final String? button;
    if (leave != null) {
      status = 'Kamu tercatat ${leave.type.label.toLowerCase()} hari ini.';
      button = null;
    } else if (a == null) {
      status = !isWorkday(now) && !_store.demo
          ? 'Hari Minggu bukan hari kerja.'
          : 'Jam masuk ${clockOf(office.startMinute)}, toleransi '
                '${office.tolerance} menit.';
      button = _store.demo || isWorkday(now) ? 'Check-in sekarang' : null;
    } else if (a.checkOut == null) {
      status = 'Sudah check-in. Selamat bekerja!';
      button = 'Check-out';
    } else {
      status = 'Absen hari ini sudah lengkap.';
      button = null;
    }
    return Panel(
      border: button == null ? T.line : T.orange.withValues(alpha: 0.55),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Hari ini', style: T.h2)),
              if (a != null) attendancePill(a),
              if (leave != null) Pill(leave.type.label, T.pink),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _clockBox('Masuk', a == null ? null : clock(a.checkIn)),
              const SizedBox(width: 10),
              _clockBox(
                'Pulang',
                a?.checkOut == null ? null : clock(a!.checkOut!),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(status, style: T.small),
          if (button != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _open(
                AttendanceScreen(
                  store: _store,
                  user: _user,
                  checkOut: a != null,
                ),
              ),
              icon: const Icon(Icons.location_on_rounded, size: 20),
              label: Text(button),
            ),
          ],
        ],
      ),
    );
  }

  Widget _clockBox(String label, String? value) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: T.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: T.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: T.tiny),
          const SizedBox(height: 4),
          Text(
            value ?? '--.--',
            style: TextStyle(
              fontSize: 26,
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              color: value == null ? T.faint : T.text,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _leaveCard(DateTime now) {
    final left = _store.leaveLeft(_user, now.year);
    return Panel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$left',
                      style: const TextStyle(
                        fontSize: 34,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.6,
                        color: T.lime,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text('hari', style: T.small),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Sisa cuti ${now.year}', style: T.tiny),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(118, 48),
            ),
            onPressed: () =>
                _open(LeaveFormScreen(store: _store, user: _user)),
            child: const Text('Ajukan'),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(Attendance a) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: T.bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: T.line),
          ),
          child: Text(
            '${a.checkIn.day}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: T.text,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                longDate(a.checkIn),
                style: T.small.copyWith(
                  color: T.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${clock(a.checkIn)} – '
                '${a.checkOut == null ? 'belum pulang' : clock(a.checkOut!)}'
                '  ·  ${formatDistance(a.distance)}',
                style: T.tiny,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        attendancePill(a),
      ],
    ),
  );
}
