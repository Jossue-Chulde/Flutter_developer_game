import 'dart:math';
import 'package:flutter/widgets.dart';

enum FallingKind { language, bug }

class LanguageItem {
  final String id;
  final String label;
  final String assetPath;

  const LanguageItem({
    required this.id,
    required this.label,
    required this.assetPath,
  });
}

class FallingEntity {
  final FallingKind kind;
  final String label;
  final String assetPath;
  double x;
  double y;
  final double size;
  final double speedMultiplier;

  FallingEntity({
    required this.kind,
    required this.label,
    required this.assetPath,
    required this.x,
    required this.y,
    required this.size,
    required this.speedMultiplier,
  });
}

/// Motor independiente de sensores y de la interfaz.
class DeveloperGame {
  static const List<LanguageItem> languages = [
    LanguageItem(id: 'cpp', label: 'C++', assetPath: 'assets/images/cpp.png'),
    LanguageItem(
        id: 'python', label: 'Python', assetPath: 'assets/images/python.png'),
    LanguageItem(
        id: 'java', label: 'Java', assetPath: 'assets/images/java.png'),
    LanguageItem(id: 'js', label: 'JS', assetPath: 'assets/images/js.png'),
    LanguageItem(
        id: 'ts', label: 'TypeScript', assetPath: 'assets/images/typescript.png'),
    LanguageItem(
        id: 'html', label: 'HTML', assetPath: 'assets/images/html.png'),
    LanguageItem(id: 'css', label: 'CSS', assetPath: 'assets/images/css.png'),
    LanguageItem(
        id: 'dart', label: 'Dart', assetPath: 'assets/images/dart.png'),
    LanguageItem(id: 'sql', label: 'SQL', assetPath: 'assets/images/sql.png'),
    LanguageItem(
        id: 'csharp', label: 'C#', assetPath: 'assets/images/csharp.png'),
  ];

  static const String bugAssetPath = 'assets/images/bug.png';
  static const String playerAssetPath = 'assets/images/dev_laptop.png';

  final Random _random;
  late int _bestScore;

  DeveloperGame({Random? random, int bestScore = 0})
      : _random = random ?? Random() {
    _bestScore = bestScore;
  }

  Size size = Size.zero;
  int score = 0;
  int lives = 3;
  bool running = false;
  bool gameOver = false;

  /// Posición horizontal del centro del desarrollador (en píxeles lógicos).
  double playerX = 0;
  double get playerWidth => 78;
  double get playerHeight => 64;
  double get playerBottomMargin => 18;

  final List<FallingEntity> entities = [];
  double _spawnTimer = 0;
  int _lastCenturyMilestone = 0;

  int get bestScore => _bestScore;

  /// Sube gradualmente cada 100 puntos (0-99 -> 1.0x, 100-199 -> 1.2x, 200-299 -> 1.4x...).
  int get centuryLevel => score ~/ 100;
  double get speedScale => 1.0 + (centuryLevel * 0.20);

  void setInitialBestScore(int value) {
    if (value > _bestScore) {
      _bestScore = value;
    }
  }

  void reset(Size newSize, {int? keepBestScore}) {
    size = newSize;
    if (keepBestScore != null && keepBestScore > _bestScore) {
      _bestScore = keepBestScore;
    }
    score = 0;
    lives = 3;
    running = false;
    gameOver = false;
    playerX = newSize.width / 2;
    entities.clear();
    _spawnTimer = 0;
    _lastCenturyMilestone = 0;

    if (newSize.width >= 40 && newSize.height >= 40) {
      _spawnEntity(initialY: newSize.height * 0.12);
    }
  }

  void startNewRun() {
    if (lives <= 0 || gameOver) {
      reset(size);
    }
    gameOver = false;
    running = true;
  }

  Rect get playerRect {
    final top = size.height - playerBottomMargin - playerHeight;
    final left = playerX - playerWidth / 2;
    return Rect.fromLTWH(left, top, playerWidth, playerHeight);
  }

  void _spawnEntity({double? initialY}) {
    if (size.width < 60 || size.height < 60) return;

    const itemSize = 44.0;
    const horizontalPadding = 16.0;
    final minCenterX = horizontalPadding + itemSize / 2;
    final maxCenterX =
        max(minCenterX, size.width - horizontalPadding - itemSize / 2);
    final spawnX =
        minCenterX + _random.nextDouble() * max(0, maxCenterX - minCenterX);
    final spawnY = initialY ?? (-itemSize / 2);

    // ~72% probabilidad de lenguaje, ~28% de bug.
    final isBug = _random.nextDouble() < 0.28;
    final speedJitter = 0.88 + _random.nextDouble() * 0.30;

    if (isBug) {
      entities.add(
        FallingEntity(
          kind: FallingKind.bug,
          label: 'Bug',
          assetPath: bugAssetPath,
          x: spawnX,
          y: spawnY,
          size: itemSize,
          speedMultiplier: speedJitter,
        ),
      );
    } else {
      final lang = languages[_random.nextInt(languages.length)];
      entities.add(
        FallingEntity(
          kind: FallingKind.language,
          label: lang.label,
          assetPath: lang.assetPath,
          x: spawnX,
          y: spawnY,
          size: itemSize,
          speedMultiplier: speedJitter,
        ),
      );
    }
  }

  void _updateBestScoreIfNeeded() {
    if (score > _bestScore) {
      _bestScore = score;
    }
  }

  /// Retorna:
  ///  1 -> capturó un lenguaje (+10 pts)
  /// -1 -> perdió una vida (capturó un bug o dejó caer un lenguaje)
  ///  0 -> sin cambio de puntaje/vida
  int step(double tiltX, double dt) {
    if (!running || lives <= 0 || size.width < 40 || size.height < 40) {
      return 0;
    }

    // Movimiento horizontal fluido controlado por inclinación (eje horizontal).
    const maxHorizontalSpeed = 420.0;
    const tiltSensitivity = 95.0;
    final desiredVx =
        (tiltX * tiltSensitivity).clamp(-maxHorizontalSpeed, maxHorizontalSpeed);
    playerX += desiredVx * dt;

    final halfPlayer = playerWidth / 2;
    final minX = halfPlayer.clamp(0.0, size.width / 2);
    final maxX = (size.width - halfPlayer).clamp(minX, size.width);
    playerX = playerX.clamp(minX, maxX).toDouble();

    // Generación periódica de ítems (se acelera suavemente con el nivel de centena).
    final spawnInterval =
        (1.05 / (1.0 + centuryLevel * 0.12)).clamp(0.42, 1.05);
    _spawnTimer += dt;
    if (_spawnTimer >= spawnInterval) {
      _spawnTimer = 0;
      _spawnEntity();
    }

    int eventResult = 0;
    final baseFallSpeed = 145.0 * speedScale;
    final pRect = playerRect;

    for (int i = entities.length - 1; i >= 0; i--) {
      final item = entities[i];
      item.y += baseFallSpeed * item.speedMultiplier * dt;

      final itemRect = Rect.fromCenter(
        center: Offset(item.x, item.y),
        width: item.size * 0.85,
        height: item.size * 0.85,
      );

      // 1) Colisión con el desarrollador / laptop
      if (itemRect.overlaps(pRect)) {
        entities.removeAt(i);
        if (item.kind == FallingKind.language) {
          score += 10;
          _updateBestScoreIfNeeded();
          final currentMilestone = (score ~/ 100) * 100;
          if (currentMilestone > _lastCenturyMilestone) {
            _lastCenturyMilestone = currentMilestone;
          }
          if (eventResult == 0) eventResult = 1;
        } else {
          lives--;
          eventResult = -1;
          if (lives <= 0) {
            lives = 0;
            running = false;
            gameOver = true;
            break;
          }
        }
        continue;
      }

      // 2) Llegó al fondo sin ser atrapado
      if (item.y - item.size / 2 > size.height) {
        entities.removeAt(i);
        if (item.kind == FallingKind.language) {
          lives--;
          eventResult = -1;
          if (lives <= 0) {
            lives = 0;
            running = false;
            gameOver = true;
            break;
          }
        }
        // Si es bug y cae al fondo sin tocar al programador, no resta vida.
      }
    }

    return eventResult;
  }
}