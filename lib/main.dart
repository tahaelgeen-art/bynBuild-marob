import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MrMarioZombiesApp());
}

class MrMarioZombiesApp extends StatelessWidget {
  const MrMarioZombiesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مستر ماريو ضد الزومبي',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0F1D),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF59E0B),
          secondary: Color(0xFF10B981),
        ),
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const GameScreen(),
    );
  }
}

// ============================================================================
// DATA MODELS & UPGRADES
// ============================================================================

enum GameMode { start, playing, shop, win, gameOver }

class UpgradeItem {
  final String id;
  final String name;
  final String desc;
  final int baseCost;
  final int costStep;
  final int maxLevel;

  const UpgradeItem({
    required this.id,
    required this.name,
    required this.desc,
    required this.baseCost,
    required this.costStep,
    required this.maxLevel,
  });
}

const List<UpgradeItem> kUpgrades = [
  UpgradeItem(
    id: 'weapon',
    name: '🔥 قوة السلاح والنار',
    desc: 'يزود ضرر الطلقات وسرعة الإطلاق (مستوى 3 كرات عملاقة)',
    baseCost: 30,
    costStep: 35,
    maxLevel: 5,
  ),
  UpgradeItem(
    id: 'health',
    name: '❤️ زيادة القلوب',
    desc: 'يزود أقصى عدد قلوب لديك ويعالجك فوراً',
    baseCost: 35,
    costStep: 40,
    maxLevel: 5,
  ),
  UpgradeItem(
    id: 'speed',
    name: '🛹 سرعة وسكيت بورد',
    desc: 'يزود سرعة الجري ويفعّل لوح السكيت السريع',
    baseCost: 25,
    costStep: 30,
    maxLevel: 4,
  ),
  UpgradeItem(
    id: 'doubleJump',
    name: '🦅 القفزة المزدوجة',
    desc: 'تنط مرة تانية في الهوا لتفادي الزومبي',
    baseCost: 45,
    costStep: 0,
    maxLevel: 1,
  ),
  UpgradeItem(
    id: 'magnet',
    name: '🧲 مغناطيس الكوينز',
    desc: 'يسحب الكوينز اللي بتقع من الزومبي تلقائياً',
    baseCost: 40,
    costStep: 45,
    maxLevel: 3,
  ),
];

class RectBox {
  double x, y, w, h;
  RectBox(this.x, this.y, this.w, this.h);

  bool overlaps(RectBox o) {
    return x < o.x + o.w && x + w > o.x && y < o.y + o.h && y + h > o.y;
  }
}

class PlayerEntity extends RectBox {
  double vx = 0;
  double vy = 0;
  int facing = 1;
  bool onGround = false;
  int jumpsLeft = 1;
  int hp;
  int maxHp;
  int invincibleTimer = 0;
  int fireCooldown = 0;
  double animTimer = 0;
  int shootPoseTimer = 0;

  PlayerEntity({required double x, required double y, required this.maxHp})
      : hp = maxHp,
        super(x, y, 30, 46);
}

class BlockEntity extends RectBox {
  final String type; // 'question' or 'brick'
  final String reward; // 'coin' or 'heart'
  bool hit = false;
  double bumpY = 0;

  BlockEntity({
    required double x,
    required double y,
    required double w,
    required double h,
    required this.type,
    required this.reward,
  }) : super(x, y, w, h);
}

class ZombieEntity extends RectBox {
  double vx;
  double vy = 0;
  final double speed;
  int hp;
  final int maxHp;
  final String type; // walker, runner, brute, boss
  final int coins;
  final Color color;
  int hurtTimer = 0;
  final double animOffset;

  ZombieEntity({
    required double x,
    required double y,
    required double w,
    required double h,
    required this.speed,
    required this.hp,
    required this.type,
    required this.coins,
    required this.color,
    required this.animOffset,
  })  : vx = -speed,
        maxHp = hp,
        super(x, y, w, h);
}

class ProjectileEntity extends RectBox {
  double vx;
  double vy;
  final int dmg;
  final bool isSuper;
  int life;

  ProjectileEntity({
    required double x,
    required double y,
    required double size,
    required this.vx,
    required this.vy,
    required this.dmg,
    required this.isSuper,
    required this.life,
  }) : super(x, y, size, size);
}

class CoinEntity {
  double x, y, vx, vy;
  bool floating;
  final int value;

  CoinEntity({
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    this.floating = false,
    required this.value,
  });
}

class ParticleEntity {
  double x, y, vx, vy, size;
  final Color color;
  int life;

  ParticleEntity({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.life,
  });
}

class FloatingTextEntity {
  double x, y;
  final String text;
  final Color color;
  int life;

  FloatingTextEntity({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    this.life = 45,
  });
}

class CloudBg {
  double x, y, w, speed;
  CloudBg(this.x, this.y, this.w, this.speed);
}

class BuildingBg {
  final double x, w, h;
  BuildingBg(this.x, this.w, this.h);
}

// ============================================================================
// MAIN GAME SCREEN & ENGINE
// ============================================================================

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const double worldH = 420.0;
  static const double tile = 40.0;
  static const double gravity = 0.58;

  late final Ticker _ticker;
  final math.Random _rng = math.Random();
  final ValueNotifier<int> _repaintTick = ValueNotifier<int>(0);

  // Persistent State
  GameMode mode = GameMode.start;
  GameMode previousMode = GameMode.playing;
  int level = 1;
  int score = 0;
  int coins = 0;
  int totalKills = 0;
  int levelKills = 0;
  bool hapticsEnabled = true;

  Map<String, int> upgrades = {
    'weapon': 1,
    'health': 1,
    'speed': 1,
    'doubleJump': 0,
    'magnet': 0,
  };

  // Input State (Multi-touch friendly)
  bool inputLeft = false;
  bool inputRight = false;
  bool inputJumpQueued = false;
  bool inputFire = false;

  // World State
  double worldW = 860.0;
  double levelLength = 2800.0;
  double cameraX = 0.0;
  int frameCount = 0;
  double screenShake = 0.0;
  double progressRatio = 0.0;

  late PlayerEntity player;
  final List<RectBox> platforms = [];
  final List<BlockEntity> blocks = [];
  final List<ZombieEntity> zombies = [];
  final List<ProjectileEntity> projectiles = [];
  final List<CoinEntity> coinsList = [];
  final List<ParticleEntity> particles = [];
  final List<FloatingTextEntity> floatingTexts = [];
  final List<CloudBg> clouds = [];
  final List<BuildingBg> bgBuildings = [];

  // Toast
  String? toastMessage;
  Timer? _toastTimer;
  Duration _lastElapsed = Duration.zero;
  double _accumulator = 0.0;

  @override
  void initState() {
    super.initState();
    _buildLevel(level);
    _loadProgress();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toastTimer?.cancel();
    _repaintTick.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        coins = prefs.getInt('coins') ?? 0;
        score = prefs.getInt('score') ?? 0;
        level = prefs.getInt('level') ?? 1;
        totalKills = prefs.getInt('totalKills') ?? 0;
        upgrades = {
          'weapon': prefs.getInt('upg_weapon') ?? 1,
          'health': prefs.getInt('upg_health') ?? 1,
          'speed': prefs.getInt('upg_speed') ?? 1,
          'doubleJump': prefs.getInt('upg_doubleJump') ?? 0,
          'magnet': prefs.getInt('upg_magnet') ?? 0,
        };
        _buildLevel(level);
      });
    } catch (_) {}
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('coins', coins);
      await prefs.setInt('score', score);
      await prefs.setInt('level', level);
      await prefs.setInt('totalKills', totalKills);
      for (final entry in upgrades.entries) {
        await prefs.setInt('upg_${entry.key}', entry.value);
      }
    } catch (_) {}
  }

  void _feedback(String type) {
    if (!hapticsEnabled) return;
    switch (type) {
      case 'light':
        HapticFeedback.lightImpact();
        break;
      case 'medium':
        HapticFeedback.mediumImpact();
        break;
      case 'heavy':
        HapticFeedback.heavyImpact();
        break;
      default:
        HapticFeedback.selectionClick();
    }
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => toastMessage = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => toastMessage = null);
    });
  }

  void _buildLevel(int lvl) {
    platforms.clear();
    blocks.clear();
    zombies.clear();
    projectiles.clear();
    coinsList.clear();
    particles.clear();
    floatingTexts.clear();
    clouds.clear();
    bgBuildings.clear();

    cameraX = 0;
    levelKills = 0;
    progressRatio = 0;
    levelLength = 2500.0 + lvl * 450.0;

    final maxHp = 2 + (upgrades['health'] ?? 1);
    player = PlayerEntity(x: 80, y: worldH - 150, maxHp: maxHp)
      ..jumpsLeft = 1 + (upgrades['doubleJump'] ?? 0);

    for (int i = 0; i < 16; i++) {
      clouds.add(CloudBg(
        _rng.nextDouble() * (levelLength + 500),
        20 + _rng.nextDouble() * 95,
        60 + _rng.nextDouble() * 55,
        0.15 + _rng.nextDouble() * 0.25,
      ));
    }

    for (double x = 0; x < levelLength + 500; x += 210) {
      bgBuildings.add(BuildingBg(
        x + _rng.nextDouble() * 35,
        110 + _rng.nextDouble() * 75,
        110 + _rng.nextDouble() * 125,
      ));
    }

    const groundY = worldH - 56.0;
    double cursorX = 0;
    platforms.add(RectBox(0, groundY, 500, 56));
    cursorX = 500;

    while (cursorX < levelLength - 440) {
      final gapWidth =
          _rng.nextDouble() < 0.35 ? (75.0 + math.min(45.0, lvl * 6.0)) : 0.0;
      cursorX += gapWidth;
      final segWidth = 280.0 + _rng.nextInt(340);
      platforms.add(RectBox(cursorX, groundY, segWidth, 56));

      if (segWidth > 260) {
        final platY = groundY - 108.0 - (_rng.nextBool() ? 32.0 : 0.0);
        final platX = cursorX + 50.0 + _rng.nextDouble() * 60.0;
        final count = 3 + _rng.nextInt(3);
        for (int i = 0; i < count; i++) {
          final isQ = (i == count ~/ 2) || (_rng.nextDouble() < 0.25);
          blocks.add(BlockEntity(
            x: platX + i * tile,
            y: platY,
            w: tile,
            h: tile,
            type: isQ ? 'question' : 'brick',
            reward: _rng.nextDouble() < 0.22 ? 'heart' : 'coin',
          ));
        }
        for (int c = 0; c < 3; c++) {
          coinsList.add(CoinEntity(
            x: platX + 20 + c * 38,
            y: platY - 42,
            floating: true,
            value: 5,
          ));
        }
      }

      final int zMax = (1 + math.min(3, (lvl / 2).ceil())).toInt();
      final zombieCount = 1 + _rng.nextInt(zMax);
      for (int z = 0; z < zombieCount; z++) {
        final zx = cursorX + 80 + (z * (segWidth - 120) / math.max(1, zombieCount));
        _spawnZombie(zx, groundY - 55, lvl);
      }

      cursorX += segWidth;
    }

    platforms.add(RectBox(cursorX, groundY, 680, 56));
    levelLength = cursorX + 380;

    _spawnZombie(levelLength - 180, groundY - 75, lvl, isBoss: true);
  }

  void _spawnZombie(double x, double y, int lvl, {bool isBoss = false}) {
    String type = 'walker';
    if (isBoss) {
      type = 'boss';
    } else {
      final r = _rng.nextDouble();
      if (lvl >= 2 && r < 0.3) {
        type = 'runner';
      } else if (lvl >= 2 && r > 0.72) {
        type = 'brute';
      }
    }

    late double w, h, spd;
    late int hp, coinDrop;
    late Color color;

    switch (type) {
      case 'runner':
        w = 28;
        h = 40;
        hp = 2 + lvl ~/ 2;
        spd = 2.15 + lvl * 0.1;
        coinDrop = 18;
        color = const Color(0xFF86EFAC);
        break;
      case 'brute':
        w = 36;
        h = 52;
        hp = 5 + lvl;
        spd = 0.85 + lvl * 0.05;
        coinDrop = 30;
        color = const Color(0xFF22C55E);
        break;
      case 'boss':
        w = 46;
        h = 64;
        hp = 10 + lvl * 4;
        spd = 1.25 + lvl * 0.06;
        coinDrop = 65;
        color = const Color(0xFF16A34A);
        break;
      default:
        w = 30;
        h = 44;
        hp = 2 + lvl ~/ 2;
        spd = 1.15 + lvl * 0.08;
        coinDrop = 12;
        color = const Color(0xFF4ADE80);
    }

    zombies.add(ZombieEntity(
      x: x,
      y: y,
      w: w,
      h: h,
      speed: spd,
      hp: hp,
      type: type,
      coins: coinDrop,
      color: color,
      animOffset: _rng.nextDouble() * 10,
    ));
  }

  void _spawnParticles(double x, double y, Color color, int count) {
    for (int i = 0; i < count; i++) {
      particles.add(ParticleEntity(
        x: x,
        y: y,
        vx: (_rng.nextDouble() - 0.5) * 7,
        vy: (_rng.nextDouble() - 0.8) * 7,
        size: 3 + _rng.nextDouble() * 5,
        color: color,
        life: 22 + _rng.nextInt(16),
      ));
    }
  }

  void _addFloatingText(double x, double y, String text, Color color) {
    floatingTexts.add(FloatingTextEntity(x: x, y: y, text: text, color: color));
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;

    _accumulator += math.min(dt, 0.05);
    const step = 1.0 / 60.0;
    bool hudNeedsUpdate = false;

    while (_accumulator >= step) {
      _accumulator -= step;
      if (mode == GameMode.playing) {
        if (_stepPhysics()) {
          hudNeedsUpdate = true;
        }
      }
    }

    _repaintTick.value++;
    if (hudNeedsUpdate && mounted) {
      setState(() {});
    }
  }

  bool _stepPhysics() {
    bool hudChanged = false;
    frameCount++;
    if (screenShake > 0) screenShake *= 0.85;
    if (screenShake < 0.5) screenShake = 0;

    final weaponLvl = upgrades['weapon'] ?? 1;
    final speedLvl = upgrades['speed'] ?? 1;
    final dblJumpLvl = upgrades['doubleJump'] ?? 0;
    final magnetRange = (upgrades['magnet'] ?? 0) * 80.0;

    final moveSpeed = 3.9 + (speedLvl - 1) * 0.75;
    final fireDelay = math.max(9, (24 - (weaponLvl - 1) * 3.5).round());

    if (inputLeft) {
      player.vx = -moveSpeed;
      player.facing = -1;
      player.animTimer += 0.25;
    } else if (inputRight) {
      player.vx = moveSpeed;
      player.facing = 1;
      player.animTimer += 0.25;
    } else {
      player.vx *= 0.75;
      if (player.vx.abs() < 0.2) player.vx = 0;
    }

    if (inputJumpQueued) {
      if (player.onGround) {
        player.vy = -12.2;
        player.onGround = false;
        player.jumpsLeft = dblJumpLvl;
        _feedback('light');
        _spawnParticles(
            player.x + player.w / 2, player.y + player.h, const Color(0xFFE2E8F0), 5);
      } else if (player.jumpsLeft > 0) {
        player.vy = -11.2;
        player.jumpsLeft--;
        _feedback('light');
        _spawnParticles(
            player.x + player.w / 2, player.y + player.h, const Color(0xFF38BDF8), 8);
      }
      inputJumpQueued = false;
    }

    if (player.fireCooldown > 0) player.fireCooldown--;
    if (player.shootPoseTimer > 0) player.shootPoseTimer--;

    if (inputFire && player.fireCooldown <= 0) {
      player.fireCooldown = fireDelay;
      player.shootPoseTimer = 10;
      _feedback('selection');

      final isSuper = weaponLvl >= 3;
      final pSize = isSuper ? 14.0 : 10.0;
      projectiles.add(ProjectileEntity(
        x: player.facing == 1 ? player.x + player.w : player.x - pSize,
        y: player.y + 18,
        size: pSize,
        vx: player.facing * (8.8 + weaponLvl * 0.5),
        vy: 0,
        dmg: weaponLvl,
        isSuper: isSuper,
        life: 80,
      ));

      if (weaponLvl >= 5) {
        projectiles.add(ProjectileEntity(
          x: player.facing == 1 ? player.x + player.w : player.x - pSize,
          y: player.y + 14,
          size: 10.0,
          vx: player.facing * 9.5,
          vy: -2.1,
          dmg: (weaponLvl * 0.7).ceil(),
          isSuper: true,
          life: 65,
        ));
      }
    }

    player.vy = math.min(14.0, player.vy + gravity);

    player.x += player.vx;
    if (player.x < 0) player.x = 0;

    final solids = <RectBox>[...platforms, ...blocks];
    for (final s in solids) {
      if (player.overlaps(s)) {
        if (player.vx > 0) {
          player.x = s.x - player.w;
        } else if (player.vx < 0) {
          player.x = s.x + s.w;
        }
        player.vx = 0;
      }
    }

    player.y += player.vy;
    player.onGround = false;

    for (final s in solids) {
      if (player.overlaps(s)) {
        if (player.vy > 0) {
          player.y = s.y - player.h;
          player.vy = 0;
          player.onGround = true;
          player.jumpsLeft = dblJumpLvl;
        } else if (player.vy < 0) {
          player.y = s.y + s.h;
          player.vy = 0;
          if (s is BlockEntity) {
            if (s.type == 'question' && !s.hit) {
              s.hit = true;
              s.bumpY = -10;
              if (s.reward == 'heart' && player.hp < player.maxHp) {
                player.hp++;
                _feedback('medium');
                _addFloatingText(s.x + 10, s.y - 10, '+1 ❤️', const Color(0xFFFB7185));
                hudChanged = true;
              } else {
                final bonus = 15 + level * 5;
                coins += bonus;
                score += bonus * 10;
                _feedback('light');
                _addFloatingText(s.x + 8, s.y - 12, '+$bonus 💰', const Color(0xFFFBBF24));
                _spawnParticles(s.x + 20, s.y, const Color(0xFFFBBF24), 10);
                hudChanged = true;
              }
            } else if (s.type == 'brick') {
              s.bumpY = -6;
              _feedback('light');
            }
          }
        }
      }
    }

    for (final b in blocks) {
      if (b.bumpY < 0) {
        b.bumpY = math.min(0.0, b.bumpY + 1.5);
      }
    }

    if (player.y > worldH + 60) {
      player.hp = 0;
      _triggerGameOver();
      return true;
    }

    if (player.invincibleTimer > 0) player.invincibleTimer--;

    final targetCam = player.x - worldW * 0.34;
    cameraX += (targetCam - cameraX) * 0.12;
    final maxCam = math.max(0.0, levelLength - worldW + 240);
    cameraX = cameraX.clamp(0.0, maxCam);

    for (int i = projectiles.length - 1; i >= 0; i--) {
      final p = projectiles[i];
      p.x += p.vx;
      p.y += p.vy;
      p.life--;
      bool remove = p.life <= 0;

      if (!remove) {
        for (final s in solids) {
          if (p.overlaps(s)) {
            _spawnParticles(p.x, p.y, const Color(0xFFF97316), 5);
            remove = true;
            break;
          }
        }
      }

      if (!remove) {
        for (int j = zombies.length - 1; j >= 0; j--) {
          final z = zombies[j];
          if (p.overlaps(z)) {
            if (_damageZombie(z, j, p.dmg, p.vx > 0 ? 3.0 : -3.0)) {
              hudChanged = true;
            }
            remove = true;
            break;
          }
        }
      }

      if (remove) projectiles.removeAt(i);
    }

    for (int i = zombies.length - 1; i >= 0; i--) {
      final z = zombies[i];
      if (z.hurtTimer > 0) z.hurtTimer--;

      if ((z.x - player.x).abs() < 750) {
        if ((z.x - player.x).abs() < 340) {
          z.vx = player.x < z.x ? -z.speed : z.speed;
        }

        z.vy = math.min(14.0, z.vy + gravity);
        z.x += z.vx;

        for (final s in solids) {
          if (z.overlaps(s)) {
            if (z.vx > 0) {
              z.x = s.x - z.w;
            } else {
              z.x = s.x + s.w;
            }
            z.vx *= -1;
          }
        }

        z.y += z.vy;
        bool onFloor = false;
        for (final s in solids) {
          if (z.overlaps(s)) {
            if (z.vy > 0) {
              z.y = s.y - z.h;
              z.vy = 0;
              onFloor = true;
            }
          }
        }

        if (onFloor && z.type != 'runner') {
          final checkX = z.vx > 0 ? z.x + z.w + 4 : z.x - 4;
          final hasFloorAhead = platforms.any((pl) =>
              checkX >= pl.x &&
              checkX <= pl.x + pl.w &&
              ((z.y + z.h) - pl.y).abs() < 10);
          if (!hasFloorAhead) z.vx *= -1;
        }
      }

      if (z.y > worldH + 80) {
        zombies.removeAt(i);
        continue;
      }

      if (player.overlaps(z)) {
        final isStomp =
            player.vy > 0 && (player.y + player.h - player.vy) <= z.y + 18;
        if (isStomp) {
          player.vy = -10.5;
          player.jumpsLeft = dblJumpLvl;
          _feedback('medium');
          if (_damageZombie(z, i, 2 + weaponLvl ~/ 2, 0)) {
            hudChanged = true;
          }
        } else if (player.invincibleTimer <= 0) {
          player.hp--;
          player.invincibleTimer = 65;
          player.vy = -7;
          player.vx = player.x < z.x ? -6 : 6;
          screenShake = 8;
          _feedback('heavy');
          _spawnParticles(player.x + player.w / 2, player.y + player.h / 2,
              const Color(0xFFEF4444), 12);
          hudChanged = true;
          if (player.hp <= 0) {
            _triggerGameOver();
            return true;
          }
        }
      }
    }

    for (int i = coinsList.length - 1; i >= 0; i--) {
      final c = coinsList[i];
      if (!c.floating) {
        c.vy += gravity * 0.7;
        c.x += c.vx;
        c.y += c.vy;
        c.vx *= 0.96;
        for (final pl in platforms) {
          if (c.x >= pl.x &&
              c.x <= pl.x + pl.w &&
              c.y + 12 >= pl.y &&
              c.y <= pl.y + 20 &&
              c.vy > 0) {
            c.y = pl.y - 12;
            c.vy *= -0.45;
            if (c.vy.abs() < 1) c.vy = 0;
          }
        }
      }

      if (magnetRange > 0) {
        final dx = (player.x + player.w / 2) - c.x;
        final dy = (player.y + player.h / 2) - c.y;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist < magnetRange && dist > 1) {
          c.floating = true;
          c.x += (dx / dist) * 7.5;
          c.y += (dy / dist) * 7.5;
        }
      }

      if (((player.x + player.w / 2) - c.x).abs() < 26 &&
          ((player.y + player.h / 2) - c.y).abs() < 30) {
        coins += c.value;
        score += c.value * 10;
        _feedback('selection');
        _addFloatingText(c.x, c.y - 10, '+${c.value}', const Color(0xFFFBBF24));
        coinsList.removeAt(i);
        hudChanged = true;
      }
    }

    for (int i = particles.length - 1; i >= 0; i--) {
      final pt = particles[i];
      pt.x += pt.vx;
      pt.y += pt.vy;
      pt.vy += 0.25;
      pt.life--;
      if (pt.life <= 0) particles.removeAt(i);
    }

    for (int i = floatingTexts.length - 1; i >= 0; i--) {
      final ft = floatingTexts[i];
      ft.y -= 1.1;
      ft.life--;
      if (ft.life <= 0) floatingTexts.removeAt(i);
    }

    for (final cl in clouds) {
      cl.x -= cl.speed;
      if (cl.x + cl.w < cameraX - 100) cl.x = cameraX + worldW + 100;
    }

    final newProgress = (player.x / (levelLength - 80)).clamp(0.0, 1.0);
    if ((newProgress - progressRatio).abs() > 0.015) {
      progressRatio = newProgress;
      hudChanged = true;
    }

    if (player.x >= levelLength - 60) {
      _triggerLevelWin();
      return true;
    }

    return hudChanged;
  }

  bool _damageZombie(ZombieEntity z, int index, int dmg, double knockbackX) {
    z.hp -= dmg;
    z.hurtTimer = 8;
    z.x += knockbackX;
    _spawnParticles(z.x + z.w / 2, z.y + z.h / 2, const Color(0xFF4ADE80), 6);

    if (z.hp <= 0) {
      _feedback('medium');
      screenShake = z.type == 'boss' ? 10 : 4;
      _spawnParticles(z.x + z.w / 2, z.y + z.h / 2, const Color(0xFF22C55E), 16);
      _spawnParticles(z.x + z.w / 2, z.y + z.h / 2, const Color(0xFFFBBF24), 8);

      totalKills++;
      levelKills++;
      score += z.coins * 15;

      final dropCount = z.type == 'boss' ? 8 : (z.type == 'brute' ? 4 : 2);
      final valPerCoin = (z.coins / dropCount).ceil();
      for (int c = 0; c < dropCount; c++) {
        coinsList.add(CoinEntity(
          x: z.x + z.w / 2,
          y: z.y + 10,
          vx: (_rng.nextDouble() - 0.5) * 6,
          vy: -4 - _rng.nextDouble() * 4,
          floating: false,
          value: valPerCoin,
        ));
      }

      _addFloatingText(
        z.x,
        z.y - 10,
        z.type == 'boss' ? 'BOSS KO! 💥' : '+${z.coins} 💰',
        const Color(0xFF4ADE80),
      );
      zombies.removeAt(index);
      _saveProgress();
      return true;
    }
    return false;
  }

  void _triggerLevelWin() {
    final bonus = 40 + level * 20;
    coins += bonus;
    score += bonus * 20;
    _feedback('heavy');
    _saveProgress();
    setState(() {
      inputLeft = false;
      inputRight = false;
      inputFire = false;
      mode = GameMode.win;
    });
  }

  void _triggerGameOver() {
    _feedback('heavy');
    _saveProgress();
    setState(() {
      inputLeft = false;
      inputRight = false;
      inputFire = false;
      mode = GameMode.gameOver;
    });
  }

  void _openShop(GameMode returnTo) {
    setState(() {
      previousMode = returnTo;
      inputLeft = false;
      inputRight = false;
      inputFire = false;
      mode = GameMode.shop;
    });
  }

  void _closeShop() {
    setState(() {
      mode = previousMode;
    });
  }

  void _buyUpgrade(UpgradeItem item) {
    final currentLvl = upgrades[item.id] ?? 0;
    if (currentLvl >= item.maxLevel) return;
    final cost = item.baseCost + currentLvl * item.costStep;

    if (coins >= cost) {
      setState(() {
        coins -= cost;
        upgrades[item.id] = currentLvl + 1;
        player.maxHp = 2 + (upgrades['health'] ?? 1);
        if (item.id == 'health') {
          player.hp = player.maxHp;
        }
      });
      _feedback('medium');
      _saveProgress();
      _showToast('تم تطوير ${item.name} بنجاح! ⚡');
    } else {
      _feedback('heavy');
      _showToast('محتاج كوينز أكتر! اقتل زومبي عشان تجمع 💰');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildHud(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth > 0 &&
                            constraints.maxHeight > 0) {
                          final aspect =
                              constraints.maxWidth / constraints.maxHeight;
                          worldW = (worldH * aspect).clamp(620.0, 1150.0);
                        }
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: const Color(0xFF3C527A), width: 2.5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _GameWorldPainter(
                                repaint: _repaintTick,
                                state: this,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                _buildControlsBar(),
              ],
            ),
            if (toastMessage != null)
              Positioned(
                top: 54,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xE60F172A),
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: const Color(0xFFF59E0B), width: 2),
                    ),
                    child: Text(
                      toastMessage!,
                      style: const TextStyle(
                        color: Color(0xFFFCD34D),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            if (mode == GameMode.start) _buildStartOverlay(),
            if (mode == GameMode.shop) _buildShopOverlay(),
            if (mode == GameMode.win) _buildWinOverlay(),
            if (mode == GameMode.gameOver) _buildGameOverOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildHud() {
    final hearts = List.generate(
      player.maxHp,
      (i) => i < player.hp ? '❤️' : '🖤',
    ).join();

    return Container(
      margin: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF22304A), Color(0xFF131C2E)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF4A638D), width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFF59E0B), width: 2),
            ),
            child: const Center(child: Text('🧢', style: TextStyle(fontSize: 18))),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(hearts, style: const TextStyle(fontSize: 12, height: 1.1)),
              const SizedBox(height: 2),
              Text(
                '💰 $coins',
                style: const TextStyle(
                  color: Color(0xFFFCD34D),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'مرحلة ${level.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'السكور: ${score.toString().padLeft(5, '0')}',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      '🧟 $totalKills',
                      style: const TextStyle(
                        color: Color(0xFFFB7185),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progressRatio,
                          minHeight: 8,
                          backgroundColor: const Color(0xFF0F172A),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFF59E0B)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text('🚩', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: mode == GameMode.start ? null : () => _openShop(mode),
            child: const Text(
              '⚡ تطوير',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => setState(() => hapticsEnabled = !hapticsEnabled),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF334155),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF64748B)),
              ),
              child: Text(
                hapticsEnabled ? '📳' : '🔇',
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsBar() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        margin: const EdgeInsets.fromLTRB(6, 4, 6, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF22304A), Color(0xFF131C2E)],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF4A638D), width: 2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                _ArcadeControlBtn(
                  label: '◀',
                  width: 66,
                  color: const Color(0xFF475569),
                  borderColor: const Color(0xFF94A3B8),
                  onDown: () => inputLeft = true,
                  onUp: () => inputLeft = false,
                ),
                const SizedBox(width: 10),
                _ArcadeControlBtn(
                  label: '▶',
                  width: 66,
                  color: const Color(0xFF475569),
                  borderColor: const Color(0xFF94A3B8),
                  onDown: () => inputRight = true,
                  onUp: () => inputRight = false,
                ),
              ],
            ),
            const Flexible(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '💡 اضرب صناديق [؟] ودوس فوق الزومبي أو اضربهم بالنار!',
                  textDirection: TextDirection.rtl,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
                ),
              ),
            ),
            Row(
              children: [
                _ArcadeControlBtn(
                  label: '🔥 اضرب',
                  width: 84,
                  color: const Color(0xFFE11D48),
                  borderColor: const Color(0xFFFDA4AF),
                  onDown: () => inputFire = true,
                  onUp: () => inputFire = false,
                ),
                const SizedBox(width: 10),
                _ArcadeControlBtn(
                  label: '⬆️ نط',
                  width: 84,
                  color: const Color(0xFF10B981),
                  borderColor: const Color(0xFFA7F3D0),
                  textColor: const Color(0xFF0F172A),
                  onDown: () => inputJumpQueued = true,
                  onUp: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartOverlay() {
    return _ModalContainer(
      borderColor: const Color(0xFFF59E0B),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFE11D48),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'BRICK BY BRICK • ANDROID EDITION',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'مستر ماريو ضد الزومبي 🧟‍♂️🔥',
            style: TextStyle(
              color: Color(0xFFFBBF24),
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'اجري، نط، واقاتل الزومبي عشان تجمع كوينز 💰 وتطور سلاحك وسرعتك وقلوبك وتهزم الزعيم!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 240,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                _feedback('medium');
                setState(() => mode = GameMode.playing);
                _showToast('المرحلة $level: اهزم الزومبي واوصل للعلم! 🚩');
              },
              child: const Text(
                '🚀 ابدأ المغامرة!',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopOverlay() {
    return _ModalContainer(
      maxWidth: 620,
      borderColor: const Color(0xFFF59E0B),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '⚡ متجر التطوير',
                style: TextStyle(
                  color: Color(0xFFFBBF24),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Text(
                  '💰 $coins',
                  style: const TextStyle(
                    color: Color(0xFFFCD34D),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 3.1,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: kUpgrades.length,
              itemBuilder: (context, index) {
                final item = kUpgrades[index];
                final currentLvl = upgrades[item.id] ?? 0;
                final isMax = currentLvl >= item.maxLevel;
                final cost = item.baseCost + currentLvl * item.costStep;
                final canAfford = coins >= cost && !isMax;

                return Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${item.name} (Lv $currentLvl/${item.maxLevel})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.desc,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isMax
                              ? const Color(0xFF334155)
                              : canAfford
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF475569),
                          foregroundColor: isMax
                              ? const Color(0xFF34D399)
                              : canAfford
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFCBD5E1),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          minimumSize: const Size(56, 32),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: isMax ? null : () => _buyUpgrade(item),
                        child: Text(
                          isMax ? 'مكتمل ✅' : '💰 $cost',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _closeShop,
              child: const Text(
                'العودة للعب 🎮',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWinOverlay() {
    final bonus = 40 + level * 20;
    return _ModalContainer(
      borderColor: const Color(0xFF10B981),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('⭐🏆⭐', style: TextStyle(fontSize: 26)),
          const Text(
            'المرحلة اكتملت!',
            style: TextStyle(
              color: Color(0xFFFBBF24),
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'مكافأة المرحلة: +$bonus 💰  |  الزومبي المهزومين: $levelKills',
            style: const TextStyle(
              color: Color(0xFF6EE7B7),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _openShop(GameMode.win),
                  child: const Text('⚡ طوّر نفسك',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      level++;
                      _buildLevel(level);
                      mode = GameMode.playing;
                    });
                    _saveProgress();
                    _showToast('المرحلة $level بدأت! الزومبي بقوا أقوى 🧟‍♂️');
                  },
                  child: const Text('المرحلة التالية ⬅️',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return _ModalContainer(
      borderColor: const Color(0xFFF43F5E),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🧟‍♂️💥', style: TextStyle(fontSize: 28)),
          const Text(
            'الزومبي كسبوا الجولة دي!',
            style: TextStyle(
              color: Color(0xFFFB7185),
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'متقلقش! كوينزك وتطويراتك لسه معاك، طوّر نفسك وارجع انتقم!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _openShop(GameMode.gameOver),
                  child: const Text('⚡ المتجر',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      _buildLevel(level);
                      mode = GameMode.playing;
                    });
                  },
                  child: const Text('🔄 العب تاني',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// REUSABLE UI WIDGETS
// ============================================================================

class _ModalContainer extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final double maxWidth;

  const _ModalContainer({
    required this.child,
    required this.borderColor,
    this.maxWidth = 440,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: const Color(0xD9020617),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ArcadeControlBtn extends StatefulWidget {
  final String label;
  final double width;
  final Color color;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onDown;
  final VoidCallback onUp;

  const _ArcadeControlBtn({
    required this.label,
    required this.width,
    required this.color,
    required this.borderColor,
    this.textColor = Colors.white,
    required this.onDown,
    required this.onUp,
  });

  @override
  State<_ArcadeControlBtn> createState() => _ArcadeControlBtnState();
}

class _ArcadeControlBtnState extends State<_ArcadeControlBtn> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        setState(() => _pressed = true);
        widget.onDown();
      },
      onPointerUp: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      onPointerCancel: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        width: widget.width,
        height: 44,
        transform: Matrix4.translationValues(0, _pressed ? 2 : 0, 0),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.borderColor, width: 2),
          boxShadow: _pressed
              ? []
              : const [
                  BoxShadow(
                    color: Colors.black45,
                    offset: Offset(0, 3),
                  ),
                ],
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          style: TextStyle(
            color: widget.textColor,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// CUSTOM PAINTER: 2D PIXEL-STYLE RENDERER
// ============================================================================

class _GameWorldPainter extends CustomPainter {
  final _GameScreenState state;

  _GameWorldPainter({required Listenable repaint, required this.state})
      : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / state.worldW;
    final scaleY = size.height / _GameScreenState.worldH;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    final w = state.worldW;
    const h = _GameScreenState.worldH;
    const groundY = h - 56.0;

    final List<Color> skyColors;
    if (state.level % 3 == 2) {
      skyColors = const [
        Color(0xFF1E1B4B),
        Color(0xFF9A3412),
        Color(0xFFFB923C),
      ];
    } else if (state.level % 3 == 0) {
      skyColors = const [Color(0xFF090D16), Color(0xFF1E293B)];
    } else {
      skyColors = const [
        Color(0xFF1D4ED8),
        Color(0xFF3B82F6),
        Color(0xFF93C5FD),
      ];
    }
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: skyColors,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    if (state.screenShake > 0) {
      final dx = (state._rng.nextDouble() - 0.5) * state.screenShake;
      final dy = (state._rng.nextDouble() - 0.5) * state.screenShake;
      canvas.translate(dx, dy);
    }

    final cloudPaint = Paint()..color = const Color(0xD9FFFFFF);
    for (final cl in state.clouds) {
      final cx = cl.x - state.cameraX * 0.25;
      if (cx > -120 && cx < w + 120) {
        canvas.drawRect(Rect.fromLTWH(cx, cl.y, cl.w, 18), cloudPaint);
        canvas.drawRect(
            Rect.fromLTWH(cx + 12, cl.y - 10, cl.w - 24, 12), cloudPaint);
      }
    }

    final isNight = state.level % 3 == 0;
    final bMain = Paint()
      ..color = isNight ? const Color(0xFF1E293B) : const Color(0xFF7C2D12);
    final bBeam = Paint()
      ..color = isNight ? const Color(0xFF334155) : const Color(0xFF94A3B8);
    final bWin = Paint()
      ..color = isNight ? const Color(0xFFFEF08A) : const Color(0xFF38BDF8);
    final bRebar = Paint()..color = const Color(0xFF475569);

    for (final b in state.bgBuildings) {
      final bx = b.x - state.cameraX * 0.45;
      if (bx + b.w < -60 || bx > w + 60) continue;
      final by = groundY - b.h;
      canvas.drawRect(Rect.fromLTWH(bx, by, b.w, b.h), bMain);
      canvas.drawRect(Rect.fromLTWH(bx, by, 10, b.h), bBeam);
      canvas.drawRect(Rect.fromLTWH(bx + b.w - 10, by, 10, b.h), bBeam);
      canvas.drawRect(Rect.fromLTWH(bx, by, b.w, 8), bBeam);
      canvas.drawRect(Rect.fromLTWH(bx, by + b.h * 0.5, b.w, 8), bBeam);

      for (double wx = bx + 18; wx < bx + b.w - 22; wx += 26) {
        for (double wy = by + 18; wy < groundY - 30; wy += 36) {
          canvas.drawRect(Rect.fromLTWH(wx, wy, 14, 18), bWin);
        }
      }
      canvas.drawRect(Rect.fromLTWH(bx + 3, by - 16, 3, 16), bRebar);
      canvas.drawRect(Rect.fromLTWH(bx + b.w - 7, by - 16, 3, 16), bRebar);
    }

    canvas.translate(-state.cameraX.floorToDouble(), 0);

    final gBrick = Paint()..color = const Color(0xFF991B1B);
    final gMortar = Paint()..color = const Color(0xFF450A0A);
    final gTop = Paint()..color = const Color(0xFFCBD5E1);
    final gTrim = Paint()..color = const Color(0xFF64748B);

    for (final pl in state.platforms) {
      if (pl.x + pl.w < state.cameraX - 40 ||
          pl.x > state.cameraX + w + 40) {
        continue;
      }
      canvas.drawRect(
          Rect.fromLTWH(pl.x, pl.y + 12, pl.w, pl.h - 12), gBrick);
      for (double y = pl.y + 24; y < pl.y + pl.h; y += 14) {
        canvas.drawRect(Rect.fromLTWH(pl.x, y, pl.w, 2), gMortar);
      }
      for (double x = pl.x; x < pl.x + pl.w; x += 28) {
        canvas.drawRect(Rect.fromLTWH(x, pl.y + 12, 2, 12), gMortar);
        canvas.drawRect(Rect.fromLTWH(x + 14, pl.y + 26, 2, 14), gMortar);
      }
      canvas.drawRect(Rect.fromLTWH(pl.x, pl.y, pl.w, 12), gTop);
      canvas.drawRect(Rect.fromLTWH(pl.x, pl.y + 9, pl.w, 3), gTrim);
    }

    for (final b in state.blocks) {
      if (b.x + b.w < state.cameraX - 40 || b.x > state.cameraX + w + 40) {
        continue;
      }
      final by = b.y + b.bumpY;
      if (b.type == 'question') {
        canvas.drawRect(
          Rect.fromLTWH(b.x, by, b.w, b.h),
          Paint()
            ..color = b.hit ? const Color(0xFF64748B) : const Color(0xFFF59E0B),
        );
        canvas.drawRect(
          Rect.fromLTWH(b.x + 2, by + 2, b.w - 4, b.h - 4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = b.hit ? const Color(0xFF334155) : const Color(0xFFFEF08A),
        );
        if (!b.hit) {
          _drawText(canvas, '?', Offset(b.x + 13, by + 7), Colors.white, 22);
        }
      } else {
        canvas.drawRect(Rect.fromLTWH(b.x, by, b.w, b.h),
            Paint()..color = const Color(0xFFB45309));
        canvas.drawRect(
          Rect.fromLTWH(b.x + 1, by + 1, b.w - 2, b.h - 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFF451A03),
        );
        final lineP = Paint()..color = const Color(0xFF78350F);
        canvas.drawRect(Rect.fromLTWH(b.x, by + b.h / 2 - 1, b.w, 2), lineP);
        canvas.drawRect(Rect.fromLTWH(b.x + b.w / 2, by, 2, b.h / 2), lineP);
      }
    }

    final flagX = state.levelLength - 40;
    canvas.drawRect(Rect.fromLTWH(flagX, groundY - 190, 6, 190),
        Paint()..color = const Color(0xFFE2E8F0));
    canvas.drawCircle(Offset(flagX + 3, groundY - 195), 10,
        Paint()..color = const Color(0xFFFACC15));
    final wave = math.sin(state.frameCount * 0.12) * 4;
    final flagPath = Path()
      ..moveTo(flagX + 6, groundY - 180)
      ..lineTo(flagX + 52, groundY - 162 + wave)
      ..lineTo(flagX + 6, groundY - 144)
      ..close();
    canvas.drawPath(flagPath, Paint()..color = const Color(0xFFEF4444));

    final coinOuter = Paint()..color = const Color(0xFFF59E0B);
    final coinInner = Paint()..color = const Color(0xFFFEF08A);
    for (final c in state.coinsList) {
      final spinW =
          math.max(4.0, math.cos(state.frameCount * 0.12 + c.x).abs() * 11.0);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(c.x, c.y), width: spinW * 2, height: 22),
        coinOuter,
      );
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(c.x, c.y), width: spinW * 1.1, height: 14),
        coinInner,
      );
    }

    for (final z in state.zombies) {
      if (z.x + z.w < state.cameraX - 50 || z.x > state.cameraX + w + 50) {
        continue;
      }
      _drawZombie(canvas, z);
    }

    for (final p in state.projectiles) {
      final center = Offset(p.x + p.w / 2, p.y + p.h / 2);
      canvas.drawCircle(
        center,
        p.w / 2 + 2,
        Paint()
          ..color = p.isSuper
              ? const Color(0xFFF97316)
              : const Color(0xFFFBBF24),
      );
      canvas.drawCircle(center, p.w / 3, Paint()..color = Colors.white);
    }

    _drawPlayer(canvas, state.player);

    for (final pt in state.particles) {
      canvas.drawRect(
        Rect.fromLTWH(pt.x, pt.y, pt.size, pt.size),
        Paint()..color = pt.color,
      );
    }

    for (final ft in state.floatingTexts) {
      _drawText(canvas, ft.text, Offset(ft.x - 16, ft.y), ft.color, 13);
    }

    canvas.restore();
  }

  void _drawPlayer(Canvas canvas, PlayerEntity p) {
    if (p.invincibleTimer > 0 && (p.invincibleTimer ~/ 4) % 2 == 0) return;

    canvas.save();
    canvas.translate(p.x + p.w / 2, p.y + p.h / 2);
    if (p.facing == -1) canvas.scale(-1, 1);

    final walkSwing =
        p.onGround && p.vx.abs() > 0.4 ? math.sin(p.animTimer) * 5 : 0.0;

    if ((state.upgrades['speed'] ?? 1) >= 2) {
      canvas.drawRect(const Rect.fromLTWH(-16, 19, 32, 4),
          Paint()..color = const Color(0xFFEC4899));
      final wheel = Paint()..color = const Color(0xFFFBBF24);
      canvas.drawRect(const Rect.fromLTWH(-11, 22, 5, 3), wheel);
      canvas.drawRect(const Rect.fromLTWH(6, 22, 5, 3), wheel);
    }

    final jeans = Paint()..color = const Color(0xFF1E3A8A);
    canvas.drawRect(Rect.fromLTWH(-8 + walkSwing, 8, 6, 11), jeans);
    canvas.drawRect(Rect.fromLTWH(2 - walkSwing, 8, 6, 11), jeans);

    final shoeDark = Paint()..color = const Color(0xFF0F172A);
    final shoeSole = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(-9 + walkSwing, 17, 9, 5), shoeDark);
    canvas.drawRect(Rect.fromLTWH(2 - walkSwing, 17, 9, 5), shoeDark);
    canvas.drawRect(Rect.fromLTWH(-9 + walkSwing, 20, 9, 2), shoeSole);
    canvas.drawRect(Rect.fromLTWH(2 - walkSwing, 20, 9, 2), shoeSole);

    canvas.drawRect(const Rect.fromLTWH(-8, -7, 16, 16),
        Paint()..color = const Color(0xFF334155));
    final plaid = Paint()..color = const Color(0xFF94A3B8);
    canvas.drawRect(const Rect.fromLTWH(-2, -7, 2, 15), plaid);
    canvas.drawRect(const Rect.fromLTWH(3, -7, 2, 15), plaid);

    final jacket = Paint()..color = const Color(0xFF1D4ED8);
    canvas.drawRect(const Rect.fromLTWH(-10, -7, 6, 16), jacket);
    canvas.drawRect(const Rect.fromLTWH(4, -7, 6, 16), jacket);

    final skin = Paint()..color = const Color(0xFFD49557);
    if (p.shootPoseTimer > 0) {
      canvas.drawRect(const Rect.fromLTWH(4, -5, 13, 6), jacket);
      canvas.drawRect(const Rect.fromLTWH(15, -5, 4, 5), skin);
    } else {
      canvas.drawRect(Rect.fromLTWH(-4 - walkSwing * 0.6, -4, 7, 12), jacket);
      canvas.drawRect(Rect.fromLTWH(-3 - walkSwing * 0.6, 7, 5, 4), skin);
    }

    canvas.drawRect(const Rect.fromLTWH(-8, -22, 16, 15), skin);

    final hair = Paint()..color = const Color(0xFF18181B);
    canvas.drawRect(const Rect.fromLTWH(-9, -24, 18, 6), hair);
    canvas.drawRect(const Rect.fromLTWH(-9, -19, 4, 5), hair);

    final eye = Paint()..color = const Color(0xFF0F172A);
    canvas.drawRect(const Rect.fromLTWH(2, -16, 3, 3), eye);
    canvas.drawRect(const Rect.fromLTWH(1, -18, 5, 1.5), eye);
    canvas.drawRect(
        const Rect.fromLTWH(2, -11, 5, 2), Paint()..color = Colors.white);

    canvas.restore();
  }

  void _drawZombie(Canvas canvas, ZombieEntity z) {
    canvas.save();
    canvas.translate(z.x + z.w / 2, z.y + z.h / 2);
    if (z.vx > 0) canvas.scale(-1, 1);

    final wobble = math.sin(state.frameCount * 0.15 + z.animOffset) * 3;
    canvas.scale(z.w / 30.0, z.h / 44.0);

    final skinPaint = Paint()
      ..color = z.hurtTimer > 0 ? Colors.white : z.color;

    final pants = Paint()
      ..color =
          z.type == 'boss' ? const Color(0xFF4C1D95) : const Color(0xFF334155);
    canvas.drawRect(Rect.fromLTWH(-7 + wobble, 8, 6, 13), pants);
    canvas.drawRect(Rect.fromLTWH(1 - wobble, 8, 6, 13), pants);

    final shirtColor = z.type == 'runner'
        ? const Color(0xFF991B1B)
        : (z.type == 'brute'
            ? const Color(0xFFB45309)
            : const Color(0xFF475569));
    canvas.drawRect(
        const Rect.fromLTWH(-9, -7, 18, 16), Paint()..color = shirtColor);

    canvas.drawRect(const Rect.fromLTWH(-16, -5, 11, 5), skinPaint);
    canvas.drawRect(const Rect.fromLTWH(-14, -1, 9, 4), skinPaint);

    canvas.drawRect(const Rect.fromLTWH(-8, -22, 16, 15), skinPaint);

    if (z.type == 'brute') {
      canvas.drawRect(const Rect.fromLTWH(-10, -25, 20, 6),
          Paint()..color = const Color(0xFFFACC15));
    } else if (z.type == 'boss') {
      canvas.drawRect(const Rect.fromLTWH(-9, -26, 18, 5),
          Paint()..color = const Color(0xFFEF4444));
      final crown = Paint()..color = const Color(0xFFFACC15);
      canvas.drawRect(const Rect.fromLTWH(-6, -29, 4, 4), crown);
      canvas.drawRect(const Rect.fromLTWH(2, -29, 4, 4), crown);
    }

    final redEye = Paint()..color = const Color(0xFFEF4444);
    canvas.drawRect(const Rect.fromLTWH(-6, -16, 3, 3), redEye);
    canvas.drawRect(const Rect.fromLTWH(-1, -16, 3, 3), redEye);
    canvas.drawRect(const Rect.fromLTWH(-6, -11, 6, 3),
        Paint()..color = const Color(0xFF14532D));

    canvas.restore();

    if (z.hp < z.maxHp || z.type == 'boss') {
      final barW = z.w + 8;
      final barX = z.x - 4;
      final barY = z.y - 10;
      canvas.drawRect(Rect.fromLTWH(barX, barY, barW, 5),
          Paint()..color = const Color(0xFF0F172A));
      canvas.drawRect(
        Rect.fromLTWH(
            barX + 1, barY + 1, (barW - 2) * (z.hp / z.maxHp).clamp(0.0, 1.0), 3),
        Paint()
          ..color = z.type == 'boss'
              ? const Color(0xFFF43F5E)
              : const Color(0xFF22C55E),
      );
    }
  }

  void _drawText(
      Canvas canvas, String text, Offset pos, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w900,
          shadows: const [
            Shadow(color: Colors.black, offset: Offset(1, 1), blurRadius: 2),
          ],
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant _GameWorldPainter oldDelegate) => false;
}
