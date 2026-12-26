import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../gloo.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Mode { login, code, checking, wrong, accepted, newPassword }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _codeLength = 6;

  final _gloo = Gloo();
  final _scroll = ScrollController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _newPassword = TextEditingController();

  _Mode _mode = _Mode.login;
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  AppUser? _resetUser;
  String _code = '';
  String _typed = '';
  DateTime _codeExpires = DateTime.now();

  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_mode == _Mode.login) _gloo.scroll = _scroll.offset;
    });
  }

  @override
  void dispose() {
    _gloo.dispose();
    _scroll.dispose();
    _email.dispose();
    _password.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  // ---- Masuk ---------------------------------------------------------------

  Future<void> _login() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    _gloo.morph(GlooShape.ring, to: GlooTint.berry);
    await _wait(850);
    if (!mounted) return;
    _gloo.morph(GlooShape.orb);
    await _wait(420);
    if (!mounted) return;
    final user = widget.store.verify(_email.text, _password.text);
    if (user == null) {
      HapticFeedback.heavyImpact();
      _gloo.burst();
      setState(() => _error = 'Email atau kata sandi salah.');
      await _wait(1150);
      if (!mounted) return;
      _gloo.morph(GlooShape.blob, to: GlooTint.candy);
      setState(() => _busy = false);
      return;
    }
    HapticFeedback.mediumImpact();
    _gloo.morph(GlooShape.check, to: GlooTint.good);
    await _wait(950);
    if (mounted) widget.store.signIn(user);
  }

  void _fill(String email) {
    _email.text = email;
    _password.text = 'tetes123';
    setState(() => _error = null);
  }

  // ---- Lupa kata sandi -----------------------------------------------------

  void _forgot() {
    if (_busy) return;
    final user = widget.store.findUser(_email.text);
    if (user == null) {
      setState(() => _error = 'Isi dulu email yang terdaftar.');
      return;
    }
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    final random = math.Random.secure();
    setState(() => _error = null);
    _flood(
      up: true,
      next: GlooShape.corner,
      to: GlooTint.berry,
      swap: () {
        _gloo.scroll = 0;
        _resetUser = user;
        _code = List.generate(_codeLength, (_) => random.nextInt(10)).join();
        _codeExpires = DateTime.now().add(const Duration(minutes: 10));
        _typed = '';
        _mode = _Mode.code;
      },
    );
  }

  void _backToLogin() {
    if (_gloo.flooding) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    _flood(
      up: false,
      next: GlooShape.blob,
      to: GlooTint.candy,
      swap: () {
        _typed = '';
        _newPassword.clear();
        _error = null;
        _mode = _Mode.login;
      },
    );
  }

  /// Menutup layar dengan cairan, lalu menjalankan [swap] saat tertutup.
  void _flood({
    required bool up,
    required GlooShape next,
    required GlooTint to,
    required VoidCallback swap,
  }) {
    if (_gloo.flooding) return;
    _gloo.flood(
      up: up,
      next: next,
      to: to,
      covered: () {
        if (mounted) setState(swap);
      },
    );
  }

  double _slotSide(Size size) => math.min(52, (size.width - 48 - 50) / 6);

  double get _slotTop => MediaQuery.paddingOf(context).top + 280;

  Offset _slot(int i, Size size) {
    const gap = 10.0;
    final side = _slotSide(size);
    final left = (size.width - side * _codeLength - gap * (_codeLength - 1)) / 2;
    return Offset(left + i * (side + gap) + side / 2, _slotTop + side / 2);
  }

  Future<void> _press(String digit, Size size) async {
    if (_mode != _Mode.code || _typed.length >= _codeLength) return;
    HapticFeedback.lightImpact();
    final index = _typed.length;
    setState(() => _typed += digit);
    _gloo
      ..digitRadius = _slotSide(size) * 0.46
      ..shoot(index, _tap)
      ..digits = [for (var i = 0; i <= index; i++) _slot(i, size)];
    if (_typed.length == _codeLength) await _checkCode();
  }

  void _erase(Size size) {
    if (_mode != _Mode.code || _typed.isEmpty) return;
    HapticFeedback.selectionClick();
    _gloo.drop(_slot(_typed.length - 1, size));
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
    _gloo.digits = [for (var i = 0; i < _typed.length; i++) _slot(i, size)];
  }

  Future<void> _checkCode() async {
    // Tunggu tetesan terakhir mendarat dan tenang.
    await _wait(620);
    if (!mounted || _mode != _Mode.code || _typed.length < _codeLength) return;
    setState(() => _mode = _Mode.checking);
    _gloo
      ..morph(GlooShape.ring)
      ..digits = const [];
    await _wait(1150);
    if (!mounted) return;
    _gloo.morph(GlooShape.orb);
    await _wait(750);
    if (!mounted) return;
    if (_typed == _code && DateTime.now().isBefore(_codeExpires)) {
      HapticFeedback.mediumImpact();
      _gloo.morph(GlooShape.check, to: GlooTint.good);
      setState(() => _mode = _Mode.accepted);
      return;
    }
    HapticFeedback.heavyImpact();
    _gloo.burst();
    await _wait(330);
    if (!mounted) return;
    setState(() => _mode = _Mode.wrong);
    await _wait(1150);
    if (!mounted) return;
    _gloo.morph(GlooShape.corner, to: GlooTint.berry);
    setState(() {
      _typed = '';
      _mode = _Mode.code;
    });
  }

  void _openNewPassword() => _flood(
    up: true,
    next: GlooShape.corner,
    to: GlooTint.candy,
    swap: () => _mode = _Mode.newPassword,
  );

  Future<void> _savePassword() async {
    final user = _resetUser;
    if (user == null) return;
    if (_newPassword.text.length < 8) {
      setState(() => _error = 'Kata sandi minimal 8 karakter.');
      return;
    }
    await widget.store.changePassword(user, _newPassword.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    _password.clear();
    _backToLogin();
    showNote(context, 'Kata sandi baru tersimpan. Silakan masuk.');
  }

  // ---- Tampilan ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final centerY = _mode == _Mode.login
        ? top + 118
        : _slotTop + _slotSide(MediaQuery.sizeOf(context)) / 2;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              child: switch (_mode) {
                _Mode.login => _loginView(top),
                _Mode.newPassword => _newPasswordView(top),
                _ => _codeView(top, box.biggest),
              },
            ),
            // Cairan ada di depan, supaya bisa menutup seluruh isi layar.
            Positioned.fill(child: GlooLayer(gloo: _gloo, centerY: centerY)),
            if (_mode == _Mode.code)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _DigitPainter(_gloo, _typed)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _loginView(double top) {
    return ListView(
      key: const ValueKey('login'),
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(
        24,
        top + 272,
        24,
        28 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        const Text('Selamat\ndatang', style: T.display),
        const SizedBox(height: 26),
        AutofillGroup(
          child: Column(
            children: [
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                style: T.body,
                decoration: const InputDecoration(
                  hintText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _hidden,
                onSubmitted: (_) => _login(),
                autofillHints: const [AutofillHints.password],
                style: T.body,
                decoration: InputDecoration(
                  hintText: 'Kata sandi',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Tampilkan' : 'Sembunyikan',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _forgot,
            child: const Text('Lupa kata sandi?'),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12, left: 2),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 17, color: T.redText),
                const SizedBox(width: 7),
                Text(_error!, style: T.small.copyWith(color: T.redText)),
              ],
            ),
          ),
        const SizedBox(height: 2),
        FilledButton(
          onPressed: _busy ? null : _login,
          child: Text(_busy ? 'Memeriksa…' : 'Masuk'),
        ),
        const SizedBox(height: 28),
        const Row(
          children: [
            Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('Akun demo', style: T.tiny),
            ),
            Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (label, email, color) in const [
              ('Budi', 'budi@tetes.demo', T.pink),
              ('Dimas', 'dimas@tetes.demo', T.violet),
              ('HRD Rina', 'hrd@tetes.demo', T.orange),
            ])
              _DemoChip(label: label, color: color, onTap: () => _fill(email)),
          ],
        ),
      ],
    );
  }

  Widget _codeView(double top, Size size) {
    final (title, note) = switch (_mode) {
      _Mode.checking => ('Sebentar\nya', 'Kode sedang diperiksa'),
      _Mode.wrong => ('Belum\ncocok', 'Kode salah atau sudah kedaluwarsa'),
      _Mode.accepted => ('Kode\nditerima', 'Sekarang buat kata sandi baru'),
      _ => ('Cek\nemailmu', 'Kode dikirim ke ${_resetUser?.email ?? ''}'),
    };
    final typing = _mode == _Mode.code;
    final side = _slotSide(size);
    return Stack(
      key: const ValueKey('code'),
      children: [
        Positioned(top: top + 6, left: 14, child: _backButton()),
        Positioned(
          top: top + 62,
          left: 24,
          right: 100,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: const Interval(0.4, 1, curve: Curves.easeOut),
            switchOutCurve: const Interval(0.6, 1, curve: Curves.easeIn),
            layoutBuilder: (now, old) => Stack(children: [...old, ?now]),
            child: Column(
              key: ValueKey(title),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(title, style: T.display),
                ),
                const SizedBox(height: 12),
                Text(note, style: T.small),
              ],
            ),
          ),
        ),
        for (var i = 0; i < _codeLength; i++)
          Positioned(
            left: _slot(i, size).dx - side / 2,
            top: _slotTop,
            width: side,
            height: side,
            child: _Pop(
              order: i + 1,
              shown: typing,
              child: _Slot(
                filled: i < _typed.length,
                active: i == _typed.length,
              ),
            ),
          ),
        Positioned(
          top: _slotTop + side + 26,
          left: 24,
          right: 24,
          child: _Pop(
            order: 7,
            shown: typing,
            child: Column(
              children: [
                const Text(
                  'Mode demo, email tidak benar-benar dikirim.',
                  textAlign: TextAlign.center,
                  style: T.tiny,
                ),
                const SizedBox(height: 6),
                Text(
                  _code,
                  style: const TextStyle(
                    color: T.orange,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: MediaQuery.paddingOf(context).bottom + 18,
          child: AnimatedSlide(
            offset: Offset(0, typing ? 0 : 0.12),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInCubic,
            child: _keypad(size, typing),
          ),
        ),
        if (_mode == _Mode.accepted)
          Positioned(
            left: 24,
            right: 24,
            bottom: MediaQuery.paddingOf(context).bottom + 20,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: T.lime),
              onPressed: _openNewPassword,
              child: const Text('Buat kata sandi baru'),
            ),
          ),
      ],
    );
  }

  Widget _keypad(Size size, bool typing) {
    const rows = ['123', '456', '789', ' 0<'];
    return Column(
      children: [
        for (final (r, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                for (final (i, k) in row.split('').indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _Pop(
                      order: 2 + r * 2 + i,
                      shown: typing,
                      child: _key(k, size),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _key(String k, Size size) {
    if (k == ' ') return const SizedBox(height: 60);
    final erase = k == '<';
    void press() {
      if (erase) {
        _erase(size);
      } else {
        _press(k, size);
      }
    }

    return Semantics(
      button: true,
      label: erase ? 'Hapus' : k,
      excludeSemantics: true,
      onTap: press,
      child: _Key(
        plain: erase,
        onDown: (at) => _tap = at,
        onTap: press,
        child: erase
            ? const Icon(Icons.backspace_outlined, color: T.text, size: 22)
            : Text(
                k,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: T.text,
                ),
              ),
      ),
    );
  }

  Widget _newPasswordView(double top) {
    return ListView(
      key: const ValueKey('baru'),
      padding: EdgeInsets.fromLTRB(
        24,
        top + 6,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: _backButton(),
          ),
        ),
        const SizedBox(height: 56),
        const Text('Kata sandi\nbaru', style: T.display),
        const SizedBox(height: 12),
        Text(
          'Dipakai untuk masuk sebagai ${_resetUser?.email ?? ''}',
          style: T.small,
        ),
        const SizedBox(height: 150),
        TextField(
          controller: _newPassword,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => _savePassword(),
          style: T.body,
          decoration: InputDecoration(
            hintText: 'Minimal 8 karakter',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
            errorText: _error,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _savePassword, child: const Text('Simpan')),
      ],
    );
  }

  Widget _backButton() => IconButton(
    tooltip: 'Kembali',
    style: IconButton.styleFrom(
      backgroundColor: T.surface,
      side: const BorderSide(color: T.line),
      minimumSize: const Size(44, 44),
    ),
    onPressed: _mode == _Mode.checking || _mode == _Mode.wrong
        ? null
        : _backToLogin,
    icon: const Icon(Icons.arrow_back_rounded, size: 20),
  );
}

/// Satu kotak angka OTP. Tetesan dan angkanya digambar terpisah di depannya.
class _Slot extends StatelessWidget {
  const _Slot({required this.filled, required this.active});

  final bool filled;
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    decoration: BoxDecoration(
      color: T.surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(
        color: active ? T.pink : (filled ? T.surface : T.line),
        width: active ? 1.6 : 1,
      ),
    ),
  );
}

/// Menggambar angka kode di atas tetesannya, ikut terbang dan memantul.
class _DigitPainter extends CustomPainter {
  _DigitPainter(this.gloo, this.typed) : super(repaint: gloo);

  final Gloo gloo;
  final String typed;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < typed.length; i++) {
      final (at, scale) = gloo.digitAt(i);
      final text = TextPainter(
        text: TextSpan(
          text: typed[i],
          style: TextStyle(
            fontSize: 22 * scale.clamp(0.1, 1.2),
            fontWeight: FontWeight.w900,
            color: Colors.white,
            shadows: const [Shadow(color: Color(0x662A0050), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_DigitPainter old) =>
      old.typed != typed || old.gloo != gloo;
}

/// Muncul membesar dan memantul, bergantian menurut [order].
class _Pop extends StatefulWidget {
  const _Pop({required this.order, required this.shown, required this.child});

  final int order;
  final bool shown;
  final Widget child;

  @override
  State<_Pop> createState() => _PopState();
}

class _PopState extends State<_Pop> with SingleTickerProviderStateMixin {
  static const _wait = 45;
  static const _grow = 520;

  late final int _total = _wait * widget.order + _grow;
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
    reverseDuration: const Duration(milliseconds: 300),
  );
  late final Animation<double> _scale = CurvedAnimation(
    parent: _run,
    curve: Interval(
      _wait * widget.order / _total,
      1,
      curve: const ElasticOutCurve(0.75),
    ),
    // Saat pergi hanya memudar, tidak mengecil.
    reverseCurve: const Threshold(0),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _run,
    curve: Interval(
      _wait * widget.order / _total,
      (_wait * widget.order + 140) / _total,
    ),
    reverseCurve: Curves.linear,
  );

  @override
  void initState() {
    super.initState();
    if (widget.shown) _run.forward();
  }

  @override
  void didUpdateWidget(_Pop old) {
    super.didUpdateWidget(old);
    if (widget.shown == old.shown) return;
    if (widget.shown) {
      _run.forward(from: 0);
    } else {
      _run.reverse();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.shown,
    child: ExcludeSemantics(
      excluding: !widget.shown,
      child: FadeTransition(
        opacity: _fade,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    ),
  );
}

/// Tombol angka yang mengempis saat ditekan.
class _Key extends StatefulWidget {
  const _Key({
    required this.plain,
    required this.onDown,
    required this.onTap,
    required this.child,
  });

  final bool plain;
  final ValueChanged<Offset> onDown;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (d) {
      widget.onDown(d.globalPosition);
      _set(true);
    },
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? 0.9 : 1,
      duration: Duration(milliseconds: _down ? 70 : 320),
      curve: _down ? Curves.easeOut : Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.plain
              ? null
              : (_down ? T.surfaceHigh : T.surface),
          borderRadius: BorderRadius.circular(20),
          border: widget.plain ? null : Border.all(color: T.line),
        ),
        child: widget.child,
      ),
    ),
  );
}

class _DemoChip extends StatelessWidget {
  const _DemoChip({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: T.surface,
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: T.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Text(
              label,
              style: const TextStyle(
                color: T.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
