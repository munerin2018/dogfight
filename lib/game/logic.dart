// =============================================================
// logic.dart
// ドッグファイトの計算部分（純粋なロジック）。
//   ・角度や当たり判定などの小さな計算
//   ・飛行機／弾を1フレーム進める処理
//   ・敵AIの判断
// Flutter に依存しないので、test/logic_test.dart で検証できます。
// =============================================================

import 'dart:math';

import 'models.dart';

// 角度を -π〜π の範囲に正規化する。
// （旋回計算で角度がどんどん増減しても扱いやすくするため）
double normalizeAngle(double a) {
  while (a > pi) {
    a -= 2 * pi;
  }
  while (a < -pi) {
    a += 2 * pi;
  }
  return a;
}

// from から to を見たときの角度（ラジアン）。
double angleTo(Vec2 from, Vec2 to) {
  return atan2(to.y - from.y, to.x - from.x);
}

// 値を 0〜max の範囲に巻き戻す（画面端でループさせる＝トーラス状の空）。
double wrap(double v, double max) {
  final m = v % max;
  return m < 0 ? m + max : m;
}

// 2点 a,b が距離 radius 以内にあるか（円どうしの当たり判定）。
bool circleHit(Vec2 a, Vec2 b, double radius) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return dx * dx + dy * dy <= radius * radius;
}

// 現在の向き current から目標の向き target へ向くには、
// どちら回りに曲がればよいかを返す。
//   戻り値: -1（左/反時計回り） / 0（ほぼ正面） / 1（右/時計回り）
int steerToward(double current, double target, {double tolerance = 0.12}) {
  final diff = normalizeAngle(target - current);
  if (diff.abs() < tolerance) return 0;
  return diff > 0 ? 1 : -1;
}

// 飛行機を dt 秒ぶん進める（旋回・加減速・前進・クールダウン更新）。
// p を直接書き換えます。
//   turn  … -1:左 / 0:直進 / 1:右
//   thrust… true で加速、false で自然減速
void advancePlane(Plane p, double dt, {required int turn, required bool thrust}) {
  // 1) 旋回：向きを turn 方向へ回す
  p.angle = normalizeAngle(p.angle + turn * Plane.turnRate * dt);

  // 2) 加減速：スロットルON で加速、OFF で減速。最低速度は下回らない。
  if (thrust) {
    p.speed += Plane.accel * dt;
  } else {
    p.speed -= Plane.drag * dt;
  }
  p.speed = p.speed.clamp(Plane.minSpeed, Plane.maxSpeed);

  // 3) 前進：機首方向へ speed×dt だけ移動。画面端はループ。
  p.pos.x = wrap(p.pos.x + cos(p.angle) * p.speed * dt, World.width);
  p.pos.y = wrap(p.pos.y + sin(p.angle) * p.speed * dt, World.height);

  // 4) 発射クールダウンを減らす
  if (p.fireCooldown > 0) {
    p.fireCooldown -= dt;
  }
}

// 弾を dt 秒ぶん進める（移動＋寿命を減らす）。b を直接書き換えます。
void advanceBullet(Bullet b, double dt) {
  b.pos.x = wrap(b.pos.x + b.vel.x * dt, World.width);
  b.pos.y = wrap(b.pos.y + b.vel.y * dt, World.height);
  b.life -= dt;
}

// 飛行機の機首から弾を1発作る（向きはその機体の機首方向）。
// 発射した機体のクールダウンもセットします。
Bullet fireFrom(Plane p) {
  // 機首の少し前から発射（自分の弾が自分に当たらないように）
  final nose = Vec2(
    p.pos.x + cos(p.angle) * (Plane.radius + Bullet.radius),
    p.pos.y + sin(p.angle) * (Plane.radius + Bullet.radius),
  );
  final vel = Vec2(cos(p.angle) * Bullet.speed, sin(p.angle) * Bullet.speed);
  p.fireCooldown = Plane.fireInterval;
  return Bullet(pos: nose, vel: vel, fromPlayer: p.isPlayer);
}

// 敵AIの判断：自機(player)を追いかけて、正面に捉えたら撃つ。
//   ・自機の方向へ旋回
//   ・遠ければ加速して接近、近すぎれば加速しない
//   ・ほぼ正面 かつ クールダウンが空 なら発射
AiCommand decideEnemy(Plane enemy, Plane player) {
  final target = angleTo(enemy.pos, player.pos);
  final turn = steerToward(enemy.angle, target, tolerance: 0.18);
  final aligned = turn == 0;

  // 自機との距離（画面ループは無視した直線距離。挙動の目安として十分）
  final dx = player.pos.x - enemy.pos.x;
  final dy = player.pos.y - enemy.pos.y;
  final dist = sqrt(dx * dx + dy * dy);

  // 遠いときだけ加速して詰める（近すぎると素通りしてしまうため）
  final thrust = dist > 130;

  // 正面に捉え、撃てる状態なら発射
  final fire = aligned && enemy.fireCooldown <= 0;

  return AiCommand(turn: turn, thrust: thrust, fire: fire);
}
