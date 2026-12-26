const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _days = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

String _two(int n) => n.toString().padLeft(2, '0');

String clock(DateTime t) => '${_two(t.hour)}.${_two(t.minute)}';

String clockOf(int minutes) => '${_two(minutes ~/ 60)}.${_two(minutes % 60)}';

String shortDate(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';

String longDate(DateTime t) => '${_days[t.weekday - 1]}, ${shortDate(t)}';

String dateRange(DateTime a, DateTime b) =>
    a == b ? shortDate(a) : '${shortDate(a)} – ${shortDate(b)}';
