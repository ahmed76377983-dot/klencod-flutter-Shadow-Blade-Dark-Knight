// Shadow Blade: Dark Knight - Phase 1
// Single-file Flutter game. Package name: com.ahmedhosam.shadowblade
// One pubspec dependency needed: shared_preferences: ^2.3.2
// Icon: helmet icon A (no text) - added later when building.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------- Logical game surface ----------
// The whole game is drawn on a fixed logical 960x540 surface (landscape)
// and scaled to fit any phone with FittedBox, so it looks identical everywhere.
const double kArenaW = 960;
const double kLogicalH = 540;
const double kGroundY = 452; // y of the ground line in logical units

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const ShadowBladeApp());
}

class ShadowBladeApp extends StatelessWidget {
  const ShadowBladeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shadow Blade: Dark Knight',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const MenuScreen(),
    );
  }
}

// ---------- Persistent save (auto-save) ----------
class SaveData {
  static const String _kLevel = 'sb_unlocked_level';
  static const String _kCoins = 'sb_coins';

  int unlockedLevel; // highest level the player may start (1..kLevels.length)
  int coins;

  SaveData({this.unlockedLevel = 1, this.coins = 0});

  static Future<SaveData> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final lvl = (p.getInt(_kLevel) ?? 1).clamp(1, kLevels.length);
      final c = math.max(0, p.getInt(_kCoins) ?? 0);
      return SaveData(unlockedLevel: lvl, coins: c);
    } catch (_) {
      return SaveData();
    }
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kLevel, unlockedLevel);
      await p.setInt(_kCoins, coins);
    } catch (_) {
      // Saving failed (very rare); the game keeps running in memory.
    }
  }
}

// ---------- Level definitions (World 1, first 3 levels) ----------
class WaveDef {
  final int wolves;
  final int skeletons;
  const WaveDef({this.wolves = 0, this.skeletons = 0});
}

class LevelDef {
  final String name;
  final String hint;
  final List<WaveDef> waves;
  final int coinReward; // bonus coins for clearing the level
  const LevelDef({
    required this.name,
    required this.hint,
    required this.waves,
    required this.coinReward,
  });
}

const List<LevelDef> kLevels = [
  LevelDef(
    name: 'بوابة الأطلال',
    hint: 'مستوى تعليمي: ذئاب الظل بس',
    waves: [WaveDef(wolves: 3), WaveDef(wolves: 4)],
    coinReward: 50,
  ),
  LevelDef(
    name: 'سور القلعة',
    hint: 'أول هيكل عظمي في الآخر',
    waves: [WaveDef(wolves: 4), WaveDef(wolves: 4, skeletons: 1)],
    coinReward: 80,
  ),
  LevelDef(
    name: 'الساحة المحروقة',
    hint: 'خليط ذئاب وهياكل عظمية',
    waves: [WaveDef(wolves: 3, skeletons: 1), WaveDef(wolves: 4, skeletons: 2)],
    coinReward: 120,
  ),
];

// ---------- Scaling wrapper ----------
class ScaledGame extends StatelessWidget {
  final Widget child;
  const ScaledGame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(width: kArenaW, height: kLogicalH, child: child),
        ),
      ),
    );
  }
}

// ---------- Shared colors ----------
class SBColors {
  static const Color sky1 = Color(0xFF1A0B2E); // top: deep purple night
  static const Color sky2 = Color(0xFF5B1A2E); // middle: dark crimson
  static const Color sky3 = Color(0xFFFF7A18); // horizon: burning orange
  static const Color moon = Color(0xFFFF3B3B);
  static const Color moonGlow = Color(0x66FF3B3B);
  static const Color ruinsFar = Color(0xFF2B1430);
  static const Color ruinsNear = Color(0xFF160A18);
  static const Color ground = Color(0xFF0D0710);
  static const Color silhouette = Color(0xFF0A0510);
  static const Color eyeRed = Color(0xFFFF2222);
  static const Color slash = Color(0xFFFF3355);
  static const Color coin = Color(0xFFFFC93C);
  static const Color hpGreen = Color(0xFF4CAF50);
  static const Color hpRed = Color(0xFFD32F2F);
  static const Color rage = Color(0xFFFF5722);
}

// ---------- Main menu ----------
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bg = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  )..repeat();

  SaveData _save = SaveData();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final s = await SaveData.load();
    if (!mounted) return;
    setState(() {
      _save = s;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _bg.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(save: _save, startLevel: _save.unlockedLevel),
      ),
    );
    await _reload(); // refresh coins/level when coming back
  }

  Future<void> _resetProgress() async {
    setState(() {
      _save = SaveData();
    });
    await _save.save();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScaledGame(
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _bg,
                builder: (_, __) => CustomPaint(
                  painter: BackgroundPainter(t: _bg.value * 10),
                ),
              ),
            ),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  const Text(
                    'SHADOW BLADE',
                    style: TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: SBColors.eyeRed, blurRadius: 24),
                        Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 3)),
                      ],
                    ),
                  ),
                  const Text(
                    'فارس الظلام',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFFB199),
                      shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                  const Spacer(),
                  // Knight silhouette as the menu hero
                  SizedBox(
                    width: 150,
                    height: 140,
                    child: CustomPaint(
                      painter: KnightPainter(
                        facingLeft: false,
                        attackT: 0,
                        walkPhase: 0,
                        rage: false,
                        scale: 1.05,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_loaded) ...[
                    Text(
                      'العملات: ${_save.coins} 🪙   •   وصلت للمستوى ${_save.unlockedLevel}',
                      style: const TextStyle(fontSize: 16, color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                  ],
                  ElevatedButton(
                    onPressed: _loaded ? _play : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SBColors.eyeRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 10,
                      shadowColor: SBColors.eyeRed,
                    ),
                    child: const Text(
                      'العب',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _loaded ? _resetProgress : null,
                    child: const Text(
                      'مسح التقدم',
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Entities ----------
class Enemy {
  final String type; // 'wolf' or 'skeleton'
  double x;
  double hp;
  final double maxHp;
  final double speed;
  final double damage;
  final double range;
  final int coinValue;
  double attackCd = 0;
  double hitFlash = 0; // white flash timer when hit
  double kb = 0; // knockback velocity
  double walkPhase = 0;
  bool facingLeft = true;

  Enemy.wolf(double startX)
      : type = 'wolf',
        x = startX,
        maxHp = 30,
        hp = 30,
        speed = 150,
        damage = 8,
        range = 52,
        coinValue = 5;

  Enemy.skeleton(double startX)
      : type = 'skeleton',
        x = startX,
        maxHp = 80,
        hp = 80,
        speed = 85,
        damage = 14,
        range = 60,
        coinValue = 12;

  bool get isWolf => type == 'wolf';
}

class Particle {
  double x, y, vx, vy, life, maxLife, size;
  Color color;
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
  }) : maxLife = life;
}

class CoinDrop {
  double x, y, vy;
  final int value;
  bool collected = false;
  CoinDrop({required this.x, required this.y, required this.vy, required this.value});
}

enum GamePhase { playing, paused, levelClear, gameOver, worldDone }

// ---------- Game screen ----------
class GameScreen extends StatefulWidget {
  final SaveData save;
  final int startLevel;
  const GameScreen({super.key, required this.save, required this.startLevel});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final Stopwatch _clock = Stopwatch();
  double _time = 0; // total game time in seconds (drives background anim)

  // Player
  double _px = kArenaW * 0.3;
  double _hp = 100;
  final double _maxHp = 100;
  bool _facingLeft = false;
  double _walkPhase = 0;
  double _attackAnim = 0; // >0 while the sword swing is animating
  double _attackCd = 0;
  double _hurtFlash = 0;
  int _combo = 0;
  double _comboTimer = 0;
  double _rage = 0; // 0..100
  double _rageActive = 0; // seconds left of rage boost
  int _hitsSinceHeavy = 0;

  // Input
  Offset _joy = Offset.zero; // -1..1
  bool _joyActive = false;

  // World
  int _levelIndex = 0; // 0-based into kLevels
  int _waveIndex = 0; // next wave to spawn
  double _waveDelay = 0; // countdown before next wave spawns
  double _bannerT = 0; // wave banner display timer
  String _banner = '';
  final List<Enemy> _enemies = [];
  final List<Particle> _particles = [];
  final List<CoinDrop> _coins = [];
  final math.Random _rng = math.Random();
  double _shakeT = 0;
  double _timeScale = 1;

  GamePhase _phase = GamePhase.playing;

  LevelDef get _level => kLevels[_levelIndex];

  @override
  void initState() {
    super.initState();
    _levelIndex = (widget.startLevel - 1).clamp(0, kLevels.length - 1);
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(hours: 1),
    )..addListener(_tick);
    _ticker.forward();
    _clock.start();
    _banner = 'المستوى ${_levelIndex + 1}: ${_level.name}';
    _bannerT = 2.4;
    _waveDelay = 1.2; // small breather before wave 1
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick() {
    final dtMs = _clock.elapsedMilliseconds;
    _clock.reset();
    _clock.start();
    double dt = dtMs / 1000.0;
    if (dt > 0.05) dt = 0.05; // clamp long frames
    dt *= _timeScale;
    if (_phase == GamePhase.playing) _update(dt);
    if (mounted) setState(() {});
  }

  void _update(double dt) {
    _time += dt;
    if (_bannerT > 0) _bannerT -= dt;
    if (_shakeT > 0) _shakeT -= dt;
    if (_hurtFlash > 0) _hurtFlash -= dt * 3;
    if (_attackCd > 0) _attackCd -= dt;
    if (_attackAnim > 0) _attackAnim -= dt;
    if (_rageActive > 0) _rageActive -= dt;
    if (_comboTimer > 0) {
      _comboTimer -= dt;
      if (_comboTimer <= 0) _combo = 0;
    }

    // --- player movement ---
    final speedMul = _rageActive > 0 ? 1.3 : 1.0;
    final vx = _joy.dx * 280 * speedMul;
    if (_joyActive && _joy.dx.abs() > 0.08) {
      _px += vx * dt;
      _facingLeft = _joy.dx < 0;
      _walkPhase += dt * 10 * _joy.dx.abs();
    } else {
      _walkPhase *= 0.9;
    }
    _px = _px.clamp(50.0, kArenaW - 50.0);

    // --- wave spawning ---
    if (_enemies.isEmpty) {
      if (_waveIndex < _level.waves.length) {
        _waveDelay -= dt;
        if (_waveDelay <= 0) _spawnWave();
      } else {
        _clearLevel();
        return;
      }
    }

    // --- enemies ---
    for (final e in _enemies) {
      e.walkPhase += dt * 8;
      if (e.hitFlash > 0) e.hitFlash -= dt * 4;
      if (e.attackCd > 0) e.attackCd -= dt;
      if (e.kb.abs() > 1) {
        e.x += e.kb * dt;
        e.kb *= 0.85;
      }
      final dx = _px - e.x;
      e.facingLeft = dx < 0;
      final dist = dx.abs();
      if (dist > e.range) {
        e.x += dx.sign * e.speed * dt;
      } else if (e.attackCd <= 0) {
        e.attackCd = 1.0;
        _damagePlayer(e.damage, e.x);
      }
      // light separation so enemies don't stack perfectly
      for (final o in _enemies) {
        if (identical(o, e)) continue;
        final d = e.x - o.x;
        if (d.abs() < 34 && d.abs() > 0.01) e.x += d.sign * 30 * dt;
      }
      e.x = e.x.clamp(20.0, kArenaW - 20.0);
    }

    // --- coin drops ---
    for (final c in _coins) {
      if (c.collected) continue;
      c.vy += 900 * dt;
      c.y += c.vy * dt;
      if (c.y > kGroundY - 8) {
        c.y = kGroundY - 8;
        c.vy = 0;
      }
      // magnet toward the player when close
      final dx = _px - c.x;
      final dy = (kGroundY - 20) - c.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < 120) {
        c.x += dx / d * 380 * dt;
        c.y += dy / d * 380 * dt;
      }
      if (d < 26) {
        c.collected = true;
        widget.save.coins += c.value;
        _burst(c.x, c.y, SBColors.coin, 6, 90);
        widget.save.save(); // auto-save on every coin pickup
      }
    }
    _coins.removeWhere((c) => c.collected);

    // --- particles ---
    for (final p in _particles) {
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 300 * dt;
    }
    _particles.removeWhere((p) => p.life <= 0);
  }

  void _spawnWave() {
    final w = _level.waves[_waveIndex];
    _waveIndex++;
    _banner = 'الموجة $_waveIndex من ${_level.waves.length}';
    _bannerT = 1.8;
    _waveDelay = 2.0;
    for (var i = 0; i < w.wolves; i++) {
      final left = i.isEven;
      _enemies.add(Enemy.wolf(left ? 30 + i * 14 : kArenaW - 30 - i * 14));
    }
    for (var i = 0; i < w.skeletons; i++) {
      final left = (i + 1).isEven;
      _enemies.add(Enemy.skeleton(left ? 60 + i * 20 : kArenaW - 60 - i * 20));
    }
  }

  void _damagePlayer(double dmg, double fromX) {
    if (_rageActive > 0) dmg *= 0.6; // rage also toughens the knight
    _hp = math.max(0, _hp - dmg);
    _hurtFlash = 1;
    _shakeT = 0.18;
    _burst(_px, kGroundY - 60, SBColors.hpRed, 8, 130);
    if (_hp <= 0) {
      _phase = GamePhase.gameOver;
      widget.save.save(); // coins are kept, progress is safe
    }
  }

  void _attack() {
    if (_phase != GamePhase.playing) return;
    if (_attackCd > 0) return;
    _attackCd = 0.38;
    _attackAnim = 0.26;
    _hitsSinceHeavy++;
    final heavy = _hitsSinceHeavy % 3 == 0; // every 3rd hit is a heavy slash
    final rageMul = _rageActive > 0 ? 2.0 : 1.0;
    final dmg = (heavy ? 26.0 : 12.0) * rageMul;
    final range = heavy ? 135.0 : 115.0;
    bool hitAny = false;

    for (final e in List<Enemy>.from(_enemies)) {
      final dx = e.x - _px;
      final inFront = _facingLeft ? dx < 20 : dx > -20;
      if (inFront && dx.abs() < range) {
        hitAny = true;
        e.hp -= dmg;
        e.hitFlash = 1;
        e.kb = (_facingLeft ? -1 : 1) * (heavy ? 260 : 150);
        _burst(e.x, kGroundY - (e.isWolf ? 26 : 46), SBColors.slash, heavy ? 14 : 8, 160);
        if (e.hp <= 0) _killEnemy(e);
      }
    }

    if (hitAny) {
      _combo++;
      _comboTimer = 1.6;
      _rage = math.min(100, _rage + 8);
      if (heavy) _shakeT = 0.12;
      if (_rage >= 100 && _rageActive <= 0) {
        _rage = 0;
        _rageActive = 5; // RAGE: 5 seconds of double damage
        _banner = 'RAGE! ضرباتك مضاعفة';
        _bannerT = 1.6;
      }
    }
  }

  void _killEnemy(Enemy e) {
    _enemies.remove(e);
    final bonus = (_combo ~/ 5); // combo pays extra coins
    _coins.add(CoinDrop(
      x: e.x,
      y: kGroundY - 40,
      vy: -220,
      value: e.coinValue + bonus,
    ));
    _burst(e.x, kGroundY - 30, SBColors.silhouette, 16, 200);
  }

  Future<void> _clearLevel() async {
    widget.save.coins += _level.coinReward;
    if (_levelIndex + 1 < kLevels.length) {
      widget.save.unlockedLevel =
          math.max(widget.save.unlockedLevel, _levelIndex + 2);
      _phase = GamePhase.levelClear;
    } else {
      _phase = GamePhase.worldDone;
    }
    await widget.save.save();
  }

  void _nextLevel() {
    setState(() {
      _levelIndex++;
      _waveIndex = 0;
      _waveDelay = 1.2;
      _hp = _maxHp;
      _combo = 0;
      _rage = 0;
      _rageActive = 0;
      _enemies.clear();
      _coins.clear();
      _px = kArenaW * 0.3;
      _banner = 'المستوى ${_levelIndex + 1}: ${_level.name}';
      _bannerT = 2.4;
      _phase = GamePhase.playing;
    });
  }

  void _retryLevel() {
    setState(() {
      _waveIndex = 0;
      _waveDelay = 1.2;
      _hp = _maxHp;
      _combo = 0;
      _rage = 0;
      _rageActive = 0;
      _enemies.clear();
      _coins.clear();
      _particles.clear();
      _px = kArenaW * 0.3;
      _banner = 'حاول تاني! عملاتك محفوظة';
      _bannerT = 2.0;
      _phase = GamePhase.playing;
    });
  }

  void _burst(double x, double y, Color color, int n, double spread) {
    for (var i = 0; i < n; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final s = spread * (0.4 + _rng.nextDouble() * 0.6);
      _particles.add(Particle(
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s - 60,
        life: 0.35 + _rng.nextDouble() * 0.3,
        size: 2 + _rng.nextDouble() * 3,
        color: color,
      ));
    }
  }

  // ---------- Input handlers ----------
  void _joyStart(DragStartDetails d) {
    _joyActive = true;
    _joyUpdate(d.localPosition);
  }

  void _joyUpdate(Offset pos) {
    // joystick base sits at (110, kLogicalH - 90), radius 58
    const base = Offset(110, kLogicalH - 90);
    var v = pos - base;
    final len = v.distance;
    if (len > 58) v = v / len * 58;
    _joy = Offset(v.dx / 58, 0); // horizontal runner: only dx matters
  }

  void _joyMove(DragUpdateDetails d) => _joyUpdate(d.localPosition);

  void _joyEnd([DragEndDetails? _]) {
    _joyActive = false;
    _joy = Offset.zero;
  }

  // ---------- Build ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScaledGame(
        child: Stack(
          children: [
            // world
            Positioned.fill(
              child: CustomPaint(
                painter: GamePainter(
                  t: _time,
                  px: _px,
                  hp: _hp,
                  maxHp: _maxHp,
                  facingLeft: _facingLeft,
                  walkPhase: _walkPhase,
                  attackAnim: _attackAnim,
                  hurtFlash: _hurtFlash,
                  rageActive: _rageActive > 0,
                  enemies: _enemies,
                  particles: _particles,
                  coins: _coins,
                  shakeT: _shakeT,
                  heavySwing: _hitsSinceHeavy % 3 == 0 && _attackAnim > 0,
                ),
              ),
            ),
            // joystick (bottom-left)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: (d) {
                  if (d.localPosition.dx < kArenaW * 0.45 &&
                      d.localPosition.dy > kLogicalH * 0.45) {
                    _joyStart(d);
                  }
                },
                onPanUpdate: (d) {
                  if (_joyActive) _joyMove(d);
                },
                onPanEnd: _joyEnd,
                onPanCancel: () => _joyEnd(),
              ),
            ),
            _buildJoystick(),
            _buildAttackButton(),
            _buildHud(),
            if (_bannerT > 0) _buildBanner(),
            if (_phase == GamePhase.paused) _buildPauseOverlay(),
            if (_phase == GamePhase.levelClear) _buildClearOverlay(),
            if (_phase == GamePhase.gameOver) _buildGameOverOverlay(),
            if (_phase == GamePhase.worldDone) _buildWorldDoneOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildJoystick() {
    const base = Offset(110, kLogicalH - 90);
    final knob = base + _joy * 58;
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: base.dx - 58,
            top: base.dy - 58,
            child: Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
                border: Border.all(color: Colors.white24, width: 2),
              ),
            ),
          ),
          Positioned(
            left: knob.dx - 26,
            top: knob.dy - 26,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.18),
                border: Border.all(color: Colors.white38, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttackButton() {
    final cd = (_attackCd / 0.38).clamp(0.0, 1.0);
    return Positioned(
      right: 42,
      bottom: 46,
      child: GestureDetector(
        onTapDown: (_) => _attack(),
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              colors: [Color(0xFFFF5566, ), Color(0xFF8A0F22)],
            ),
            border: Border.all(color: Colors.white30, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x88FF2233), blurRadius: 18, spreadRadius: 2),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Text('⚔️', style: TextStyle(fontSize: 40)),
              if (cd > 0)
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CircularProgressIndicator(
                    value: 1 - cd,
                    strokeWidth: 4,
                    color: Colors.white70,
                    backgroundColor: Colors.transparent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHud() {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: [
          // top-left: hp bar
          Positioned(
            left: 16,
            top: 14,
            child: Row(
              children: [
                const Icon(Icons.shield, color: Colors.white70, size: 20),
                const SizedBox(width: 6),
                Container(
                  width: 170,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (_hp / _maxHp).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: LinearGradient(
                          colors: _hp > 30
                              ? const [SBColors.hpGreen, Color(0xFF81C784)]
                              : const [SBColors.hpRed, Color(0xFFFF7043)],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // top-center: level + wave
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  '${_level.name} • الموجة ${math.max(1, math.min(_waveIndex, _level.waves.length))}/${_level.waves.length}',
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                ),
              ),
            ),
          ),
          // top-right: coins + pause
          Positioned(
            right: 16,
            top: 12,
            child: Row(
              children: [
                Text(
                  '${widget.save.coins} 🪙',
                  style: const TextStyle(fontSize: 16, color: SBColors.coin, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => setState(() => _phase = GamePhase.paused),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Icon(Icons.pause, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
          // combo
          if (_combo >= 2)
            Positioned(
              left: 24,
              top: 52,
              child: Text(
                '🔥 كومبو x$_combo',
                style: TextStyle(
                  fontSize: 18 + math.min(_combo * 0.4, 8),
                  fontWeight: FontWeight.w900,
                  color: _combo >= 8 ? SBColors.rage : Colors.orangeAccent,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
                ),
              ),
            ),
          // RAGE bar bottom-center
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 220,
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white24),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: _rageActive > 0 ? 1.0 : (_rage / 100).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: LinearGradient(
                        colors: _rageActive > 0
                            ? const [Color(0xFFFFFF66), SBColors.rage]
                            : const [SBColors.rage, Color(0xFFFF8A50)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // locked skill slots (come in a later phase, shown per the HUD design)
          Positioned(
            right: 150,
            bottom: 58,
            child: Row(
              children: List.generate(
                3,
                (i) => Container(
                  width: 34,
                  height: 34,
                  margin: const EdgeInsets.only(left: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black45,
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Icon(Icons.lock, color: Colors.white24, size: 16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner() {
    return Positioned(
      top: 120,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedOpacity(
          opacity: _bannerT > 0.4 ? 1 : (_bannerT / 0.4).clamp(0.0, 1.0),
          duration: const Duration(milliseconds: 80),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SBColors.slash.withOpacity(0.6), width: 2),
            ),
            child: Text(
              _banner,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlayShell({required String title, required List<Widget> body}) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.78),
        child: Center(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              width: 420,
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1024),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: SBColors.slash.withOpacity(0.5), width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x66FF2233), blurRadius: 30),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...body,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlayButton(String label, VoidCallback onTap, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color ?? SBColors.eyeRed,
          foregroundColor: Colors.white,
          minimumSize: const Size(220, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return _overlayShell(
      title: 'إيقاف مؤقت',
      body: [
        Text(
          'العملات: ${widget.save.coins} 🪙',
          style: const TextStyle(color: Colors.white70, fontSize: 16),
        ),
        _overlayButton('كمل اللعب', () => setState(() => _phase = GamePhase.playing)),
        _overlayButton(
          'اطلع للقائمة الرئيسية',
          () => Navigator.of(context).pop(),
          color: const Color(0xFF3A2545),
        ),
      ],
    );
  }

  Widget _buildClearOverlay() {
    return _overlayShell(
      title: 'المستوى خلص! 🏆',
      body: [
        Text(
          'مكافأة المستوى: +${_level.coinReward} 🪙',
          style: const TextStyle(color: SBColors.coin, fontSize: 17),
        ),
        Text(
          'رصيدك دلوقتي: ${widget.save.coins} 🪙',
          style: const TextStyle(color: Colors.white70, fontSize: 15),
        ),
        _overlayButton('المستوى اللي بعده', _nextLevel),
        _overlayButton(
          'القائمة الرئيسية',
          () => Navigator.of(context).pop(),
          color: const Color(0xFF3A2545),
        ),
      ],
    );
  }

  Widget _buildGameOverOverlay() {
    return _overlayShell(
      title: 'وقعت يا فارس 💀',
      body: [
        const Text(
          'متقلقش، عملاتك كلها محفوظة.',
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        _overlayButton('حاول تاني', _retryLevel),
        _overlayButton(
          'القائمة الرئيسية',
          () => Navigator.of(context).pop(),
          color: const Color(0xFF3A2545),
        ),
      ],
    );
  }

  Widget _buildWorldDoneOverlay() {
    return _overlayShell(
      title: 'خلصت المرحلة الأولى! 👑',
      body: [
        const Text(
          'إنت خلصت أول 3 مستويات من عالم أطلال القلعة المحروقة. باقي العالم والزعيم جايين في المرحلة التانية.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.6),
        ),
        const SizedBox(height: 8),
        Text(
          'رصيدك: ${widget.save.coins} 🪙',
          style: const TextStyle(color: SBColors.coin, fontSize: 17),
        ),
        _overlayButton('العب تاني من الأول', () {
          _levelIndex = 0;
          _retryLevel();
        }),
        _overlayButton(
          'القائمة الرئيسية',
          () => Navigator.of(context).pop(),
          color: const Color(0xFF3A2545),
        ),
      ],
    );
  }
}

// ---------- Background painter: burning sky, blood moon, gothic ruins ----------
class BackgroundPainter extends CustomPainter {
  final double t; // seconds, drives slow drift
  BackgroundPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // sky
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [SBColors.sky1, SBColors.sky2, SBColors.sky3],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), sky);

    // blood moon with glow
    final moonC = Offset(w * 0.68, h * 0.30);
    canvas.drawCircle(moonC, 86, Paint()..color = SBColors.moonGlow);
    canvas.drawCircle(moonC, 64, Paint()..color = SBColors.moon);
    canvas.drawCircle(
      moonC.translate(-16, -10),
      54,
      Paint()..color = const Color(0xFFE03232),
    );
    // faint crater marks
    final crater = Paint()..color = const Color(0x33AA1111);
    canvas.drawCircle(moonC.translate(14, 18), 9, crater);
    canvas.drawCircle(moonC.translate(-24, 8), 6, crater);
    canvas.drawCircle(moonC.translate(6, -20), 5, crater);

    // drifting ember clouds
    final cloud = Paint()..color = const Color(0x22FFAA66);
    for (var i = 0; i < 5; i++) {
      final cx = ((i * 220 + t * 9 * (i.isEven ? 1 : -1)) % (w + 260)) - 130;
      final cy = h * (0.18 + 0.08 * i);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 190, height: 30), cloud);
    }

    // far ruins: jagged skyline of broken towers
    final far = Paint()..color = SBColors.ruinsFar;
    final farPath = Path()..moveTo(0, h);
    double x = 0;
    final rng = math.Random(7);
    while (x < w) {
      final tw = 60 + rng.nextDouble() * 90;
      final th = h * (0.28 + rng.nextDouble() * 0.16);
      farPath
        ..lineTo(x, h - th)
        ..lineTo(x + tw * 0.3, h - th - 18)
        ..lineTo(x + tw * 0.5, h - th)
        ..lineTo(x + tw, h - th)
        ..lineTo(x + tw, h);
      x += tw;
    }
    farPath.close();
    canvas.drawPath(farPath, far);

    // near ruins: broken columns and a ruined arch, darker
    final near = Paint()..color = SBColors.ruinsNear;
    for (final bx in [70.0, 300.0, 520.0, 780.0, 900.0]) {
      final bw = 26.0;
      final bh = 60 + (bx % 3) * 22;
      canvas.drawRect(Rect.fromLTWH(bx, h - bh - 60, bw, bh + 60), near);
      // broken top
      final cap = Path()
        ..moveTo(bx - 4, h - bh - 60)
        ..lineTo(bx + bw / 2, h - bh - 76)
        ..lineTo(bx + bw + 4, h - bh - 58)
        ..close();
      canvas.drawPath(cap, near);
    }
    // ruined arch
    final arch = Path()
      ..moveTo(370, h)
      ..lineTo(370, h - 130)
      ..quadraticBezierTo(440, h - 190, 510, h - 130)
      ..lineTo(510, h)
      ..lineTo(478, h)
      ..lineTo(478, h - 118)
      ..quadraticBezierTo(440, h - 150, 402, h - 118)
      ..lineTo(402, h)
      ..close();
    canvas.drawPath(arch, near);

    // ground
    canvas.drawRect(
      Rect.fromLTWH(0, kGroundY, w, h - kGroundY),
      Paint()..color = SBColors.ground,
    );
    // ground glow line from the burning horizon
    canvas.drawRect(
      Rect.fromLTWH(0, kGroundY, w, 3),
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, SBColors.sky3.withOpacity(0.5), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, kGroundY, w, 3)),
    );
    // scattered embers rising
    final ember = Paint()..color = const Color(0xCCFFAA33);
    for (var i = 0; i < 14; i++) {
      final ex = (i * 71 + t * 20) % w;
      final ey = kGroundY - ((t * 26 + i * 47) % 180);
      final r = 1.2 + (i % 3) * 0.8;
      canvas.drawCircle(Offset(ex, ey), r, ember);
    }
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) => oldDelegate.t != t;
}

// ---------- Knight painter: horned dark knight silhouette, glowing red eyes ----------
class KnightPainter extends CustomPainter {
  final bool facingLeft;
  final double attackT; // seconds left of the swing animation (0 = idle)
  final double walkPhase;
  final bool rage;
  final double scale;
  final double hurtFlash;

  KnightPainter({
    required this.facingLeft,
    required this.attackT,
    required this.walkPhase,
    required this.rage,
    this.scale = 1.0,
    this.hurtFlash = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final base = size.height; // feet at bottom
    canvas.save();
    canvas.translate(cx, base);
    canvas.scale(facingLeft ? -scale : scale, scale);

    final ink = Paint()..color = SBColors.silhouette;
    final legSwing = math.sin(walkPhase) * 8;

    // rage aura
    if (rage) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -46), width: 110, height: 120),
        Paint()..color = const Color(0x33FF5522),
      );
    }

    // cape flowing behind
    final cape = Path()
      ..moveTo(-4, -86)
      ..quadraticBezierTo(-26 - legSwing * 0.4, -60, -30 - legSwing * 0.5, -8)
      ..lineTo(-8, -6)
      ..quadraticBezierTo(-10, -50, 2, -80)
      ..close();
    canvas.drawPath(cape, ink);

    // legs
    canvas.drawRect(Rect.fromLTWH(-10 + legSwing, -34, 9, 34), ink);
    canvas.drawRect(Rect.fromLTWH(3 - legSwing, -34, 9, 34), ink);

    // torso
    final torso = Path()
      ..moveTo(-13, -82)
      ..lineTo(13, -82)
      ..lineTo(10, -34)
      ..lineTo(-10, -34)
      ..close();
    canvas.drawPath(torso, ink);

    // shoulder plates
    canvas.drawCircle(const Offset(-12, -80), 9, ink);
    canvas.drawCircle(const Offset(12, -80), 9, ink);

    // horned helmet
    canvas.drawCircle(const Offset(0, -96), 13, ink);
    final hornL = Path()
      ..moveTo(-8, -104)
      ..quadraticBezierTo(-20, -114, -24, -128)
      ..quadraticBezierTo(-14, -114, -4, -108)
      ..close();
    final hornR = Path()
      ..moveTo(8, -104)
      ..quadraticBezierTo(20, -114, 24, -128)
      ..quadraticBezierTo(14, -114, 4, -108)
      ..close();
    canvas.drawPath(hornL, ink);
    canvas.drawPath(hornR, ink);

    // glowing red eyes
    final eyeGlow = Paint()
      ..color = SBColors.eyeRed
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(const Offset(-4.5, -97), 4.2, eyeGlow);
    canvas.drawCircle(const Offset(4.5, -97), 4.2, eyeGlow);
    final eyeCore = Paint()..color = const Color(0xFFFFAAAA);
    canvas.drawCircle(const Offset(-4.5, -97), 1.7, eyeCore);
    canvas.drawCircle(const Offset(4.5, -97), 1.7, eyeCore);

    // sword arm + sword; swings while attacking
    // attackT goes 0.26 -> 0; map to angle -70deg -> +80deg
    final p = attackT > 0 ? (1 - attackT / 0.26) : 0.0;
    final swing = attackT > 0
        ? (-1.2 + p * 2.6) // radians
        : 0.45; // idle rest angle
    canvas.save();
    canvas.translate(12, -72);
    canvas.rotate(swing);
    // arm
    canvas.drawRect(Rect.fromLTWH(-3, -4, 26, 8), ink);
    // hilt
    canvas.drawRect(Rect.fromLTWH(24, -8, 5, 16), ink);
    // blade with crimson glow
    final blade = Paint()
      ..color = rage ? const Color(0xFFFF7043) : const Color(0xFFCFD8DC);
    canvas.drawRect(Rect.fromLTWH(29, -2.6, 52, 5.2), blade);
    final bladeTip = Path()
      ..moveTo(81, -2.6)
      ..lineTo(90, 0)
      ..lineTo(81, 2.6)
      ..close();
    canvas.drawPath(bladeTip, blade);
    final edge = Paint()
      ..color = SBColors.slash.withOpacity(rage ? 0.9 : 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawRect(Rect.fromLTWH(29, 1.4, 52, 1.8), edge);
    canvas.restore();

    // hurt flash
    if (hurtFlash > 0) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -56), width: 70, height: 120),
        Paint()..color = Colors.white.withOpacity(0.35 * hurtFlash.clamp(0.0, 1.0)),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(KnightPainter o) =>
      o.attackT != attackT ||
      o.walkPhase != walkPhase ||
      o.rage != rage ||
      o.facingLeft != facingLeft ||
      o.hurtFlash != hurtFlash;
}

// ---------- Wolf painter: shadow wolf with glowing eyes ----------
class WolfPainter extends CustomPainter {
  final bool facingLeft;
  final double walkPhase;
  final double hitFlash;
  WolfPainter({required this.facingLeft, required this.walkPhase, required this.hitFlash});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height);
    canvas.scale(facingLeft ? -1.0 : 1.0, 1.0);
    final ink = Paint()..color = SBColors.silhouette;
    final legA = math.sin(walkPhase) * 6;
    final legB = math.sin(walkPhase + math.pi) * 6;

    // legs
    canvas.drawRect(Rect.fromLTWH(-24 + legA, -18, 6, 18), ink);
    canvas.drawRect(Rect.fromLTWH(-10 + legB, -18, 6, 18), ink);
    canvas.drawRect(Rect.fromLTWH(6 + legB, -18, 6, 18), ink);
    canvas.drawRect(Rect.fromLTWH(20 + legA, -18, 6, 18), ink);
    // body
    final body = Path()
      ..moveTo(-30, -30)
      ..quadraticBezierTo(0, -44, 26, -32)
      ..lineTo(30, -18)
      ..quadraticBezierTo(0, -12, -28, -18)
      ..close();
    canvas.drawPath(body, ink);
    // head + snout + ears
    final head = Path()
      ..moveTo(22, -34)
      ..lineTo(34, -40)
      ..lineTo(46, -34) // snout tip
      ..lineTo(40, -24)
      ..lineTo(24, -22)
      ..close();
    canvas.drawPath(head, ink);
    final ear = Path()
      ..moveTo(26, -38)
      ..lineTo(30, -48)
      ..lineTo(34, -38)
      ..close();
    canvas.drawPath(ear, ink);
    // tail
    final tail = Path()
      ..moveTo(-28, -28)
      ..quadraticBezierTo(-40, -34, -44, -24 - legA * 0.4)
      ..quadraticBezierTo(-38, -26, -30, -22)
      ..close();
    canvas.drawPath(tail, ink);
    // glowing eyes
    final glow = Paint()
      ..color = SBColors.eyeRed
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(const Offset(32, -32), 2.8, glow);
    // hit flash
    if (hitFlash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-46, -52, 94, 52),
        Paint()..color = Colors.white.withOpacity(0.45 * hitFlash.clamp(0.0, 1.0))
          ..blendMode = BlendMode.srcATop,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WolfPainter o) =>
      o.walkPhase != walkPhase || o.hitFlash != hitFlash || o.facingLeft != facingLeft;
}

// ---------- Skeleton painter: bony warrior with sword ----------
class SkeletonPainter extends CustomPainter {
  final bool facingLeft;
  final double walkPhase;
  final double hitFlash;
  SkeletonPainter({required this.facingLeft, required this.walkPhase, required this.hitFlash});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height);
    canvas.scale(facingLeft ? -1.0 : 1.0, 1.0);
    final bone = Paint()..color = const Color(0xFF141018);
    final legSwing = math.sin(walkPhase) * 6;

    // legs
    canvas.drawRect(Rect.fromLTWH(-9 + legSwing, -40, 7, 40), bone);
    canvas.drawRect(Rect.fromLTWH(2 - legSwing, -40, 7, 40), bone);
    // ribs: stacked bars
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(Rect.fromLTWH(-12, -76 + i * 9.0, 24, 5), bone);
    }
    // arms holding a rusty sword forward
    canvas.drawRect(Rect.fromLTWH(8, -70, 24, 6), bone);
    canvas.drawRect(Rect.fromLTWH(30, -74, 4, 12), bone); // hilt
    canvas.drawRect(Rect.fromLTWH(34, -72, 34, 4), Paint()..color = const Color(0xFF3E3428)); // blade
    // skull
    canvas.drawCircle(const Offset(0, -88), 12, bone);
    canvas.drawRect(Rect.fromLTWH(-6, -80, 12, 6), bone); // jaw
    // hollow glowing eyes
    final glow = Paint()
      ..color = const Color(0xFF66CCFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(const Offset(-4, -90), 3, glow);
    canvas.drawCircle(const Offset(4, -90), 3, glow);
    // hit flash
    if (hitFlash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(-20, -102, 70, 102),
        Paint()..color = Colors.white.withOpacity(0.4 * hitFlash.clamp(0.0, 1.0))
          ..blendMode = BlendMode.srcATop,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkeletonPainter o) =>
      o.walkPhase != walkPhase || o.hitFlash != hitFlash || o.facingLeft != facingLeft;
}

// ---------- Game painter: the whole world in one CustomPaint ----------
class GamePainter extends CustomPainter {
  final double t;
  final double px;
  final double hp;
  final double maxHp;
  final bool facingLeft;
  final double walkPhase;
  final double attackAnim;
  final double hurtFlash;
  final bool rageActive;
  final List<Enemy> enemies;
  final List<Particle> particles;
  final List<CoinDrop> coins;
  final double shakeT;
  final bool heavySwing;

  GamePainter({
    required this.t,
    required this.px,
    required this.hp,
    required this.maxHp,
    required this.facingLeft,
    required this.walkPhase,
    required this.attackAnim,
    required this.hurtFlash,
    required this.rageActive,
    required this.enemies,
    required this.particles,
    required this.coins,
    required this.shakeT,
    required this.heavySwing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // screen shake on heavy hits / damage
    if (shakeT > 0) {
      final m = shakeT * 30;
      canvas.translate(
        math.sin(t * 90) * m,
        math.cos(t * 70) * m * 0.6,
      );
    }

    // background
    BackgroundPainter(t: t).paint(canvas, size);

    // coin drops
    for (final c in coins) {
      final glow = Paint()
        ..color = SBColors.coin.withOpacity(0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(Offset(c.x, c.y), 9, glow);
      canvas.drawCircle(Offset(c.x, c.y), 5.5, Paint()..color = SBColors.coin);
      canvas.drawCircle(Offset(c.x - 1.5, c.y - 1.5), 2, Paint()..color = const Color(0xFFFFF3B0));
    }

    // enemies with small hp bars
    for (final e in enemies) {
      final h = e.isWolf ? 52.0 : 104.0;
      final w = e.isWolf ? 96.0 : 78.0;
      final rect = Rect.fromLTWH(e.x - w / 2, kGroundY - h, w, h);
      canvas.save();
      canvas.translate(rect.left, rect.top);
      final sz = Size(rect.width, rect.height);
      if (e.isWolf) {
        WolfPainter(facingLeft:
                WolfPainter(facingLeft: e.facingLeft, walkPhase: e.walkPhase, hitFlash: e.hitFlash)
            .paint(canvas, sz);
      } else {
        SkeletonPainter(facingLeft: e.facingLeft, walkPhase: e.walkPhase, hitFlash: e.hitFlash)
            .paint(canvas, sz);
      }
      canvas.restore();
      // hp bar above the enemy
      final barW = e.isWolf ? 40.0 : 52.0;
      final by = kGroundY - h - 10;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(e.x - barW / 2, by, barW, 5),
          const Radius.circular(2.5),
        ),
        Paint()..color = Colors.black54,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(e.x - barW / 2, by, barW * (e.hp / e.maxHp).clamp(0.0, 1.0), 5),
          const Radius.circular(2.5),
        ),
        Paint()..color = SBColors.slash,
      );
    }

    // the knight
    canvas.save();
    canvas.translate(px - 45, kGroundY - 118);
    KnightPainter(
      facingLeft: facingLeft,
      attackT: attackAnim,
      walkPhase: walkPhase,
      rage: rageActive,
      hurtFlash: hurtFlash,
    ).paint(canvas, const Size(90, 118));
    canvas.restore();

    // slash arc effect while attacking
    if (attackAnim > 0) {
      final p = 1 - attackAnim / 0.26;
      final dir = facingLeft ? -1.0 : 1.0;
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = heavySwing ? 10 : 6
        ..color = SBColors.slash.withOpacity((1 - p).clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      final center = Offset(px + dir * 62, kGroundY - 62);
      final radius = heavySwing ? 74.0 : 58.0;
      final start = facingLeft ? math.pi * 0.9 - p * 2.2 : -0.3 - p * 2.2;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start, 1.6, false, arcPaint);
      // second fainter echo arc
      final echo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withOpacity(0.35 * (1 - p).clamp(0.0, 1.0));
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius * 0.8), start, 1.4, false, echo);
    }

    // particles
    for (final pt in particles) {
      final a = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(pt.x, pt.y),
        pt.size * a,
        Paint()..color = pt.color.withOpacity(a),
      );
    }

    // rage vignette
    if (rageActive) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, SBColors.rage.withOpacity(0.22)],
            stops: const [0.6, 1.0],
          ).createShader(Offset.zero & size),
      );
    }

    // hurt vignette
    if (hurtFlash > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, Colors.red.withOpacity(0.30 * hurtFlash.clamp(0.0, 1.0))],
            stops: const [0.55, 1.0],
          ).createShader(Offset.zero & size),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(GamePainter oldDelegate) => true; // animated every frame
}