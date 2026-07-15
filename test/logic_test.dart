// ロジック（logic.dart）の自動テストです。
// Flutter に依存しない純粋関数なので、計算が正しいかを直接確認できます。

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:dogfight/game/logic.dart';
import 'package:dogfight/game/models.dart';

void main() {
  group('角度の計算', () {
    test('normalizeAngle は -π〜π に収める', () {
      expect(normalizeAngle(3 * pi).abs(), closeTo(pi, 1e-9));
      expect(normalizeAngle(-3 * pi).abs(), closeTo(pi, 1e-9));
      expect(normalizeAngle(0), 0);
    });

    test('angleTo は右隣を 0、真下を π/2 で返す', () {
      final from = Vec2(0, 0);
      expect(angleTo(from, Vec2(1, 0)), closeTo(0, 1e-9));
      expect(angleTo(from, Vec2(0, 1)), closeTo(pi / 2, 1e-9));
    });
  });

  group('当たり判定と巻き戻し', () {
    test('circleHit は半径内で true、外で false', () {
      expect(circleHit(Vec2(0, 0), Vec2(3, 0), 5), isTrue);
      expect(circleHit(Vec2(0, 0), Vec2(6, 0), 5), isFalse);
    });

    test('wrap は 0〜max でループする', () {
      expect(wrap(-1, 10), 9);
      expect(wrap(11, 10), 1);
      expect(wrap(5, 10), 5);
    });
  });

  group('操舵', () {
    test('steerToward は近い向きで 0、左右で -1/1', () {
      expect(steerToward(0, 0.01), 0); // ほぼ正面
      expect(steerToward(0, 1.0), 1); // 右へ回す
      expect(steerToward(0, -1.0), -1); // 左へ回す
    });
  });

  group('飛行機の前進', () {
    test('右向きなら +x 方向へ進む', () {
      final p = Plane(pos: Vec2(100, 100), angle: 0, isPlayer: true);
      advancePlane(p, 0.1, turn: 0, thrust: false);
      expect(p.pos.x, greaterThan(100)); // 右へ移動
      expect(p.pos.y, closeTo(100, 1e-6)); // 上下は変わらない
    });

    test('最低速度を下回らない（失速しない）', () {
      final p = Plane(pos: Vec2(0, 0), angle: 0, isPlayer: true, speed: Plane.minSpeed);
      for (int i = 0; i < 100; i++) {
        advancePlane(p, 0.1, turn: 0, thrust: false);
      }
      expect(p.speed, closeTo(Plane.minSpeed, 1e-6));
    });

    test('加速すると速くなる', () {
      final p = Plane(pos: Vec2(0, 0), angle: 0, isPlayer: true, speed: Plane.minSpeed);
      advancePlane(p, 0.1, turn: 0, thrust: true);
      expect(p.speed, greaterThan(Plane.minSpeed));
    });
  });

  group('発射と敵AI', () {
    test('fireFrom は機首方向へ弾を出し、クールダウンを入れる', () {
      final p = Plane(pos: Vec2(50, 50), angle: 0, isPlayer: true);
      final b = fireFrom(p);
      expect(b.fromPlayer, isTrue);
      expect(b.vel.x, greaterThan(0)); // 右へ飛ぶ
      expect(p.fireCooldown, greaterThan(0)); // すぐには撃てない
    });

    test('decideEnemy は自機の方へ曲がろうとする', () {
      // 敵は右向き(angle=0)、自機は真下にいる → 下(=正のy)へ向くため右回り(1)
      final enemy = Plane(pos: Vec2(100, 100), angle: 0, isPlayer: false);
      final player = Plane(pos: Vec2(100, 300), angle: 0, isPlayer: true);
      final cmd = decideEnemy(enemy, player);
      expect(cmd.turn, 1);
    });

    test('正面に捉え、クールダウンが空なら撃つ', () {
      // 敵は右向き、自機も右側 → ほぼ正面
      final enemy = Plane(pos: Vec2(100, 100), angle: 0, isPlayer: false);
      final player = Plane(pos: Vec2(300, 100), angle: 0, isPlayer: true);
      final cmd = decideEnemy(enemy, player);
      expect(cmd.fire, isTrue);
    });
  });
}
