// =============================================================
// plane_painter.dart
// ゲーム画面の描画担当（CustomPainter）。
//   ・夜空の背景＋星
//   ・自機（シアン）／敵機（赤）の三角形
//   ・弾（小さな丸）
// ワールド座標を画面サイズへ拡大して描きます。
// ロジックは持たず「描くだけ」に徹しています。
// =============================================================

import 'dart:math';

import 'package:flutter/material.dart';

import 'models.dart';

class PlanePainter extends CustomPainter {
  final Plane player;
  final Plane enemy;
  final List<Bullet> bullets;
  final List<Offset> stars; // 背景の星（ワールド座標、0〜1の割合）

  PlanePainter({
    required this.player,
    required this.enemy,
    required this.bullets,
    required this.stars,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ワールド座標 → 画面座標 への倍率。
    // AspectRatio で縦横比をそろえているので、縦横どちらの倍率も同じになります。
    final scale = size.width / World.width;

    _drawBackground(canvas, size);
    _drawStars(canvas, size);

    // 弾を先に描く（機体の下に来てもよい程度の重なり）
    for (final b in bullets) {
      _drawBullet(canvas, b, scale);
    }

    // 機体（撃墜されていなければ描く）
    if (enemy.hp > 0) {
      _drawPlane(canvas, enemy, scale, const Color(0xFFEF5350));
    }
    if (player.hp > 0) {
      _drawPlane(canvas, player, scale, const Color(0xFF26C6DA));
    }
  }

  // 夜空のグラデーション背景
  void _drawBackground(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0B1026), Color(0xFF161B3A)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  // 星をぽつぽつ描く
  void _drawStars(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.6);
    for (final s in stars) {
      canvas.drawCircle(Offset(s.dx * size.width, s.dy * size.height), 1.2, paint);
    }
  }

  // 弾を丸で描く
  void _drawBullet(Canvas canvas, Bullet b, double scale) {
    final paint = Paint()
      ..color = b.fromPlayer ? const Color(0xFFB2FF59) : const Color(0xFFFFAB40);
    canvas.drawCircle(
      Offset(b.pos.x * scale, b.pos.y * scale),
      Bullet.radius * scale,
      paint,
    );
  }

  // 飛行機を「機首方向を向いた三角形」で描く
  void _drawPlane(Canvas canvas, Plane p, double scale, Color color) {
    final cx = p.pos.x * scale;
    final cy = p.pos.y * scale;
    final r = Plane.radius * scale;

    // 機体の3頂点（機首・左後ろ・右後ろ）をローカル座標で作り、
    // angle ぶん回転させてから中心へ移動する。
    final nose = _rotate(r, 0, p.angle); // 機首（前方）
    final left = _rotate(-r * 0.8, -r * 0.7, p.angle); // 左の翼端
    final right = _rotate(-r * 0.8, r * 0.7, p.angle); // 右の翼端

    final path = Path()
      ..moveTo(cx + nose.dx, cy + nose.dy)
      ..lineTo(cx + left.dx, cy + left.dy)
      ..lineTo(cx + right.dx, cy + right.dy)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
    // 機体の輪郭を少し描いて見やすく
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  // (x,y) を angle だけ回転させた Offset を返す
  Offset _rotate(double x, double y, double angle) {
    final c = cos(angle);
    final s = sin(angle);
    return Offset(x * c - y * s, x * s + y * c);
  }

  @override
  bool shouldRepaint(covariant PlanePainter oldDelegate) => true;
}
