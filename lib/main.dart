// Shadow Blade: Dark Knight - Phase 2 (image-art edition)
// Single-file Flutter game. Package: com.ahmedhosam.shadowblade
// pubspec dependencies: shared_preferences: ^2.3.2  and  audioplayers: ^5.2.1
// Assets required in assets/: bg1.jpg, knight_idle.png, knight_walk.png,
// knight_attack.png, knight_hurt.png, wolf.png, skeleton.png, sfx/*.ogg (8 files)

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';

// ---------- Logical game surface ----------
// The game thinks in logical units of height 540. The logical WIDTH adapts to
// the phone's real aspect ratio, so the world fills the whole screen with no
// black bars on any device.
const double kLogicalH = 540;
const double kGroundY = 440; // matches the stone floor in bg1.jpg

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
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
      home: const BootScreen(),
    );
  }
}

// ---------- Image assets ----------
class Art {
  static ui.Image? bg;
  static ui.Image? knightIdle;
  static ui.Image? knightWalk;
  static ui.Image? knightAttack;
  static ui.Image? knightHurt;
  static ui.Image? wolf;
  static ui.Image? skeleton;

  static Future<void> load() async {
    bg = await _img('assets/bg1.jpg');
    knightIdle = await _img('assets/knight_idle.png');
    knightWalk = await _img('assets/knight_walk.png');
    knightAttack = await _img('assets/knight_attack.png');
    knightHurt = await _img('assets/knight_hurt.png');
    wolf = await _img('assets/wolf.png');
    skeleton = await _img('assets/skeleton.png');
  }

  static Future<ui.Image> _img(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static bool get ready =>
      bg != null &&
      knightIdle != null &&
      knightWalk != null &&
      knightAttack != null &&
      knightHurt != null &&
      wolf != null &&
      skeleton != null;
}

// ---------- Sound effects ----------
class Sfx {
  static bool muted = false;
  static const List<String> names = [
    'sword_swing',
    'hit',
    'strong_hit',
    'enemy_kill',
    'wolf_growl',
    'skeleton_rattle',
    'coin_pickup',
    'rage_powerup',
  ];
  static final Map<String, AudioPlayer> _players = {};

  static Future<void> init() async {
    for (final n in names) {
      final p = AudioPlayer();
      try {
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setSource(AssetSource('sfx/$n.ogg'));
        _players[n] = p;
      } catch (_) {
        // Sound failed to load; the game stays playable in silence.
      }
    }
  }

  static void play(String name, {double volume = 1.0}) {
    if (muted) return;
    final p = _players[name];
    if (p == null) return;
    unawaited(() async {
      try {
        await p.stop();
        await p.play(AssetSource('sfx/$name.ogg'), volume: volume);
      } catch (_) {}
    }());
  }
}

// ---------- Save data (v2, migrates phase-1 coins/level) ----------
class SaveData {
  static const String _kBlob = 'sb2_save';
  static const String _kOldLevel = 'sb_unlocked_level';
  static const String _kOldCoins = 'sb_coins';

  int coins = 0;
  int unlockedLevel = 1;
  Set<String> owned = {'iron', 'darkknight'};
  String sword = 'iron';
  String armor = 'none';
  String character = 'darkknight';

  static Future<SaveData> load() async {
    final s = SaveData();
    try {
      final p = await SharedPreferences.getInstance();
      final blob = p.getString(_kBlob);
      if (blob != null) {
        final m = jsonDecode(blob) as Map<String, dynamic>;
        s.coins = (m['coins'] as num?)?.toInt() ?? 0;
        s.unlockedLevel = ((m['unlockedLevel'] as num?)?.toInt() ?? 1).clamp(1, kLevels.length);
        s.owned = Set<String>.from((m['owned'] as List?)?.map((e) => '$e') ?? ['iron', 'darkknight']);
        s.sword = '${m['sword'] ?? 'iron'}';
        s.armor = '${m['armor'] ?? 'none'}';
        s.character = '${m['character'] ?? 'darkknight'}';
        Sfx.muted = m['muted'] == true;
      } else {
        // migrate phase 1 progress
        s.coins = math.max(0, p.getInt(_kOldCoins) ?? 0);
        s.unlockedLevel = (p.getInt(_kOldLevel) ?? 1).clamp(1, kLevels.length);
      }
      s.owned.add('iron');
      s.owned.add('darkknight');
      if (!s.owned.contains(s.sword)) s.sword = 'iron';
      if (s.armor != 'none' && !s.owned.contains(s.armor)) s.armor = 'none';
      if (!s.owned.contains(s.character)) s.character = 'darkknight';
    } catch (_) {}
    return s;
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kBlob, jsonEncode({
        'coins': coins,
        'unlockedLevel': unlockedLevel,
        'owned': owned.toList(),
        'sword': sword,
        'armor': armor,
        'character': character,
        'muted': Sfx.muted,
      }));
    } catch (_) {}
  }
}

// ---------- Store catalog (prices from the approved design doc) ----------
class StoreItem {
  final String id;
  final String slot; // 'sword', 'armor', 'character'
  final String name;
  final String effect;
  final int price;
  const StoreItem(this.id, this.slot, this.name, this.effect, this.price);
}

const List<StoreItem> kStore = [
  // swords
  StoreItem('iron', 'sword', 'Iron Sword', 'Your starting blade.', 0),
  StoreItem('flame', 'sword', 'Flame Sword', '+35% damage, fiery slash trail.', 500),
  StoreItem('storm', 'sword', 'Storm Sword', '+20% damage, attacks 25% faster.', 1200),
  StoreItem('crimson', 'sword', 'Crimson Blood Sword', '+80% damage, longer reach.', 2500),
  // armors
  StoreItem('cloak', 'armor', 'Shadow Cloak', 'Long flowing cloak, +5% move speed.', 400),
  StoreItem('knightarmor', 'armor', 'Knight Armor', 'You take 20% less damage.', 900),
  StoreItem('darklord', 'armor', 'Dark Lord Armor', 'You take 35% less damage, RAGE fills 25% faster.', 2000),
  // characters
  StoreItem('darkknight', 'character', 'Dark Knight', 'The one and only. Balanced fighter.', 0),
  StoreItem('desert', 'character', 'Desert Warrior', '18% faster, slightly less health.', 3000),
  StoreItem('horse', 'character', 'Horse-Fused Knight', 'Bigger and harder: +40% health, +15% damage, a bit slower.', 7500),
];

StoreItem itemById(String id) => kStore.firstWhere((e) => e.id == id,
    orElse: () => kStore.first);

// ---------- Derived hero stats ----------
class HeroStats {
  final double hpMul;
  final double speedMul;
  final double dmgMul;
  final double takenMul;
  final double rageGainMul;
  final double attackCd;
  final double rangeBonus;
  final double scale;
  final Color? tint;
  final Color trail;

  const HeroStats({
    required this.hpMul,
    required this.speedMul,
    required this.dmgMul,
    required this.takenMul,
    required this.rageGainMul,
    required this.attackCd,
    required this.rangeBonus,
    required this.scale,
    required this.tint,
    required this.trail,
  });

  static HeroStats build(SaveData s) {
    double hp = 1, spd = 1, dmg = 1, taken = 1, rageGain = 1, cd = 0.34, range = 0, scale = 1;
    Color? tint;
    Color trail = const Color(0xFFFF3355);
    switch (s.sword) {
      case 'flame':
        dmg *= 1.35;
        trail = const Color(0xFFFF7722);
        break;
      case 'storm':
        dmg *= 1.20;
        cd = 0.27;
        trail = const Color(0xFF9FD8FF);
        break;
      case 'crimson':
        dmg *= 1.80;
        range = 22;
        trail = const Color(0xFFB8002E);
        break;
    }
    switch (s.armor) {
      case 'cloak':
        spd *= 1.05;
        break;
      case 'knightarmor':
        taken *= 0.80;
        break;
      case 'darklord':
        taken *= 0.65;
        rageGain *= 1.25;
        break;
    }
    switch (s.character) {
      case 'desert':
        hp = 0.85;
        spd *= 1.18;
        dmg *= 0.95;
        tint = const Color(0xFFFFE0B0);
        break;
      case 'horse':
        hp = 1.40;
        dmg *= 1.15;
        spd *= 0.92;
        scale = 1.14;
        tint = const Color(0xFFD9C8FF);
        break;
    }
    return HeroStats(
      hpMul: hp,
      speedMul: spd,
      dmgMul: dmg,
      takenMul: taken,
      rageGainMul: rageGain,
      attackCd: cd,
      rangeBonus: range,
      scale: scale,
      tint: tint,
      trail: trail,
    );
  }
}

// ---------- Levels (World 1, first three) ----------
class WaveDef {
  final int wolves;
  final int skeletons;
  const WaveDef({this.wolves = 0, this.skeletons = 0});
}

class LevelDef {
  final String name;
  final List<WaveDef> waves;
  final int coinReward;
  const LevelDef(this.name, this.waves, this.coinReward);
}

const List<LevelDef> kLevels = [
  LevelDef('Ruins Gate', [WaveDef(wolves: 3), WaveDef(wolves: 4)], 50),
  LevelDef('Castle Wall', [WaveDef(wolves: 4), WaveDef(wolves: 4, skeletons: 1)], 80),
  LevelDef('Burned Courtyard', [WaveDef(wolves: 3, skeletons: 1), WaveDef(wolves: 4, skeletons: 2)], 120),
];

// ---------- Boot screen: loads art + sounds + save, then shows the menu ----------
class BootScreen extends StatefulWidget {
  const BootScreen({super.key});

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen> {
  String _status = 'Summoning the Dark Knight...';

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await Art.load();
      await Sfx.init();
      final save = await SaveData.load();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => MenuScreen(save: save)),
      );
    } catch (e) {
      setState(() => _status = 'Failed to load assets.\nCheck that all asset files are in the assets folder.\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 42,
              height: 42,
              child: CircularProgressIndicator(color: Color(0xFFFF3355), strokeWidth: 3),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Shared style ----------
class SB {
  static const Color accent = Color(0xFFFF3355);
  static const Color coin = Color(0xFFFFC93C);
  static const Color panel = Color(0xFF160A18);
}

Widget glowTitle(String text, double size) {
  return Text(
    text,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: 5,
      color: Colors.white,
      shadows: [
        const Shadow(color: SB.accent, blurRadius: 26),
        const Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 3)),
      ],
    ),
  );
}

// ---------- Main menu ----------
class MenuScreen extends StatefulWidget {
  final SaveData save;
  const MenuScreen({super.key, required this.save});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  SaveData get save => widget.save;

  Future<void> _play() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(save: save, startLevel: save.unlockedLevel),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _openStore() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => StoreScreen(save: save),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: SB.panel,
        title: const Text('Reset progress?'),
        content: const Text('Coins, levels and purchases will be wiped.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('RESET', style: TextStyle(color: SB.accent))),
        ],
      ),
    );
    if (sure == true) {
      setState(() {
        save.coins = 0;
        save.unlockedLevel = 1;
        save.owned = {'iron', 'darkknight'};
        save.sword = 'iron';
        save.armor = 'none';
        save.character = 'darkknight';
      });
      await save.save();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // background art filling the whole screen, no bars
          SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: 2202,
                height: 941,
                child: RawImage(image: Art.bg, fit: BoxFit.fill),
              ),
            ),
          ),
          Container(color: Colors.black.withOpacity(0.25)),
          SafeArea(
            child: Row(
              children: [
                // left: title + buttons
                Expanded(
                  flex: 5,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      glowTitle('SHADOW BLADE', 44),
                      const Text(
                        'DARK KNIGHT',
                        style: TextStyle(fontSize: 16, letterSpacing: 8, color: Color(0xFFFFB199), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 26),
                      Text(
                        'LEVEL ${save.unlockedLevel}  •  ${save.coins} COINS',
                        style: const TextStyle(color: SB.coin, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 1.5),
                      ),
                      const SizedBox(height: 18),
                      _menuButton('PLAY', SB.accent, _play),
                      const SizedBox(height: 12),
                      _menuButton('STORE', const Color(0xFF3A2545), _openStore),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: () => setState(() => Sfx.muted = !Sfx.muted),
                            icon: Icon(Sfx.muted ? Icons.volume_off : Icons.volume_up, color: Colors.white54),
                          ),
                          TextButton(
                            onPressed: _reset,
                            child: const Text('RESET PROGRESS', style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // right: the knight
                Expanded(
                  flex: 6,
                  child: Center(
                    child: FractionallySizedBox(
                      heightFactor: 0.86,
                      child: RawImage(image: Art.knightIdle, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuButton(String label, Color color, VoidCallback onTap) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(210, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 8,
        shadowColor: SB.accent,
      ),
      child: Text(label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 2)),
    );
  }
}

// ---------- Store ----------
class StoreScreen extends StatefulWidget {
  final SaveData save;
  const StoreScreen({super.key, required this.save});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  String _tab = 'sword';

  SaveData get save => widget.save;

  String _equippedOf(String slot) {
    switch (slot) {
      case 'sword':
        return save.sword;
      case 'armor':
        return save.armor;
      default:
        return save.character;
    }
  }

  Future<void> _equip(StoreItem it) async {
    setState(() {
      switch (it.slot) {
        case 'sword':
          save.sword = it.id;
          break;
        case 'armor':
          save.armor = it.id;
          break;
        default:
          save.character = it.id;
      }
    });
    await save.save();
    Sfx.play('coin_pickup', volume: 0.5);
  }

  Future<void> _buy(StoreItem it) async {
    if (save.coins < it.price) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Not enough coins. Clear levels to earn more.'),
        duration: Duration(seconds: 2),
      ));
      return;
    }
    setState(() {
      save.coins -= it.price;
      save.owned.add(it.id);
    });
    await save.save();
    Sfx.play('rage_powerup', volume: 0.6);
    await _equip(it);
  }

  @override
  Widget build(BuildContext context) {
    final items = kStore.where((e) => e.slot == _tab).toList();
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(width: 2202, height: 941, child: RawImage(image: Art.bg, fit: BoxFit.fill)),
            ),
          ),
          Container(color: Colors.black.withOpacity(0.72)),
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    glowTitle('STORE', 24),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        '${save.coins} COINS',
                        style: const TextStyle(color: SB.coin, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _tabButton('SWORDS', 'sword'),
                    _tabButton('ARMOR', 'armor'),
                    _tabButton('HEROES', 'character'),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _itemCard(items[i]),
                  ),
                ),
              ],
            ),
          ),
                  ],
      ),
    );
  }

  Widget _tabButton(String label, String tab) {
    final on = _tab == tab;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: GestureDetector(
        onTap: () => setState(() => _tab = tab),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: on ? SB.accent : Colors.white10,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? SB.accent : Colors.white24),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? Colors.white : Colors.white60,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemCard(StoreItem it) {
    final owned = save.owned.contains(it.id);
    final equipped = _equippedOf(it.slot) == it.id;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SB.panel.withOpacity(0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: equipped ? SB.accent : Colors.white12, width: equipped ? 2 : 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 3),
                Text(it.effect, style: const TextStyle(fontSize: 13, color: Colors.white60, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (equipped)
            const Text('EQUIPPED', style: TextStyle(color: SB.accent, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1))
          else if (owned)
            _cardButton('EQUIP', Colors.white24, () => _equip(it))
          else
            _cardButton('${it.price} COINS', const Color(0xFF6B4A12), () => _buy(it)),
        ],
      ),
    );
  }

  Widget _cardButton(String label, Color color, VoidCallback onTap) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }
}

// ---------- Entities ----------
class Enemy {
  final String type; // 'wolf' | 'skeleton'
  double x;
  double vx = 0;
  double hp;
  final double maxHp;
  final double maxSpeed;
  final double damage;
  final double range;
  final int coinValue;
  double attackCd = 0.6;
  double windup = 0; // >0 while telegraphing the strike
  double hitFlash = 0;
  double kb = 0;
  double animT = 0;
  bool facingLeft = true;
  bool dead = false;
  double deathT = 0;

  Enemy.wolf(double startX)
      : type = 'wolf',
        x = startX,
        maxHp = 30,
        hp = 30,
        maxSpeed = 175,
        damage = 8,
        range = 58,
        coinValue = 5;

  Enemy.skeleton(double startX)
      : type = 'skeleton',
        x = startX,
        maxHp = 85,
        hp = 85,
        maxSpeed = 98,
        damage = 14,
        range = 66,
        coinValue = 12;

  bool get isWolf => type == 'wolf';
  double get windupTime => isWolf ? 0.26 : 0.34;
}

class Particle {
  double x, y, vx, vy, life, maxLife, size;
  Color color;
  Particle(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color)
      : maxLife = life;
}

class CoinDrop {
  double x, y, vy;
  final int value;
  bool collected = false;
  CoinDrop(this.x, this.y, this.vy, this.value);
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

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final Stopwatch _clock = Stopwatch();

  double _arenaW = 960; // set from LayoutBuilder
  double _scale = 1; // logical -> real px

  double _time = 0;
  late HeroStats _stats;

  // player
  double _px = 200;
  double _vx = 0;
  double _lunge = 0; // decaying attack lunge velocity
  double _hp = 100;
  double get _maxHp => 100 * _stats.hpMul;
  bool _facingLeft = false;
  double _attackT = 0; // swing animation timer
  double _attackCd = 0;
  double _pendingHit = -1; // countdown until the swing lands
  bool _pendingHeavy = false;
  double _hurtFlash = 0;
  double _hurtCd = 0;
  int _combo = 0;
  double _comboTimer = 0;
  double _rage = 0;
  double _rageActive = 0;
  int _hitCount = 0;
  double _dashT = 0;
  double _dashCd = 0;
  double _hitStop = 0;
  double _shakeT = 0;

  // input (floating joystick, tracked by pointer id)
  int? _joyPointer;
  Offset _joyBase = Offset.zero; // real px
  Offset _joyVec = Offset.zero; // -1..1 logical
  static const double _joyRadius = 60; // real px

  // world
  int _levelIndex = 0;
  int _waveIndex = 0;
  double _waveDelay = 0;
  double _bannerT = 0;
  String _banner = '';
  final List<Enemy> _enemies = [];
  final List<Particle> _particles = [];
  final List<CoinDrop> _coins = [];
  final math.Random _rng = math.Random();

  GamePhase _phase = GamePhase.playing;

  LevelDef get _level => kLevels[_levelIndex];

  @override
  void initState() {
    super.initState();
    _stats = HeroStats.build(widget.save);
    _levelIndex = (widget.startLevel - 1).clamp(0, kLevels.length - 1);
    _hp = _maxHp;
    _ticker = AnimationController(vsync: this, duration: const Duration(hours: 1))
      ..addListener(_tick);
    _ticker.forward();
    _clock.start();
    _banner = 'LEVEL ${_levelIndex + 1}: ${_level.name.toUpperCase()}';
    _bannerT = 2.4;
    _waveDelay = 1.0;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // ---------- main loop ----------
  void _tick() {
    final dtMs = _clock.elapsedMilliseconds;
    _clock.reset();
    _clock.start();
    double dt = dtMs / 1000.0;
    if (dt > 1 / 30) dt = 1 / 30;
    if (_hitStop > 0) {
      _hitStop -= dt;
      dt *= 0.15;
    }
    if (_phase == GamePhase.playing) _update(dt);
    if (mounted) setState(() {});
  }

  // ---------- update ----------
  void _update(double dt) {
    _time += dt;
    if (_bannerT > 0) _bannerT -= dt;
    if (_shakeT > 0) _shakeT -= dt;
    if (_hurtFlash > 0) _hurtFlash -= dt * 3;
    if (_hurtCd > 0) _hurtCd -= dt;
    if (_attackCd > 0) _attackCd -= dt;
    if (_attackT > 0) _attackT -= dt;
    if (_rageActive > 0) _rageActive -= dt;
    if (_dashT > 0) _dashT -= dt;
    if (_dashCd > 0) _dashCd -= dt;
    if (_comboTimer > 0) {
      _comboTimer -= dt;
      if (_comboTimer <= 0) _combo = 0;
    }

    // --- smooth movement: accelerate toward joystick target speed ---
    final maxSpeed = 300 * _stats.speedMul * (_rageActive > 0 ? 1.15 : 1.0);
    double target = _joyVec.dx * maxSpeed;
    if (_attackT > 0.06) target *= 0.45; // attacking slows you, never freezes you
    if (_dashT > 0) {
      _vx = (_facingLeft ? -1.0 : 1.0) * 820 * _stats.speedMul;
      if (_rng.nextDouble() < 0.6) {
        _particles.add(Particle(_px, kGroundY - 8, -_vx * 0.08, -30 - _rng.nextDouble() * 40,
            0.3, 3, const Color(0x66FFFFFF)));
      }
    } else {
      final accel = (target.abs() > _vx.abs()) ? 2600.0 : 3400.0;
      final dv = target - _vx;
      final step = accel * dt;
      _vx += dv.clamp(-step, step);
    }
    if (_lunge.abs() > 1) {
      _lunge *= math.pow(0.0005, dt); // fast decay
    } else {
      _lunge = 0;
    }
    _px += (_vx + _lunge) * dt;
    _px = _px.clamp(46.0, _arenaW - 46.0);
    if (_vx.abs() > 30) _facingLeft = _vx < 0;

    // dust while running
    if (_vx.abs() > 200 && _rng.nextDouble() < 0.25) {
      _particles.add(Particle(_px - _vx.sign * 20, kGroundY - 4, -_vx * 0.05,
          -20 - _rng.nextDouble() * 30, 0.35, 2.5, const Color(0x55FFCC99)));
    }

    // --- pending sword hit lands mid-swing ---
    if (_pendingHit >= 0) {
      _pendingHit -= dt;
      if (_pendingHit < 0) _applyHit(_pendingHeavy);
    }

    // --- waves ---
    final alive = _enemies.where((e) => !e.dead).toList();
    if (alive.isEmpty) {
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
      e.animT += dt;
      if (e.dead) {
        e.deathT += dt;
        continue;
      }
      if (e.hitFlash > 0) e.hitFlash -= dt * 4;
      if (e.attackCd > 0) e.attackCd -= dt;
      if (e.kb.abs() > 1) {
        e.x += e.kb * dt;
        e.kb *= math.pow(0.001, dt);
      }
      final dx = _px - e.x;
      e.facingLeft = dx < 0;
      final dist = dx.abs();
      if (e.windup > 0) {
        e.windup -= dt;
        e.vx = 0;
        if (e.windup <= 0 && dist < e.range + 18) {
          _damagePlayer(e.damage, e.x);
        }
      } else if (dist > e.range) {
        // accelerate toward the player (no more robotic constant speed)
        final dir = dx.sign;
        e.vx += dir * 900 * dt;
        e.vx = e.vx.clamp(-e.maxSpeed, e.maxSpeed);
        e.x += e.vx * dt;
      } else {
        e.vx *= 0.8;
        if (e.attackCd <= 0) {
          e.attackCd = e.isWolf ? 1.1 : 1.4;
          e.windup = e.windupTime; // telegraphed strike: dodgeable
        }
      }
      // light separation
      for (final o in _enemies) {
        if (identical(o, e) || o.dead) continue;
        final d = e.x - o.x;
        if (d.abs() < 36 && d.abs() > 0.01) e.x += d.sign * 26 * dt;
      }
      e.x = e.x.clamp(20.0, _arenaW - 20.0);
    }
    _enemies.removeWhere((e) => e.dead && e.deathT > 0.5);

    // --- coins ---
    for (final c in _coins) {
      if (c.collected) continue;
      c.vy += 900 * dt;
      c.y += c.vy * dt;
      if (c.y > kGroundY - 8) {
        c.y = kGroundY - 8;
        c.vy = 0;
      }
      final dx = _px - c.x;
      final dy = (kGroundY - 26) - c.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < 130) {
        c.x += dx / d * 420 * dt;
        c.y += dy / d * 420 * dt;
      }
      if (d < 26) {
        c.collected = true;
        widget.save.coins += c.value;
        Sfx.play('coin_pickup', volume: 0.7);
        _burst(c.x, c.y, SB.coin, 5, 80);
        widget.save.save();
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
    _banner = 'WAVE $_waveIndex / ${_level.waves.length}';
    _bannerT = 1.6;
    _waveDelay = 2.0;
    var played = false;
    for (var i = 0; i < w.wolves; i++) {
      final left = i.isEven;
      _enemies.add(Enemy.wolf(left ? 30 + i * 16 : _arenaW - 30 - i * 16));
    }
    for (var i = 0; i < w.skeletons; i++) {
      final left = (i + 1).isEven;
      _enemies.add(Enemy.skeleton(left ? 60 + i * 22 : _arenaW - 60 - i * 22));
    }
    if (w.wolves > 0) {
      Sfx.play('wolf_growl', volume: 0.8);
      played = true;
    }
    if (w.skeletons > 0) {
      Sfx.play('skeleton_rattle', volume: played ? 0.5 : 0.8);
    }
  }

  void _damagePlayer(double dmg, double fromX) {
    if (_dashT > 0) return; // dash i-frames
    if (_hurtCd > 0) return;
    _hurtCd = 0.35;
    final real = dmg * _stats.takenMul * (_rageActive > 0 ? 0.6 : 1.0);
    _hp = math.max(0, _hp - real);
    _hurtFlash = 1;
    _shakeT = 0.18;
    _vx += (_px - fromX).sign * 200;
    Sfx.play('hit', volume: 0.55);
    _burst(_px, kGroundY - 70, const Color(0xFFD32F2F), 8, 130);
    if (_hp <= 0) {
      _phase = GamePhase.gameOver;
      widget.save.save(); // coins are always kept
    }
  }

  void _attack() {
    if (_phase != GamePhase.playing) return;
    if (_attackCd > 0) return;
    _attackCd = _stats.attackCd;
    _attackT = 0.24;
    _hitCount++;
    _pendingHeavy = _hitCount % 3 == 0;
    _pendingHit = 0.10; // the blade lands mid-swing, not on the tap
    _lunge = (_facingLeft ? -1 : 1) * (_pendingHeavy ? 420 : 300);
    Sfx.play('sword_swing', volume: 0.8);
  }

  void _applyHit(bool heavy) {
    final dmg = (heavy ? 26.0 : 12.0) *
        _stats.dmgMul *
        (_rageActive > 0 ? 2.0 : 1.0);
    final range = 122 + _stats.rangeBonus + (heavy ? 16 : 0);
    var hitAny = false;
    for (final e in List<Enemy>.from(_enemies)) {
      if (e.dead) continue;
      final dx = e.x - _px;
      final inFront = _facingLeft ? dx < 26 : dx > -26;
      if (inFront && dx.abs() < range) {
        hitAny = true;
        e.hp -= dmg;
        e.hitFlash = 1;
        e.kb = (_facingLeft ? -1 : 1) * (heavy ? 300 : 170);
        Sfx.play(heavy ? 'strong_hit' : 'hit', volume: heavy ? 0.9 : 0.7);
        _burst(e.x, kGroundY - (e.isWolf ? 30 : 60), _stats.trail, heavy ? 14 : 8, 170);
        if (e.hp <= 0) _killEnemy(e, heavy);
      }
    }
    if (hitAny) {
      _combo++;
      _comboTimer = 1.6;
      _rage = math.min(100, _rage + 9 * _stats.rageGainMul);
      if (heavy) {
        _shakeT = 0.14;
        _hitStop = 0.07; // brief hit-stop: heavy hits feel heavy
      }
      if (_rage >= 100 && _rageActive <= 0) {
        _rage = 0;
        _rageActive = 5;
        _banner = 'RAGE! DOUBLE DAMAGE';
        _bannerT = 1.6;
        Sfx.play('rage_powerup');
      }
    }
  }

  void _dash() {
    if (_phase != GamePhase.playing) return;
    if (_dashCd > 0) return;
    _dashCd = 2.2;
    _dashT = 0.18;
    Sfx.play('sword_swing', volume: 0.4);
    _burst(_px, kGroundY - 10, const Color(0x88FFFFFF), 10, 120);
  }

  void _killEnemy(Enemy e, bool heavy) {
    e.dead = true;
    e.deathT = 0;
    Sfx.play('enemy_kill', volume: 0.8);
    final bonus = _combo ~/ 5;
    _coins.add(CoinDrop(e.x, kGroundY - 50, -230, e.coinValue + bonus));
    _burst(e.x, kGroundY - 40, const Color(0xFF1A0B20), 16, 210);
    if (heavy) _hitStop = 0.08;
  }

  Future<void> _clearLevel() async {
    widget.save.coins += _level.coinReward;
    if (_levelIndex + 1 < kLevels.length) {
      widget.save.unlockedLevel = math.max(widget.save.unlockedLevel, _levelIndex + 2);
      _phase = GamePhase.levelClear;
    } else {
      _phase = GamePhase.worldDone;
    }
    await widget.save.save();
  }

  void _nextLevel() {
    setState(() {
      _levelIndex++;
      _resetRun(fullHeal: true);
      _banner = 'LEVEL ${_levelIndex + 1}: ${_level.name.toUpperCase()}';
      _bannerT = 2.2;
    });
  }

  void _retryLevel() {
    setState(() {
      _resetRun(fullHeal: true);
      _banner = 'TRY AGAIN - YOUR COINS ARE SAFE';
      _bannerT = 2.0;
    });
  }

  void _resetRun({required bool fullHeal}) {
    _waveIndex = 0;
    _waveDelay = 1.0;
    if (fullHeal) _hp = _maxHp;
    _combo = 0;
    _rage = 0;
    _rageActive = 0;
    _enemies.clear();
    _coins.clear();
    _particles.clear();
    _px = _arenaW * 0.3;
    _vx = 0;
    _lunge = 0;
    _pendingHit = -1;
    _phase = GamePhase.playing;
  }

  void _burst(double x, double y, Color color, int n, double spread) {
    for (var i = 0; i < n; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final s = spread * (0.4 + _rng.nextDouble() * 0.6);
      _particles.add(Particle(
        x, y,
        math.cos(a) * s,
        math.sin(a) * s - 60,
        0.35 + _rng.nextDouble() * 0.3,
        2 + _rng.nextDouble() * 3,
        color,
      ));
    }
  }

  // ---------- input: floating joystick on the left half ----------
  void _onPointerDown(PointerDownEvent e, Size screen) {
    if (_phase != GamePhase.playing) return;
    final inLeftZone = e.localPosition.dx < screen.width * 0.45 &&
        e.localPosition.dy > screen.height * 0.35;
    if (inLeftZone && _joyPointer == null) {
      _joyPointer = e.pointer;
      _joyBase = e.localPosition;
      _joyVec = Offset.zero;
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (e.pointer != _joyPointer) return;
    var v = e.localPosition - _joyBase;
    if (v.distance > _joyRadius) v = v / v.distance * _joyRadius;
    _joyVec = Offset(v.dx / _joyRadius, 0);
  }

  void _onPointerUp(int pointer) {
    if (pointer == _joyPointer) {
      _joyPointer = null;
      _joyVec = Offset.zero;
    }
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, c) {
          final screen = Size(c.maxWidth, c.maxHeight);
          _scale = screen.height / kLogicalH;
          _arenaW = screen.width / _scale;
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _onPointerDown(e, screen),
            onPointerMove: _onPointerMove,
            onPointerUp: (e) => _onPointerUp(e.pointer),
            onPointerCancel: (e) => _onPointerUp(e.pointer),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // world (fills the whole screen)
                CustomPaint(
                  size: screen,
                  painter: GameWorldPainter(
                    t: _time,
                    scale: _scale,
                    arenaW: _arenaW,
                    px: _px,
                    vx: _vx,
                    hp: _hp,
                    maxHp: _maxHp,
                    facingLeft: _facingLeft,
                    attackT: _attackT,
                    hurtFlash: _hurtFlash,
                    dashing: _dashT > 0,
                    rageActive: _rageActive > 0,
                    heavySwing: _pendingHeavy && _attackT > 0,
                    stats: _stats,
                    enemies: _enemies,
                    particles: _particles,
                    coins: _coins,
                    shakeT: _shakeT,
                  ),
                ),
                _buildJoystickUi(screen),
                _buildButtons(screen),
                _buildHud(screen),
                if (_bannerT > 0) _buildBanner(),
                if (_phase == GamePhase.paused) _buildPauseOverlay(),
                if (_phase == GamePhase.levelClear) _buildClearOverlay(),
                if (_phase == GamePhase.gameOver) _buildGameOverOverlay(),
                if (_phase == GamePhase.worldDone) _buildWorldDoneOverlay(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildJoystickUi(Size screen) {
    if (_joyPointer == null) return const SizedBox.shrink();
    final knob = _joyBase + _joyVec * _joyRadius;
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: _joyBase.dx - _joyRadius,
            top: _joyBase.dy - _joyRadius,
            child: Container(
              width: _joyRadius * 2,
              height: _joyRadius * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
                border: Border.all(color: Colors.white30, width: 2),
              ),
              name: shadow_blade
                          ),
          ),
          Positioned(
            left: knob.dx - 28,
            top: knob.dy - 28,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.22),
                border: Border.all(color: Colors.white54, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButtons(Size screen) {
    final cd = (_attackCd / _stats.attackCd).clamp(0.0, 1.0);
    final dashCd = (_dashCd / 2.2).clamp(0.0, 1.0);
    return Stack(
      children: [
        // attack
        Positioned(
          right: 26,
          bottom: 34,
          child: GestureDetector(
            onTapDown: (_) => _attack(),
            child: _roundButton(
              size: 92,
              child: const Text('⚔️', style: TextStyle(fontSize: 38)),
              progress: cd > 0 ? 1 - cd : null,
              glow: true,
            ),
          ),
        ),
        // dash
        Positioned(
          right: 136,
          bottom: 44,
          child: GestureDetector(
            onTapDown: (_) => _dash(),
            child: _roundButton(
              size: 64,
              child: const Icon(Icons.double_arrow, color: Colors.white, size: 30),
              progress: dashCd > 0 ? 1 - dashCd : null,
              glow: false,
            ),
          ),
        ),
        // two locked skill slots (later phases)
        Positioned(
          right: 216,
          bottom: 52,
          child: Row(
            children: List.generate(
              2,
              (i) => Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black45,
                  border: Border.all(color: Colors.white12),
                ),
                child: const Icon(Icons.lock, color: Colors.white24, size: 17),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _roundButton({required double size, required Widget child, double? progress, required bool glow}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [Color(0xFFFF5566), Color(0xFF8A0F22)]),
        border: Border.all(color: Colors.white30, width: 2.5),
        boxShadow: glow
            ? const [BoxShadow(color: Color(0x88FF2233), blurRadius: 16, spreadRadius: 2)]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          child,
          if (progress != null)
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 3.5,
                color: Colors.white70,
                backgroundColor: Colors.transparent,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHud(Size screen) {
    return Stack(
      children: [
        // hp bar (top-left)
        Positioned(
          left: 14,
          top: 12,
          child: Row(
            children: [
              const Icon(Icons.shield, color: Colors.white70, size: 18),
              const SizedBox(width: 6),
              Container(
                width: 160,
                height: 15,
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
                        colors: _hp > _maxHp * 0.3
                            ? const [Color(0xFF4CAF50), Color(0xFF81C784)]
                            : const [Color(0xFFD32F2F), Color(0xFFFF7043)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // level + wave (top-center)
        Positioned(
          top: 10,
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
                '${_level.name.toUpperCase()}  •  WAVE ${math.max(1, math.min(_waveIndex, _level.waves.length))}/${_level.waves.length}',
                style: const TextStyle(fontSize: 13, color: Colors.white, letterSpacing: 1),
              ),
            ),
          ),
        ),
        // coins + pause (top-right)
        Positioned(
          right: 14,
          top: 10,
          child: Row(
            children: [
              Text(
                '${widget.save.coins} 🪙',
                style: const TextStyle(fontSize: 15, color: SB.coin, fontWeight: FontWeight.w700),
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
                  child: const Icon(Icons.pause, color: Colors.white, size: 19),
                ),
              ),
            ],
          ),
        ),
        // combo
        if (_combo >= 2)
          Positioned(
            left: 18,
            top: 46,
            child: Text(
              '🔥 COMBO x$_combo',
              style: TextStyle(
                fontSize: 17 + math.min(_combo * 0.4, 8.0),
                fontWeight: FontWeight.w900,
                color: _combo >= 8 ? SB.accent : Colors.orangeAccent,
                shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
              ),
            ),
          ),
        // rage bar (bottom-center)
        Positioned(
          bottom: 12,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 210,
              height: 11,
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
                          ? const [Color(0xFFFFFF66), Color(0xFFFF5722)]
                          : const [Color(0xFFFF5722), Color(0xFFFF8A50)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBanner() {
    return Positioned(
      top: 90,
      left: 0,
      right: 0,
      child: Center(
        child: Opacity(
          opacity: (_bannerT / 0.4).clamp(0.0, 1.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SB.accent.withOpacity(0.6), width: 2),
            ),
            child: Text(
              _banner,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- overlays ----------
  Widget _overlayShell({required String title, required List<Widget> body}) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.80),
        child: Center(
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: SB.panel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SB.accent.withOpacity(0.5), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x66FF2233), blurRadius: 30)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.5)),
                const SizedBox(height: 14),
                ...body,
              ],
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
          backgroundColor: color ?? SB.accent,
          foregroundColor: Colors.white,
          minimumSize: const Size(210, 42),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1)),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return _overlayShell(
      title: 'PAUSED',
      body: [
        Text('Coins: ${widget.save.coins} 🪙', style: const TextStyle(color: Colors.white70)),
        _overlayButton(
          Sfx.muted ? 'SOUND: OFF' : 'SOUND: ON',
          () => setState(() {
            Sfx.muted = !Sfx.muted;
            widget.save.save();
          }),
          color: const Color(0xFF3A2545),
        ),
        _overlayButton('RESUME', () => setState(() => _phase = GamePhase.playing)),
        _overlayButton('RESTART LEVEL', _retryLevel, color: const Color(0xFF3A2545)),
        _overlayButton('QUIT TO MENU', () => Navigator.of(context).pop(), color: const Color(0xFF3A2545)),
      ],
    );
  }

  Widget _buildClearOverlay() {
    return _overlayShell(
      title: 'LEVEL CLEAR! 🏆',
      body: [
        Text('Level bonus: +${_level.coinReward} 🪙', style: const TextStyle(color: SB.coin, fontSize: 16)),
        Text('Balance: ${widget.save.coins} 🪙', style: const TextStyle(color: Colors.white70)),
        _overlayButton('NEXT LEVEL', _nextLevel),
        _overlayButton('MENU', () => Navigator.of(context).pop(), color: const Color(0xFF3A2545)),
      ],
    );
  }

  Widget _buildGameOverOverlay() {
    return _overlayShell(
      title: 'YOU FELL 💀',
      body: [
        const Text('Your coins are safe. Get up, knight.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.5)),
        _overlayButton('TRY AGAIN', _retryLevel),
        _overlayButton('MENU', () => Navigator.of(context).pop(), color: const Color(0xFF3A2545)),
      ],
    );
  }

  Widget _buildWorldDoneOverlay() {
    return _overlayShell(
      title: 'WORLD 1 CLEARED! 👑',
      body: [
        const Text(
          'You cleared the first three levels of the Burned Castle Ruins. The boss and the rest of the world arrive in the next phase.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, height: 1.5),
        ),
        const SizedBox(height: 6),
        Text('Balance: ${widget.save.coins} 🪙 - spend it in the STORE',
            style: const TextStyle(color: SB.coin, fontSize: 14)),
        _overlayButton('PLAY AGAIN', () {
          _levelIndex = 0;
          _retryLevel();
        }),
        _overlayButton('MENU', () => Navigator.of(context).pop(), color: const Color(0xFF3A2545)),
      ],
    );
  }
}

// ---------- World painter: everything inside the game world ----------
class GameWorldPainter extends CustomPainter {
  final double t;
  final double scale; // logical -> real px
  final double arenaW;
  final double px, vx, hp, maxHp;
  final bool facingLeft;
  final double attackT;
  final double hurtFlash;
  final bool dashing;
  final bool rageActive;
  final bool heavySwing;
  final HeroStats stats;
  final List<Enemy> enemies;
  final List<Particle> particles;
  final List<CoinDrop> coins;
  final double shakeT;

  static const double knightFeet = 700 / 720;
  static const double wolfFeet = 405 / 420;
  static const double skeletonFeet = 600 / 620;

  GameWorldPainter({
    required this.t,
    required this.scale,
    required this.arenaW,
    required this.px,
    required this.vx,
    required this.hp,
    required this.maxHp,
    required this.facingLeft,
    required this.attackT,
    required this.hurtFlash,
    required this.dashing,
    required this.rageActive,
    required this.heavySwing,
    required this.stats,
    required this.enemies,
    required this.particles,
    required this.coins,
    required this.shakeT,
  });

  void _sprite(Canvas canvas, ui.Image img, double x, double dispH, double feetFrac,
      bool flip, {Color? tint, double opacity = 1, double dy = 0, double tilt = 0}) {
    final dispW = img.width / img.height * dispH;
    final dst = Rect.fromLTWH(x - dispW / 2, kGroundY - dispH * feetFrac + dy, dispW, dispH);
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (tint != null) paint.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
    if (opacity < 1) paint.color = Colors.white.withOpacity(opacity.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(x, kGroundY);
    if (tilt != 0) canvas.rotate(tilt);
    if (flip) canvas.scale(-1, 1);
    canvas.translate(-x, -kGroundY);
    canvas.drawImageRect(img, src, dst, paint);
    canvas.restore();
  }

  void _shadow(Canvas canvas, double x, double w) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, kGroundY + 6), width: w, height: 12),
      Paint()..color = Colors.black.withOpacity(0.35),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    if (shakeT > 0) {
      final m = shakeT * 26;
      canvas.translate(math.sin(t * 90) * m, math.cos(t * 70) * m * 0.6);
    }

    // ---- background, mirror-tiled so it always covers the full width ----
    final bg = Art.bg!;
    final bgW = bg.width * kLogicalH / bg.height; // logical width at height 540
    var bx = (arenaW - bgW) / 2;
    if (bx > 0) bx = 0; // never leave a gap on the left
    var flipTile = false;
    while (bx < arenaW) {
      canvas.save();
      if (flipTile) {
        canvas.translate(bx + bgW, 0);
        canvas.scale(-1, 1);
        canvas.drawImageRect(
          bg,
          Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble()),
          Rect.fromLTWH(0, 0, bgW, kLogicalH),
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        canvas.drawImageRect(
          bg,
          Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble()),
          Rect.fromLTWH(bx, 0, bgW, kLogicalH),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      canvas.restore();
      bx += bgW;
      flipTile = !flipTile;
    }

    // rising embers
    final ember = Paint()..color = const Color(0xCCFFAA33);
    for (var i = 0; i < 16; i++) {
      final ex = (i * 97 + t * 22) % arenaW;
      final ey = kGroundY - ((t * 24 + i * 53) % 190);
      canvas.drawCircle(Offset(ex, ey), 1.1 + (i % 3) * 0.7, ember);
    }

    // ---- coins ----
    for (final c in coins) {
      final glow = Paint()
        ..color = SB.coin.withOpacity(0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(Offset(c.x, c.y), 9, glow);
      canvas.drawCircle(Offset(c.x, c.y), 5.5, Paint()..color = SB.coin);
      canvas.drawCircle(Offset(c.x - 1.5, c.y - 1.5), 2, Paint()..color = const Color(0xFFFFF3B0));
    }

    // ---- enemies ----
    for (final e in enemies) {
      final h = (e.isWolf ? 105.0 : 190.0);
      final img = e.isWolf ? Art.wolf! : Art.skeleton!;
      final feet = e.isWolf ? wolfFeet : skeletonFeet;
      _shadow(canvas, e.x, e.isWolf ? 80 : 70);
      if (e.dead) {
        final k = (e.deathT / 0.5).clamp(0.0, 1.0);
        _sprite(canvas, img, e.x, h * (1 - k * 0.25), feet, e.facingLeft,
            opacity: 1 - k, dy: k * 26);
        continue;
      }
      final bob = e.vx.abs() > 20 ? math.sin(e.animT * 12) * 2.5 : 0.0;
      var scalePulse = 1.0;
      if (e.windup > 0) scalePulse = 1.0 + math.sin(e.animT * 30) * 0.04; // telegraph
      _sprite(canvas, img, e.x, h * scalePulse, feet, e.facingLeft, dy: bob);
      // windup glow: eyes flare before the strike
      if (e.windup > 0) {
        canvas.drawCircle(
          Offset(e.x, kGroundY - h * 0.78),
          10 + (1 - e.windup / e.windupTime) * 8,
          Paint()
            ..color = const Color(0x66FF2222)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
      // hit flash: white silhouette on top
      if (e.hitFlash > 0) {
        final dispW = img.width / img.height * h;
        final dst = Rect.fromLTWH(e.x - dispW / 2, kGroundY - h * feet + bob, dispW, h);
        canvas.save();
        if (e.facingLeft) {
          canvas.translate(e.x, 0);
          canvas.scale(-1, 1);
          canvas.translate(-e.x, 0);
        }
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          dst,
          Paint()
            ..colorFilter = ColorFilter.mode(
                Colors.white.withOpacity((e.hitFlash * 0.7).clamp(0.0, 1.0)), BlendMode.srcATop),
        );
        canvas.restore();
      }
      // hp bar
      final barW = e.isWolf ? 40.0 : 52.0;
      final by = kGroundY - h - 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(e.x - barW / 2, by, barW, 5), const Radius.circular(2.5)),
        Paint()..color = Colors.black54,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(e.x - barW / 2, by, barW * (e.hp / e.maxHp).clamp(0.0, 1.0), 5),
            const Radius.circular(2.5)),
        Paint()..color = SB.accent,
      );
    }

    // ---- the knight ----
    final kh = 205 * stats.scale;
    _shadow(canvas, px, 74 * stats.scale);
    ui.Image kimg;
    double bob = 0;
    double tilt = 0;
    if (attackT > 0) {
      kimg = Art.knightAttack!;
      tilt = (facingLeft ? -1 : 1) * -0.04;
    } else if (hurtFlash > 0.45) {
      kimg = Art.knightHurt!;
    } else if (vx.abs() > 40) {
      kimg = Art.knightWalk!;
      bob = math.sin(t * 11) * 3 * (vx.abs() / 300).clamp(0.4, 1.0);
      tilt = vx * 0.00012;
    } else {
      kimg = Art.knightIdle!;
      bob = math.sin(t * 2.2) * 2.0; // breathing
    }
    var kDy = bob;
    if (dashing) tilt = (facingLeft ? -1 : 1) * 0.16;
    _sprite(canvas, kimg, px, kh, knightFeet, facingLeft,
        tint: stats.tint, dy: kDy, tilt: tilt);
    if (hurtFlash > 0 && hurtFlash <= 0.45) {
      // brief red flash on the normal pose
      _sprite(canvas, kimg, px, kh, knightFeet, facingLeft,
          tint: Color.lerp(Colors.white, Colors.red, hurtFlash.clamp(0.0, 1.0)),
          opacity: hurtFlash.clamp(0.0, 1.0) * 0.5,
          dy: kDy,
          tilt: tilt);
    }

    // slash arc while attacking
    if (attackT > 0) {
      final p = 1 - attackT / 0.24;
      final dir = facingLeft ? -1.0 : 1.0;
      final fade = (1 - p).clamp(0.0, 1.0);
      final center = Offset(px + dir * 66 * stats.scale, kGroundY - 78 * stats.scale);
      final radius = (heavySwing ? 92.0 : 72.0) * stats.scale;
      final start = facingLeft ? math.pi * 0.9 - p * 2.2 : -0.3 - p * 2.2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start, 1.7, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = heavySwing ? 11 : 6
          ..color = stats.trail.withOpacity(fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.8),
        start, 1.5, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withOpacity(0.4 * fade),
      );
    }

    // ---- particles ----
    for (final pt in particles) {
      final a = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(pt.x, pt.y), pt.size * a, Paint()..color = pt.color.withOpacity(a));
    }

    // ---- vignettes ----
    final full = Rect.fromLTWH(-40, -40, arenaW + 80, kLogicalH + 80);
    if (rageActive) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, const Color(0xFFFF5722).withOpacity(0.22)],
            stops: const [0.6, 1.0],
          ).createShader(full),
      );
    }
    if (hurtFlash > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, Colors.red.withOpacity(0.30 * hurtFlash.clamp(0.0, 1.0))],
            stops: const [0.55, 1.0],
          ).createShader(full),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(GameWorldPainter oldDelegate) => true;
}