import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/folded/folded_hazards_art.dart';
import 'package:reflex_fighters/game/folded/folded_items_art.dart' show paintsMade;

// The folded tree: a tapered trunk with roots, bark and knots, limbs under flat light standing strips (drawn once,
// cached), and leaves drawn each frame that sway, fall and bounce. Drawing only: its boxes are exactly as before.

const dt = 1 / 60, floor = 1230.0;

void draw(Tree tree, {TreeLeaves? leaves, Color? tint}) {
  final r = PictureRecorder();
  foldedTree(Canvas(r), tree, floor, leaves: leaves, tint: tint);
  r.endRecording().dispose();
}

void main() {
  test('the tree\'s boxes (what you bump, stand on and what stops darts) are exactly as before', () {
    const tree = Tree(x: 1000), flipped = Tree(x: 1000, flipped: true);
    expect((Tree.trunkWidth, Tree.trunkHeight, Tree.branchWidth), (40.0, 400.0, 180.0));
    expect(Tree.branchHeights, [130.0, 260.0, 390.0]);
    expect([for (final b in tree.branches) (b.centreX, b.width, b.height)], [(890.0, 180.0, 130.0), (1110.0, 180.0, 260.0), (890.0, 180.0, 390.0)]);
    expect([for (final b in flipped.branches) b.centreX], [1110.0, 890.0, 1110.0]);
    expect((tree.top.centreX, tree.top.width, tree.top.height), (1000.0, 40.0, 400.0));
    expect(tree.base.rect(floor), const Rect.fromLTWH(980, floor - 130, 40, 130));
    expect(tree.trunk.rect(floor), const Rect.fromLTWH(980, floor - 400, 40, 400));
  });

  test('the trunk and branches are drawn once (cached); leaves swaying frame after frame make no new Paints', () {
    final tree = Tree(x: 3333 + Random().nextDouble()); // (a tree never drawn before)
    final leaves = TreeLeaves(random: Random(1));
    draw(tree, leaves: leaves, tint: const Color(0xFFD89AAE));
    final after = paintsMade;
    for (var i = 0; i < 300; i++) {
      leaves.update(dt, tree, floor, live: true);
      if (i == 30) leaves.branchLanded(1, tree, floor);
      draw(tree, leaves: leaves, tint: const Color(0xFFD89AAE));
    }
    expect(paintsMade, after);
    expect(leaves.clock, greaterThan(4)); // (it really was swaying)
  });

  test('at most 40 leaf shapes a frame, falling leaves included', () {
    const tree = Tree(x: 600);
    final leaves = TreeLeaves(random: Random(2));
    for (var i = 0; i < 600; i++) {
      leaves.update(dt, tree, floor, live: true);
      if (i % 20 == 0) leaves.branchLanded(i % 3, tree, floor);
      draw(tree, leaves: leaves);
      expect(leaves.shapesLastFrame, lessThanOrEqualTo(40));
    }
  });

  test('falling leaves: never more than 3, and each is gone once it has landed and faded', () {
    const tree = Tree(x: 600);
    final leaves = TreeLeaves(random: Random(3));
    leaves.update(dt, tree, floor, live: true);
    for (var i = 0; i < 5; i++) {
      leaves.branchLanded(0, tree, floor); // (the lowest branch, 130 up: they land in about 2.4 s)
      expect(leaves.fallingCount, lessThanOrEqualTo(TreeLeaves.maxFalling));
    }
    expect(leaves.fallingCount, greaterThan(0));
    var landed = false;
    for (var t = 0.0; t < 4.2; t += dt) { // (from just over the branch to the floor, then the fade; the next falls at 5 s)
      leaves.update(dt, tree, floor, live: true);
      expect(leaves.fallingCount, lessThanOrEqualTo(TreeLeaves.maxFalling));
      for (final at in leaves.fallingAt) {
        expect(at.dy, lessThanOrEqualTo(floor)); // (never below the floor)
        if (at.dy >= floor - 3) landed = true;
      }
    }
    expect(landed, isTrue);
    expect(leaves.fallingCount, 0); // landed, faded and gone (the next one isn't due for 4-8 s)
  });

  test('paused: nothing moves; SCREEN SHAKE OFF: no sway and no falling leaves (a still tree)', () {
    const tree = Tree(x: 600);
    final leaves = TreeLeaves(random: Random(4));
    for (var i = 0; i < 30; i++) {
      leaves.update(dt, tree, floor, live: true);
    }
    leaves.branchLanded(2, tree, floor);
    final clock = leaves.clock, at = leaves.fallingAt;
    for (var i = 0; i < 120; i++) {
      leaves.update(0, tree, floor, live: true); // paused: no time passes
    }
    expect(leaves.clock, clock);
    expect(leaves.fallingAt, at);
    leaves.update(dt, tree, floor, live: false); // SCREEN SHAKE OFF
    expect((leaves.live, leaves.fallingCount), (false, 0));
    leaves.branchLanded(2, tree, floor);
    expect(leaves.fallingCount, 0); // (no leaves drop either)
  });
}
