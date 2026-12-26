import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

/// Kartu dasar. Semua isi layar memakai bentuk ini supaya seragam.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.border,
    this.accent,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final Color? border;

  /// Garis tipis berwarna di tepi kiri, untuk menandai kartu penting.
  final Color? accent;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final a = accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: T.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border ?? T.line),
              gradient: a == null
                  ? null
                  : LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [a.withValues(alpha: 0.13), Colors.transparent],
                      stops: const [0, 0.45],
                    ),
            ),
            // Tinggi kartu mengikuti isinya; garis aksen menyesuaikan.
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Padding(padding: padding, child: child),
                if (a != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 3,
                    child: ColoredBox(color: a),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Label status. Selalu memakai teks, tidak hanya warna.
class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(icon == null ? 11 : 8, 6, 11, 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.1,
          ),
        ),
      ],
    ),
  );
}

Pill attendancePill(Attendance a) => switch (a.review) {
  Review.pending => const Pill('Ditinjau', T.amber, icon: Icons.flag_rounded),
  Review.invalid => const Pill('Tidak sah', T.redText, icon: Icons.block_rounded),
  _ => a.late
      ? const Pill('Terlambat', T.amber, icon: Icons.schedule_rounded)
      : const Pill('Hadir', T.lime, icon: Icons.check_rounded),
};

Pill leavePill(LeaveStatus s) => switch (s) {
  LeaveStatus.pending => const Pill('Menunggu', T.amber),
  LeaveStatus.approved => const Pill('Disetujui', T.lime),
  LeaveStatus.rejected => const Pill('Ditolak', T.redText),
  LeaveStatus.cancelled => const Pill('Dibatalkan', T.faint),
};

/// Judul besar di puncak layar, dengan tombol di kanannya.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key, this.note, this.action});

  final String text;
  final String? note;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: T.display),
              if (note != null) ...[
                const SizedBox(height: 10),
                Text(note!, style: T.small),
              ],
            ],
          ),
        ),
        if (action != null) Padding(padding: const EdgeInsets.only(top: 4), child: action!),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 12),
    child: Row(
      children: [
        Expanded(child: Text(text, style: T.h2)),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key, this.icon = Icons.inbox_rounded});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      children: [
        Icon(icon, color: T.faint, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: T.small)),
      ],
    ),
  );
}

/// Angka besar dengan keterangan kecil, dipakai di ringkasan HRD.
class StatBox extends StatelessWidget {
  const StatBox(this.value, this.label, this.color, {super.key});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      height: 96,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.fromLTRB(11, 12, 6, 10),
      decoration: BoxDecoration(
        color: T.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: T.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 30,
              height: 1,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.4,
              color: color,
            ),
          ),
          Text(label, style: T.tiny, maxLines: 2),
        ],
      ),
    ),
  );
}

/// Foto tersimpan. Untuk data demo, tampil inisial nama.
class PhotoBox extends StatelessWidget {
  const PhotoBox({
    super.key,
    required this.store,
    required this.name,
    required this.initial,
    required this.label,
    this.size = 96,
  });

  final AppStore store;
  final String? name;
  final String initial;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final file = store.photo(name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            width: size,
            height: size,
            child: file != null
                ? Image.file(file, fit: BoxFit.cover, semanticLabel: label)
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [T.pink, T.violet],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 7),
        Text(label, style: T.tiny),
      ],
    );
  }
}

/// Baris kiri-kanan di dalam kartu.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: T.small),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: T.small.copyWith(
              color: color ?? T.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class LeaveSummary extends StatelessWidget {
  const LeaveSummary({super.key, required this.leave, this.title});

  final LeaveRequest leave;
  final String? title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(title ?? leave.type.label, style: T.h2)),
          leavePill(leave.status),
        ],
      ),
      const SizedBox(height: 5),
      Text(
        title == null
            ? dateRange(leave.start, leave.end)
            : '${leave.type.label} · ${dateRange(leave.start, leave.end)}',
        style: T.small,
      ),
      const SizedBox(height: 10),
      Text(leave.reason, style: T.body),
      if (leave.note != null) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: T.redText.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Alasan HRD: ${leave.note}',
            style: T.small.copyWith(color: T.redText),
          ),
        ),
      ],
    ],
  );
}

/// Dua tombol sejajar: menolak di kiri, menyetujui di kanan.
class DecideRow extends StatelessWidget {
  const DecideRow({
    super.key,
    required this.no,
    required this.yes,
    required this.onNo,
    required this.onYes,
    this.yesColor = T.lime,
  });

  final String no;
  final String yes;
  final VoidCallback onNo;
  final VoidCallback onYes;
  final Color yesColor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: T.redText,
            side: const BorderSide(color: T.line, width: 1.2),
          ),
          onPressed: onNo,
          child: Text(no),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: yesColor,
          ),
          onPressed: onYes,
          child: Text(yes),
        ),
      ),
    ],
  );
}

void showNote(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
