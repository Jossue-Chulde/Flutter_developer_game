import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_developer_game/game.dart';

void main() {
  test('capturar lenguaje suma 10 puntos y actualiza récord', () {
    final game = DeveloperGame()..reset(const Size(360, 640));
    game.startNewRun();
    game.entities.clear();
    game.entities.add(
      FallingEntity(
        kind: FallingKind.language,
        label: 'Dart',
        assetPath: 'assets/images/dart.png',
        x: game.playerX,
        y: game.playerRect.center.dy,
        size: 44,
        speedMultiplier: 1.0,
      ),
    );

    final result = game.step(0, 0.016);
    expect(result, 1);
    expect(game.score, 10);
    expect(game.bestScore, 10);
  });

  test('capturar bug o dejar caer lenguaje resta una vida', () {
    final game = DeveloperGame()..reset(const Size(360, 640));
    game.startNewRun();
    game.entities.clear();
    game.entities.add(
      FallingEntity(
        kind: FallingKind.bug,
        label: 'Bug',
        assetPath: DeveloperGame.bugAssetPath,
        x: game.playerX,
        y: game.playerRect.center.dy,
        size: 44,
        speedMultiplier: 1.0,
      ),
    );

    expect(game.step(0, 0.016), -1);
    expect(game.lives, 2);
  });

  test('cada 100 puntos aumenta la escala de velocidad', () {
    final game = DeveloperGame()..reset(const Size(360, 640));
    expect(game.speedScale, closeTo(1.0, 0.001));
    game.score = 100;
    expect(game.speedScale, greaterThan(1.0));
  });
}