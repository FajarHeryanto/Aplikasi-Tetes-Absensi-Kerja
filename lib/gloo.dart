// Animasi cair Tetes.
//
// Ada 24 tetesan dengan tiga tugas:
//   badan   - gumpalan besar di layar masuk dan di sudut kanan atas
//   inti    - enam angka kode, yang lalu menjadi cincin, bola, dan centang
//   percik  - butiran kecil yang terlempar lalu jatuh
// Saat pindah halaman, air bah naik menutup layar lalu surut. Halaman diganti
// tepat ketika layar tertutup penuh.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum GlooShape { blob, corner, ring, orb, burst, check }

/// Tiga warna satu bahan: tepi, badan, dan lipatan.
class GlooTint {
  const GlooTint(this.edge, this.skin, this.core);
  final Color edge;
  final Color skin;
  final Color core;

  static const candy = GlooTint(Color(0xFF9A22FF), T.pink, Color(0xFFFF7A14));
  static const berry = GlooTint(
    Color(0xFF3566FF),
    Color(0xFFD62FE0),
    Color(0xFF7A24FF),
  );
  static const bad = GlooTint(Color(0xFFB3082C), T.red, Color(0xFFFF6A3D));
  static const good = GlooTint(
    Color(0xFF18C7D8),
    Color(0xFF2BF59A),
    Color(0xFFD9F53A),
  );

  static GlooTint lerp(GlooTint a, GlooTint b, double t) => GlooTint(
    Color.lerp(a.edge, b.edge, t)!,
    Color.lerp(a.skin, b.skin, t)!,
    Color.lerp(a.core, b.core, t)!,
  );
}

class _Ball {
  Offset p = Offset.zero;
  Offset v = Offset.zero;
  double r = 0;

  /// Setengah panjang tetesan ke arah memanjangnya.
  Offset h = Offset.zero;

  /// 0 berujung bulat seperti kapsul, 1 lonjong seperti telur.
  double egg = 1;
}

/// Air bah: naik menutup layar selama [_rise], diam sebentar, lalu surut.
class _Flood {
  _Flood(this.up, this.covered);

  static const rise = 0.52;
  static const hold = 0.09;
  static const drain = 0.66;

  final bool up;
  final VoidCallback covered;
  final Completer<void> done = Completer<void>();
  double age = 0;
  bool swapped = false;

  double get surut => ((age - rise - hold) / drain).clamp(0.0, 1.0).toDouble();
}

class Gloo extends ChangeNotifier {
  Gloo({this.tint = GlooTint.candy, this.shape = GlooShape.blob})
    : _want = tint,
      _cornered = shape == GlooShape.corner;

  static const _body = 8;
  static const _core = 6;
  static const _spray = 10;
  /// Tetesan badan yang menggantung di tepi air saat surut.
  static const _drips = [3, 1, 5];
  /// Kelengketan tetesan kecil, dalam piksel.
  static const sticky = 4.2;
  static const count = _body + _core + _spray;

  static ui.FragmentProgram? _program;

  /// Dipanggil sekali di main(). Kalau gagal, bentuknya tetap digambar,
  /// hanya tanpa kilau.
  static Future<void> load() async {
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/gloo.frag');
    } catch (e) {
      debugPrint('Shader tidak bisa dimuat: $e');
    }
  }

  final List<_Ball> _balls = List.generate(count, (_) => _Ball());
  final math.Random _rnd = math.Random(7);

  GlooShape shape;
  GlooTint tint;
  GlooTint _want;
  Size size = Size.zero;
  double time = 0;

  /// Titik tengah bentuk utama, dalam piksel layar.
  Offset center = Offset.zero;

  /// Ikut bergeser saat isi layar digulir.
  double scroll = 0;

  /// Mengikuti pengaturan "Kurangi Gerakan" di iPhone.
  bool calm = false;

  /// Kepekatan gambar. Di layar isi dibuat lebih redup supaya teks terbaca.
  double fade = 1;

  /// Letak tetesan angka OTP yang sudah terisi.
  List<Offset> digits = const [];
  double digitRadius = 20;

  /// Badan sedang tinggal di sudut kanan atas, bukan di tengah.
  bool _cornered;

  bool _placed = false;
  double _fuse = -1;
  int _nextSpray = 0;
  _Flood? _flood;
  final List<bool> _flying = List.filled(_core, false);

  bool get flooding => _flood != null;

  double get _unit => math.min(size.width, 460.0);
  double _range(double a, double b) => a + (b - a) * _rnd.nextDouble();

  /// Letak dan ukuran tetesan angka ke-[i], untuk menggambar angkanya.
  (Offset, double) digitAt(int i) {
    final b = _balls[_body + i];
    return (b.p, b.r / digitRadius);
  }

  // ---- Perintah dari layar -------------------------------------------------

  void morph(GlooShape next, {GlooTint? to}) {
    if (next == GlooShape.blob) _cornered = false;
    if (next == GlooShape.corner) _cornered = true;
    // Bentuk di tengah tumbuh dari gumpalan yang sedang ada di sana.
    if (_isCenter(next) && !_isCenter(shape) && digits.isEmpty) _gather();
    if (next == GlooShape.check && !calm) _splash(center, 9, 180, 420);
    shape = next;
    _fuse = -1;
    if (to != null) _want = to;
    notifyListeners();
  }

  static bool _isCenter(GlooShape s) =>
      s != GlooShape.blob && s != GlooShape.corner;

  void _gather() {
    for (var i = 0; i < _core; i++) {
      final a = i / _core * math.pi * 2;
      final b = _balls[_body + i];
      b.p = center + Offset(math.cos(a), math.sin(a)) * (_unit * 0.05);
      b.v = Offset(math.cos(a), math.sin(a)) * 240;
      b.r = math.max(b.r, _unit * 0.03);
    }
  }

  /// Melempar satu tetesan dari [from] ke kotak angka nomor [index].
  void shoot(int index, Offset from) {
    if (calm || index >= _core) return;
    final b = _balls[_body + index];
    b.p = from;
    b.v = Offset(_range(-50, 50), -260);
    b.r = digitRadius * 0.35;
    b.h = Offset.zero;
    _flying[index] = true;
    // Sisa cairan yang tertinggal di tombol.
    _spill(from, Offset(_range(-50, 50), 60), 5);
    _spill(from, Offset(_range(-90, 90), 10), 3.8);
  }

  /// Menjatuhkan tetesan angka yang dihapus.
  void drop(Offset from) {
    if (calm) return;
    for (var i = 0; i < 3; i++) {
      _spill(from, Offset(_range(-90, 90), _range(-140, 10)), _range(3, 7));
    }
  }

  void burst() {
    _want = GlooTint.bad;
    if (!_isCenter(shape)) _gather();
    shape = GlooShape.burst;
    // Bola memerah dulu sesaat, baru pecah.
    _fuse = calm ? -1 : 0.24;
    notifyListeners();
  }

  /// Air naik ([up]) atau turun menutup layar. [covered] dipanggil saat layar
  /// tertutup penuh, di situlah halaman diganti. Selesai ketika air surut.
  Future<void> flood({
    required bool up,
    required GlooShape next,
    required GlooTint to,
    required VoidCallback covered,
  }) {
    void swap() {
      covered();
      digits = const [];
      shape = next;
      _cornered = next == GlooShape.corner;
      _want = to;
      _fuse = -1;
      for (var i = _body; i < count; i++) {
        _balls[i].r = 0;
      }
      _placed = false;
      notifyListeners();
    }

    if (calm || size.isEmpty) {
      swap();
      return Future<void>.value();
    }
    final f = _Flood(up, swap);
    _flood = f;
    return f.done.future;
  }

  // ---- Percikan ------------------------------------------------------------

  void _spill(Offset at, Offset v, double r) {
    final b = _balls[_body + _core + _nextSpray];
    _nextSpray = (_nextSpray + 1) % _spray;
    b
      ..p = at
      ..v = v
      ..r = r
      ..h = Offset.zero;
  }

  void _splash(Offset at, int n, double slow, double fast) {
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2 + _range(-0.3, 0.3);
      final s = _range(slow, fast);
      _spill(
        at + Offset(math.cos(a), math.sin(a)) * (_unit * 0.06),
        Offset(math.cos(a) * s, math.sin(a) * s - 90),
        _range(0.008, 0.020) * _unit,
      );
    }
  }

  void _explode() {
    for (var i = _body; i < count; i++) {
      final b = _balls[i];
      final a = (i - _body) * 2.399 + _range(-0.2, 0.2);
      final dir = Offset(math.cos(a), math.sin(a));
      final main = i < _body + _core;
      b
        ..p = center + dir * (_unit * (main ? 0.05 : 0.09))
        ..v = dir * _range(main ? 230 : 330, main ? 520 : 760) +
            const Offset(0, -150)
        ..r = _unit * (main ? _range(0.040, 0.062) : _range(0.014, 0.030))
        ..h = Offset.zero;
    }
    _kick(420);
  }

  /// Menggoyang badan, misalnya saat angka mendarat.
  void _kick(double power) {
    for (var i = 0; i < _body; i++) {
      final a = _range(0, math.pi * 2);
      _balls[i].v += Offset(math.cos(a), math.sin(a)) * (power * _range(0.4, 1));
    }
  }

  // ---- Titik tujuan --------------------------------------------------------

  Offset get _bodyCenter {
    final w = _unit;
    if (_cornered) return Offset(size.width - w * 0.01, w * 0.17 - scroll);
    return center - Offset(0, scroll);
  }

  (Offset, double) _bodyTarget(int i) {
    final w = _unit;
    // Setelah berhasil, gumpalan di sudut pergi supaya centang jadi pusat.
    if (_cornered && shape == GlooShape.check) {
      return (Offset(size.width + w * 0.3, -w * 0.3), w * 0.1);
    }
    if (!_cornered && _isCenter(shape)) return (center, 0);
    final base = w * (_cornered ? 0.30 : 0.325);
    final o = _bodyCenter;
    final t = time;
    if (i == 0) {
      // Isi utama, diam di dekat pusat.
      return (
        o + Offset(math.sin(t * 0.9), math.cos(t * 0.7)) * (base * 0.10),
        base * (0.60 + 0.05 * math.sin(t * 1.3)),
      );
    }
    final a = i * 2.399 + t * (i.isEven ? 0.42 : -0.34) + math.sin(t * 0.5 + i);
    if (i >= 6) {
      // Tonjolan kecil di permukaan.
      final d = base * (0.66 + 0.16 * math.sin(t * 1.1 + i * 2.1));
      return (
        o + Offset(math.cos(a) * d, math.sin(a) * d),
        base * (0.13 + 0.03 * math.sin(t * 1.7 + i)),
      );
    }
    final d = base * (0.46 + 0.20 * math.sin(t * 0.95 + i * 1.7));
    final r = base * (0.36 + 0.11 * math.sin(t * 1.25 + i * 2.3));
    return (o + Offset(math.cos(a) * d, math.sin(a) * d), r);
  }

  /// Tujuan tetesan inti: letak, radius, setengah panjang, dan lonjongnya.
  (Offset, double, Offset, double) _coreTarget(int i) {
    final w = _unit;
    final b = _balls[_body + i];
    if (i < digits.length) return (digits[i], digitRadius, Offset.zero, 1);
    switch (shape) {
      case GlooShape.blob:
      case GlooShape.corner:
        return (b.p, 0, Offset.zero, 1);
      case GlooShape.ring:
        final a = i / _core * math.pi * 2 + time * 2.1;
        final d = w * 0.195 * (1 + 0.05 * math.sin(time * 3.4));
        final u = Offset(math.cos(a), math.sin(a));
        return (
          center + u * d,
          w * 0.047,
          Offset(-u.dy, u.dx) * (w * 0.026),
          1,
        );
      case GlooShape.orb:
        final a = i / _core * math.pi * 2 + time * 3.2;
        final d = w * (0.024 + 0.005 * math.sin(time * 5 + i));
        return (
          center + Offset(math.cos(a), math.sin(a)) * d,
          w * 0.102,
          Offset.zero,
          1,
        );
      case GlooShape.check:
        final u = w * 0.19;
        final p = [
          center + Offset(-u * 0.88, u * 0.06),
          center + Offset(-u * 0.24, u * 0.62),
          center + Offset(u * 0.96, -u * 0.66),
        ];
        // Dua tetesan membentuk garis pendek, empat membentuk garis panjang.
        // Tetesan yang bertumpuk saling menebalkan, jadi radiusnya dikurangi.
        final short = i < 2;
        final from = short ? p[0] : p[1];
        final to = short ? p[1] : p[2];
        return (
          Offset.lerp(from, to, 0.5)!,
          w * 0.050 - sticky * math.log(short ? 2 : 4),
          (to - from) / 2,
          0,
        );
      case GlooShape.burst:
        return (b.p, b.r, Offset.zero, 1);
    }
  }

  // ---- Gerak ---------------------------------------------------------------

  void layout(Size next, Offset nextCenter) {
    size = next;
    center = nextCenter;
  }

  /// Dipecah dua langkah supaya pegasnya tetap stabil di 60 Hz.
  void tick(double dt) {
    if (size.isEmpty) return;
    _step(dt / 2);
    _step(dt / 2);
    notifyListeners();
  }

  void _step(double dt) {
    if (!calm) time += dt;
    tint = GlooTint.lerp(tint, _want, calm ? 1 : 1 - math.exp(-dt * 8));

    final f = _flood;
    if (f != null) {
      f.age += dt;
      if (!f.swapped && f.age >= _Flood.rise) {
        f.swapped = true;
        f.covered();
      }
      if (f.surut >= 1) {
        _flood = null;
        f.done.complete();
      }
    }

    final snap = calm || !_placed;
    for (var i = 0; i < _body; i++) {
      _moveBody(i, dt, snap);
    }
    if (_fuse >= 0) {
      _fuse -= dt;
      if (_fuse < 0) _explode();
    }
    final free = shape == GlooShape.burst;
    for (var i = 0; i < _core; i++) {
      if (free && i >= digits.length) {
        if (_fuse >= 0) {
          _hold(i, dt);
        } else {
          _fall(_balls[_body + i], dt, calm ? 9 : 1.1);
        }
      } else {
        _moveCore(i, dt, snap);
      }
    }
    for (var i = _body + _core; i < count; i++) {
      _fall(_balls[i], dt, calm ? 9 : 1.5);
    }
    _placed = true;
  }

  void _spring(_Ball b, Offset goal, double dt, double stiff, double damp) {
    b.v += ((goal - b.p) * stiff - b.v * damp) * dt;
    b.p += b.v * dt;
  }

  void _fall(_Ball b, double dt, double shrink) {
    if (b.r < 0.3) {
      b.r = 0;
      return;
    }
    b.v += Offset(0, 880 * dt);
    b.p += b.v * dt;
    b.r *= math.exp(-dt * shrink);
    if (b.p.dy > size.height + 60 || b.p.dy < -60) b.r = 0;
  }

  void _moveBody(int i, double dt, bool snap) {
    final b = _balls[i];
    final (goal, r) = _bodyTarget(i);
    final f = _flood;
    if (f != null && f.up && f.swapped && _cornered) {
      // Air yang surut ke atas meninggalkan tetesan yang menggantung, lalu
      // satu per satu tertarik ke sudut.
      final drip = _drips.indexOf(i);
      final release = drip < 0 ? 0.55 : 0.66 + 0.09 * drip;
      if (f.surut < release) {
        final (_, edge) = _floodEdges(f);
        final x = drip < 0 ? 0.80 : 0.52 + 0.17 * drip;
        final hang = drip < 0 ? -80.0 : 6 + (52 + 26 * drip) * f.surut;
        b
          ..p = Offset(size.width * x, edge + hang)
          ..v = Offset(0, -size.height * 0.9)
          ..r = _unit * (drip < 0 ? 0.10 : 0.062 - 0.008 * drip);
        return;
      }
    }
    if (snap) {
      b
        ..p = goal
        ..v = Offset.zero
        ..r = r;
      return;
    }
    _spring(b, goal, dt, 95, 9.5);
    b.r += (r - b.r) * (1 - math.exp(-dt * (r == 0 ? 22 : 8)));
  }

  void _hold(int i, double dt) {
    final b = _balls[_body + i];
    final a = i / _core * math.pi * 2 + time * 3.2;
    // Mengembang sedikit sebelum pecah.
    final d = _unit * (0.038 + 0.10 * (0.24 - _fuse));
    _spring(b, center + Offset(math.cos(a), math.sin(a)) * d, dt, 300, 26);
    b.r += (_unit * 0.10 - b.r) * (1 - math.exp(-dt * 12));
    b.h *= math.exp(-dt * 14);
  }

  void _moveCore(int i, double dt, bool snap) {
    final b = _balls[_body + i];
    final (goal, r, h, egg) = _coreTarget(i);
    if (snap) {
      b
        ..p = goal
        ..v = Offset.zero
        ..r = r
        ..h = h
        ..egg = egg;
      return;
    }
    final slot = i < digits.length;
    if (slot) {
      _spring(b, goal, dt, 250, 19);
      // Percikan kecil saat angka pertama kali sampai di kotaknya.
      if (_flying[i] && b.p.dy < goal.dy) {
        _flying[i] = false;
        for (var k = 0; k < 3; k++) {
          _spill(
            goal + Offset(_range(-8, 8), digitRadius * 0.6),
            Offset(_range(-110, 110), _range(-40, 90)),
            _range(3.2, 5.6),
          );
        }
        _kick(70);
      }
    } else {
      _spring(b, goal, dt, 170, 17);
    }
    b.r += (r - b.r) * (1 - math.exp(-dt * (slot ? 17 : 11)));
    b.h += (h - b.h) * (1 - math.exp(-dt * 12));
    b.egg += (egg - b.egg) * (1 - math.exp(-dt * 10));
  }

  /// Tepi atas dan bawah air saat ini.
  (double, double) _floodEdges(_Flood f) {
    final far = 90.0;
    final tall = size.height + far * 2;
    final a = (f.age / _Flood.rise).clamp(0.0, 1.0).toDouble();
    final z = f.surut;
    final fill = tall * (0.45 * a + 0.55 * a * a);
    final gone = tall * (1 - math.pow(1 - z, 1.45));
    return f.up
        ? (size.height + far - fill, size.height + far - gone)
        : (gone - far, fill - far);
  }

  /// Tetesan memanjang searah geraknya.
  Offset _stretch(_Ball b, double most) {
    final s = b.v * 0.030;
    final l = s.distance;
    final cap = b.r * most;
    return b.h + (l > cap ? s * (cap / l) : s);
  }
}

/// Lapisan gambar. Tidak menerima sentuhan, jadi boleh diletakkan di depan
/// maupun di belakang isi layar.
class GlooLayer extends StatefulWidget {
  const GlooLayer({super.key, required this.gloo, required this.centerY});

  final Gloo gloo;

  /// Jarak titik tengah bentuk dari tepi atas layar.
  final double centerY;

  @override
  State<GlooLayer> createState() => _GlooLayerState();
}

class _GlooLayerState extends State<GlooLayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _shader = Gloo._program?.fragmentShader();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      widget.gloo.tick(dt.clamp(0.0, 1 / 20).toDouble());
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.gloo.calm = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, box) {
            widget.gloo.layout(
              box.biggest,
              Offset(box.maxWidth * 0.5, widget.centerY),
            );
            return RepaintBoundary(
              child: CustomPaint(
                size: box.biggest,
                painter: _GlooPainter(widget.gloo, _shader),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GlooPainter extends CustomPainter {
  _GlooPainter(this.gloo, this.shader) : super(repaint: gloo);

  final Gloo gloo;
  final ui.FragmentShader? shader;

  @override
  void paint(Canvas canvas, Size size) {
    final f = gloo._flood;
    final (top, bottom) = f == null ? (1.0, 0.0) : gloo._floodEdges(f);
    final s = shader;
    if (s == null) {
      final paint = Paint()
        ..color = gloo.tint.skin.withValues(alpha: gloo.fade);
      for (final b in gloo._balls) {
        if (b.r > 0) canvas.drawCircle(b.p, b.r, paint);
      }
      if (bottom > top) {
        canvas.drawRect(Rect.fromLTRB(0, top, size.width, bottom), paint);
      }
      return;
    }

    // Hanya bagian layar yang berisi cairan yang digambar.
    Rect? area = bottom > top ? Offset.zero & size : null;
    var i = 0;
    void put(double a, double b, double c, double d) {
      s.setFloat(i++, a);
      s.setFloat(i++, b);
      s.setFloat(i++, c);
      s.setFloat(i++, d);
    }

    void color(Color c) => put(c.r, c.g, c.b, 1);

    put(gloo.time, 13, gloo.fade, Gloo.sticky);
    put(top, bottom, 34, size.width);
    color(gloo.tint.edge);
    color(gloo.tint.skin);
    color(gloo.tint.core);
    final long = <Offset>[];
    for (var n = 0; n < Gloo.count; n++) {
      final b = gloo._balls[n];
      final h = gloo._stretch(b, n < Gloo._body ? 0.7 : 0.75);
      long.add(h);
      // Makin panjang makin langsing, supaya isinya terasa tetap.
      final extra = b.r > 0 ? (h - b.h).distance / b.r : 0.0;
      final r = b.r * (1 - 0.26 * extra);
      put(b.p.dx, b.p.dy, r, b.egg);
      if (r >= 0.4) {
        final reach = r + h.distance + 46;
        final box = Rect.fromCircle(center: b.p, radius: reach);
        area = area == null ? box : area.expandToInclude(box);
      }
    }
    for (var n = 0; n < Gloo.count; n += 2) {
      put(long[n].dx, long[n].dy, long[n + 1].dx, long[n + 1].dy);
    }
    if (area == null) return;
    final visible = area.intersect(Offset.zero & size);
    if (visible.isEmpty) return;
    canvas.drawRect(visible, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_GlooPainter old) =>
      old.gloo != gloo || old.shader != shader;
}
