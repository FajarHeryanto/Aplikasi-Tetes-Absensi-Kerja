import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models.dart';
import '../rules.dart';
import '../services.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class LeaveFormScreen extends StatefulWidget {
  const LeaveFormScreen({super.key, required this.store, required this.user});

  final AppStore store;
  final AppUser user;

  @override
  State<LeaveFormScreen> createState() => _LeaveFormScreenState();
}

class _LeaveFormScreenState extends State<LeaveFormScreen> {
  final _reason = TextEditingController();
  final _device = DeviceService();

  LeaveType _type = LeaveType.annual;
  late DateTime _start;
  late DateTime _end;
  String? _attachment;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day + 1);
    // Kalau besok hari libur, mulai dari hari kerja berikutnya.
    while (!isWorkday(_start)) {
      _start = DateTime(_start.year, _start.month, _start.day + 1);
    }
    _end = _start;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = dayOf(DateTime.now());
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _start, end: _end),
      firstDate: DateTime(now.year, now.month, now.day - 7),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Pilih tanggal',
      saveText: 'Simpan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _start = dayOf(picked.start);
      _end = dayOf(picked.end);
      _error = null;
    });
  }

  Future<void> _attach() async {
    try {
      final path = await _device.pickAttachment();
      if (path == null) return;
      final name = await widget.store.keepPhoto(path);
      if (mounted) setState(() => _attachment = name);
    } on DeviceProblem catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.store.requestLeave(
        user: widget.user,
        type: _type,
        start: _start,
        end: _end,
        reason: _reason.text,
        attachment: _attachment,
      );
      if (!mounted) return;
      showNote(context, 'Pengajuan terkirim. Tunggu keputusan HRD.');
      Navigator.pop(context);
    } on Rejected catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = workdays(_start, _end);
    final left = widget.store.leaveLeft(widget.user, _start.year);
    final annual = _type == LeaveType.annual;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Ajukan izin'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
        children: [
          SegmentedButton<LeaveType>(
            showSelectedIcon: false,
            segments: [
              for (final t in LeaveType.values)
                ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _error = null;
            }),
            style: SegmentedButton.styleFrom(
              backgroundColor: T.surface,
              selectedBackgroundColor: T.orange,
              selectedForegroundColor: T.ink,
              foregroundColor: T.muted,
              side: const BorderSide(color: T.line),
              textStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Panel(
            onTap: _pickDates,
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: T.orange),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dateRange(_start, _end), style: T.h2),
                      const SizedBox(height: 3),
                      Text(
                        annual
                            ? '$days hari kerja · sisa cuti $left hari'
                            : '$days hari kerja · tidak mengurangi cuti',
                        style: T.tiny,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: T.faint),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reason,
            minLines: 3,
            maxLines: 5,
            maxLength: 200,
            style: T.body,
            decoration: const InputDecoration(
              hintText: 'Alasan pengajuan',
              alignLabelWithHint: true,
            ),
          ),
          if (!annual) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: _attach,
              icon: Icon(
                _attachment == null
                    ? Icons.attach_file_rounded
                    : Icons.check_circle_rounded,
                size: 20,
                color: _attachment == null ? T.text : T.lime,
              ),
              label: Text(
                _attachment != null
                    ? 'Lampiran siap'
                    : _type == LeaveType.sick
                    ? 'Lampirkan surat dokter'
                    : 'Tambah lampiran (opsional)',
              ),
            ),
            if (widget.store.demo && _attachment == null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(
                    () => _attachment = Attendance.sampleSelfie,
                  ),
                  child: const Text('Pakai lampiran contoh'),
                ),
              ),
          ],
          const SizedBox(height: 14),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: T.redText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: T.small.copyWith(color: T.redText),
                    ),
                  ),
                ],
              ),
            ),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(_sending ? 'Mengirim…' : 'Kirim pengajuan'),
          ),
        ],
      ),
    );
  }
}
