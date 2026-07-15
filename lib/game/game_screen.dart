// =============================================================
// game_screen.dart
// ドッグファイト本体（画面・ゲームループ・入力・UI）。
//   ・自機を 旋回／加速／射撃 で操作
//   ・敵機(AI)は自機を追って撃ってくる
//   ・弾が当たると HP が減り、先に HP0 になった方が負け
// 計算は logic.dart、描画は plane_painter.dart に分けています。
// =============================================================

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'logic.dart';
import 'models.dart';
import 'plane_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final Random _random = Random();
  final FocusNode _focusNode = FocusNode();

  // 機体・弾
  late Plane _player;
  late Plane _enemy;
  final List<Bullet> _bullets = [];

  // 背景の星（割合座標 0〜1）。最初に一度だけ作る。
  late final List<Offset> _stars =
      List.generate(40, (_) => Offset(_random.nextDouble(), _random.nextDouble()));

  GameState _state = GameState.ready;
  int _score = 0; // 敵に当てた回数

  Timer? _timer;
  static const double _dt = 0.016; // 1フレームの秒数（約60fps）

  // 入力フラグ（キーボード／ボタンの押しっぱなしを表す）
  bool _turnLeft = false;
  bool _turnRight = false;
  bool _thrust = false;
  bool _firing = false;

  @override
  void initState() {
    super.initState();
    _resetPlanes();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  // 自機・敵機を初期位置に戻す
  void _resetPlanes() {
    // 自機は下中央で上向き、敵機は上中央で下向き（向かい合う配置）
    _player = Plane(
      pos: Vec2(World.width / 2, World.height * 0.75),
      angle: -pi / 2, // 上向き
      isPlayer: true,
    );
    _enemy = Plane(
      pos: Vec2(World.width / 2, World.height * 0.25),
      angle: pi / 2, // 下向き
      isPlayer: false,
    );
    _bullets.clear();
  }

  void _startGame() {
    _resetPlanes();
    _score = 0;
    _state = GameState.playing;
    _turnLeft = _turnRight = _thrust = _firing = false;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    setState(() {});
  }

  // -----------------------------------------------------------
  // ゲームループ（1フレームの処理）
  // -----------------------------------------------------------
  void _tick() {
    if (_state != GameState.playing) return;

    // 1) 自機を入力に従って動かす
    final pTurn = (_turnLeft ? -1 : 0) + (_turnRight ? 1 : 0);
    advancePlane(_player, _dt, turn: pTurn, thrust: _thrust);
    if (_firing && _player.fireCooldown <= 0) {
      _bullets.add(fireFrom(_player));
    }

    // 2) 敵機をAIで動かす
    final cmd = decideEnemy(_enemy, _player);
    advancePlane(_enemy, _dt, turn: cmd.turn, thrust: cmd.thrust);
    if (cmd.fire) {
      _bullets.add(fireFrom(_enemy));
    }

    // 3) 弾を動かし、寿命切れを消す
    for (final b in _bullets) {
      advanceBullet(b, _dt);
    }
    _bullets.removeWhere((b) => b.life <= 0);

    // 4) 当たり判定（自分の弾は相手にだけ当たる）
    _resolveHits();

    // 5) 勝敗判定
    if (_enemy.hp <= 0) {
      _state = GameState.win;
      _timer?.cancel();
    } else if (_player.hp <= 0) {
      _state = GameState.lose;
      _timer?.cancel();
    }

    setState(() {});
  }

  // 弾と機体の当たり判定。当たった弾は消し、HPを減らす。
  void _resolveHits() {
    _bullets.removeWhere((b) {
      // 自機の弾 → 敵に当たるか
      if (b.fromPlayer) {
        if (_enemy.hp > 0 && circleHit(b.pos, _enemy.pos, Plane.radius)) {
          _enemy.hp--;
          _score++;
          return true; // この弾は消す
        }
      } else {
        // 敵の弾 → 自機に当たるか
        if (_player.hp > 0 && circleHit(b.pos, _player.pos, Plane.radius)) {
          _player.hp--;
          return true;
        }
      }
      return false;
    });
  }

  // -----------------------------------------------------------
  // 入力（キーボード）
  // -----------------------------------------------------------
  void _onKey(KeyEvent event) {
    final k = event.logicalKey;
    // 押した／離した で対応するフラグを切り替える
    final down = event is KeyDownEvent;
    final up = event is KeyUpEvent;
    if (!down && !up) return; // リピートは無視

    if (k == LogicalKeyboardKey.arrowLeft) _turnLeft = down;
    if (k == LogicalKeyboardKey.arrowRight) _turnRight = down;
    if (k == LogicalKeyboardKey.arrowUp) _thrust = down;
    if (k == LogicalKeyboardKey.space) _firing = down;
  }

  // -----------------------------------------------------------
  // 画面
  // -----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1026),
      body: SafeArea(
        child: KeyboardListener(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _onKey,
          child: Column(
            children: [
              _buildStatusBar(),
              Expanded(child: Center(child: _buildField())),
              _buildControls(),
            ],
          ),
        ),
      ),
    );
  }

  // 上部のスコア・HP表示
  Widget _buildStatusBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _hpLabel('自機', _player.hp, const Color(0xFF26C6DA)),
          Text('SCORE $_score',
              style: const TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          _hpLabel('敵機', _enemy.hp, const Color(0xFFEF5350)),
        ],
      ),
    );
  }

  // HP を小さな四角の並びで表す
  Widget _hpLabel(String name, int hp, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        Row(
          children: List.generate(
            Plane.maxHp,
            (i) => Container(
              width: 12,
              height: 8,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: i < hp ? color : Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // プレイ領域（縦横比をワールドに合わせる）
  Widget _buildField() {
    return AspectRatio(
      aspectRatio: World.width / World.height,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: PlanePainter(
                  player: _player,
                  enemy: _enemy,
                  bullets: _bullets,
                  stars: _stars,
                ),
              ),
            ),
            if (_state == GameState.ready)
              _buildOverlay('✈ ドッグファイト', 'Start Game'),
            if (_state == GameState.win)
              _buildOverlay('🎉 敵機を撃墜！（SCORE $_score）', 'Restart'),
            if (_state == GameState.lose)
              _buildOverlay('💥 撃墜された…', 'Restart'),
          ],
        ),
      ),
    );
  }

  // 下部の操作ボタン（押しっぱなしで効く）
  Widget _buildControls() {
    final enabled = _state == GameState.playing;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _holdButton(Icons.rotate_left, enabled, (v) => _turnLeft = v),
          _holdButton(Icons.rotate_right, enabled, (v) => _turnRight = v),
          _holdButton(Icons.local_fire_department, enabled, (v) => _thrust = v,
              color: Colors.deepOrange),
          _holdButton(Icons.gps_fixed, enabled, (v) => _firing = v,
              color: Colors.green),
        ],
      ),
    );
  }

  // 「押している間だけ true」になるボタン。
  // Listener で指の上げ下げを拾い、setFlag で入力フラグを切り替える。
  Widget _holdButton(
    IconData icon,
    bool enabled,
    void Function(bool) setFlag, {
    Color color = Colors.indigo,
  }) {
    return Listener(
      onPointerDown: enabled ? (_) => setFlag(true) : null,
      onPointerUp: enabled ? (_) => setFlag(false) : null,
      onPointerCancel: enabled ? (_) => setFlag(false) : null,
      child: Container(
        width: 64,
        height: 52,
        decoration: BoxDecoration(
          color: enabled ? color : Colors.white12,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      ),
    );
  }

  // スタート／リザルトのオーバーレイ
  Widget _buildOverlay(String title, String button) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.7),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _startGame,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  textStyle:
                      const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                child: Text(button),
              ),
              const SizedBox(height: 12),
              const Text('← → 旋回 / ↑ 加速 / SPACE 射撃',
                  style: TextStyle(color: Colors.white60, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
