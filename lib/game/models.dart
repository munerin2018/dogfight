// =============================================================
// models.dart
// ドッグファイトのデータと固定値。
//   ・物理／当たり判定／敵AI は logic.dart
//   ・画面（ゲームループ・入力・UI）は game_screen.dart
//   ・描画は plane_painter.dart
// に分けています。
//
// 座標系は「ワールド座標」（World.width × World.height）で統一し、
// 画面サイズへの拡大縮小は描画側（CustomPainter）だけで行います。
// こうするとロジックは Flutter に依存せず、VM 上のテストで検証できます。
// =============================================================

import 'dart:math';

// ゲームの進行状態
//   ready   … 開始前（スタート画面）
//   playing … プレイ中
//   win     … 敵を撃墜した（勝ち）
//   lose    … 自機が撃墜された（負け）
enum GameState { ready, playing, win, lose }

// ワールドの広さや共通の固定値
class World {
  static const double width = 360; // ワールドの横幅
  static const double height = 600; // ワールドの縦幅
}

// 2次元ベクトル（位置・速度に使う簡単な値）。
// Flutter の Offset を使わず自前にすることで、ロジックを純粋に保ちます。
class Vec2 {
  double x;
  double y;
  Vec2(this.x, this.y);

  // 長さ（大きさ）
  double get length => sqrt(x * x + y * y);
}

// 飛行機（自機・敵機の両方に使う）。
//   pos          … 位置（ワールド座標）
//   angle        … 機首の向き（ラジアン）。0 で右(+x)、π/2 で下(+y)。
//   speed        … 前進する速さ（px/秒）。常に機首方向へ進む。
//   hp           … 残り耐久。0 で撃墜。
//   isPlayer     … 自機なら true。
//   fireCooldown … 次に撃てるまでの残り秒数（0以下で発射可）。
class Plane {
  Vec2 pos;
  double angle;
  double speed;
  int hp;
  final bool isPlayer;
  double fireCooldown;

  Plane({
    required this.pos,
    required this.angle,
    required this.isPlayer,
    this.speed = minSpeed,
    this.hp = maxHp,
    this.fireCooldown = 0,
  });

  // 機体パラメータ（自機・敵機で共通）
  static const double radius = 12; // 当たり判定や見た目の半径
  static const int maxHp = 5; // 初期 HP
  static const double minSpeed = 70; // 最低速度（失速しない＝常に前進）
  static const double maxSpeed = 190; // 最高速度
  static const double accel = 130; // 加速度（スロットルON時）
  static const double drag = 80; // 自然減速（スロットルOFF時）
  static const double turnRate = 3.2; // 旋回の速さ（ラジアン/秒）
  static const double fireInterval = 0.30; // 連射間隔（秒）
}

// 弾。
//   pos       … 位置
//   vel       … 速度ベクトル（向き×速さ）
//   fromPlayer… 自機が撃った弾なら true（同士討ち防止に使う）
//   life      … 残り寿命（秒）。0以下で消滅＝射程制限。
class Bullet {
  Vec2 pos;
  Vec2 vel;
  final bool fromPlayer;
  double life;

  Bullet({
    required this.pos,
    required this.vel,
    required this.fromPlayer,
    this.life = lifeSpan,
  });

  static const double speed = 330; // 弾の速さ（px/秒）
  static const double lifeSpan = 1.1; // 寿命（秒）＝射程の目安
  static const double radius = 3; // 当たり判定や見た目の半径
}

// 敵AIが1フレームで出す指示。
//   turn  … -1:左旋回 / 0:直進 / 1:右旋回
//   thrust… 加速するか
//   fire  … 発射するか
class AiCommand {
  final int turn;
  final bool thrust;
  final bool fire;
  const AiCommand({required this.turn, required this.thrust, required this.fire});
}
