import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'game.dart';
import 'score_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const DeveloperGameApp());
}

class DeveloperGameApp extends StatelessWidget {
  const DeveloperGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Developer Catcher',
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const GameScreen(),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final DeveloperGame _game = DeveloperGame();
  final ScoreStorage _scoreStorage = ScoreStorage();

  late final Ticker _ticker;
  StreamSubscription<AccelerometerEvent>? _accelSubscription;

  Duration? _lastTick;
  double _rawTiltX = 0;
  double _smoothTiltX = 0;
  double _accelZ = 0;

  bool _manualMode = false;
  bool _sensorError = false;
  bool _isForeground = true;
  int _lastSavedBestScore = 0;
  String? _statusBanner;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick)..start();
    _initBestScore();
    _startSensorStream();
  }

  Future<void> _initBestScore() async {
    final savedBest = await _scoreStorage.loadBestScore();
    if (!mounted) return;
    setState(() {
      _lastSavedBestScore = savedBest;
      _game.setInitialBestScore(savedBest);
    });
  }

  Future<void> _persistBestScoreIfNeeded() async {
    if (_game.bestScore > _lastSavedBestScore) {
      final newBest = _game.bestScore;
      _lastSavedBestScore = newBest;
      await _scoreStorage.saveBestScore(newBest);
    }
  }

  void _showBanner(String message) {
    _bannerTimer?.cancel();
    _statusBanner = message;
    _bannerTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _statusBanner = null);
      }
    });
  }

  void _startSensorStream() {
    _accelSubscription?.cancel();
    _accelSubscription = accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen(
      (AccelerometerEvent event) {
        if (!_manualMode && _isForeground) {
          // Invertimos X para que inclinar a la izquierda/derecha coincida con el movimiento en pantalla.
          _rawTiltX = (-event.x).clamp(-8.0, 8.0);
          _accelZ = event.z;
        }
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(() {
          _sensorError = true;
          _manualMode = true;
          _rawTiltX = 0;
          _smoothTiltX = 0;
          _accelZ = 0;
        });
      },
    );
  }

  void _onTick(Duration now) {
    final dt = _lastTick == null
        ? 0.0
        : ((now - _lastTick!).inMicroseconds / 1000000.0)
            .clamp(0.0, 0.035)
            .toDouble();
    _lastTick = now;

    if (!_isForeground || !_game.running || dt <= 0) {
      return;
    }

    final previousCentury = _game.centuryLevel;

    // Suavizado exponencial para evitar temblores leves por el pulso de la mano.
    const smoothingFactor = 0.25;
    _smoothTiltX += (_rawTiltX - _smoothTiltX) * smoothingFactor;
    final effectiveTiltX = _smoothTiltX.abs() < 0.18 ? 0.0 : _smoothTiltX;

    final event = _game.step(effectiveTiltX, dt);

    if (event == 1) {
      HapticFeedback.selectionClick();
      unawaited(_persistBestScoreIfNeeded());
      if (_game.centuryLevel > previousCentury) {
        _showBanner(
          '¡Nivel ${_game.centuryLevel + 1}! Velocidad x${_game.speedScale.toStringAsFixed(1)}',
        );
      }
    } else if (event == -1) {
      HapticFeedback.heavyImpact();
      unawaited(_persistBestScoreIfNeeded());
      if (_game.gameOver) {
        _statusBanner = null;
      }
    }

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb && state == AppLifecycleState.inactive) return;

    _isForeground = state == AppLifecycleState.resumed;
    if (!_isForeground) {
      _accelSubscription?.pause();
      _rawTiltX = 0;
      _smoothTiltX = 0;
      if (_game.running) {
        _game.running = false;
      }
    } else {
      if (_accelSubscription?.isPaused ?? false) {
        _accelSubscription?.resume();
      }
      _lastTick = null;
    }

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _accelSubscription?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _handleStartOrRestart() {
    setState(() {
      _statusBanner = null;
      _rawTiltX = 0;
      _smoothTiltX = 0;
      _game.startNewRun();
    });
  }

  void _handleManualReset() {
    unawaited(_persistBestScoreIfNeeded());
    setState(() {
      _statusBanner = null;
      _rawTiltX = 0;
      _smoothTiltX = 0;
      _game.reset(_game.size, keepBestScore: _game.bestScore);
    });
  }

  Widget _buildManualDirectionButton({
    required IconData icon,
    required String label,
    required double tiltValue,
  }) {
    return Listener(
      onPointerDown: (_) => _rawTiltX = tiltValue,
      onPointerUp: (_) => _rawTiltX = 0,
      onPointerCancel: (_) => _rawTiltX = 0,
      child: FilledButton.tonalIcon(
        onPressed: () {},
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Developer Catcher · Flutter'),
        actions: [
          IconButton(
            tooltip: 'Reiniciar',
            onPressed: _handleManualReset,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // HUD superior: Puntos, Récord y Vidas
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _HudStat(
                    label: 'Puntos',
                    value: '${_game.score}',
                    highlightColor: colorScheme.primary,
                  ),
                  _HudStat(
                    label: 'Récord',
                    value: '${_game.bestScore}',
                    highlightColor: Colors.amber.shade800,
                  ),
                  _HudStat(
                    label: 'Vidas',
                    value: '${_game.lives}',
                    highlightColor: _game.lives <= 1
                        ? Colors.redAccent
                        : Colors.green.shade700,
                  ),
                ],
              ),
            ),

            // Sub-barra de velocidad progresiva / nivel
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Nivel de velocidad: ${_game.centuryLevel + 1} (x${_game.speedScale.toStringAsFixed(1)})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    '+10 pts lenguaje · -1 vida bug o caída',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),

            // Control manual para emulador / pruebas sin inclinación
            SwitchListTile(
              dense: true,
              title: Text(
                _sensorError
                    ? 'Sensor no disponible · Control manual'
                    : 'Control manual (emulador / pruebas)',
              ),
              value: _manualMode,
              onChanged: (bool value) {
                setState(() {
                  _manualMode = value;
                  _rawTiltX = 0;
                  _smoothTiltX = 0;
                });
              },
            ),

            // Área principal del juego
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final currentSize =
                        Size(constraints.maxWidth, constraints.maxHeight);
                    if (currentSize != _game.size &&
                        currentSize.width > 0 &&
                        currentSize.height > 0) {
                      _game.reset(currentSize, keepBestScore: _game.bestScore);
                    }

                    return ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Fondo y guías dibujados con código Flutter
                          CustomPaint(
                            painter: _ArenaBackgroundPainter(
                              colorScheme: colorScheme,
                            ),
                          ),

                          // Ítems cayendo (lenguajes y bugs)
                          for (final item in _game.entities)
                            Positioned(
                              left: item.x - item.size / 2,
                              top: item.y - item.size / 2,
                              width: item.size,
                              height: item.size,
                              child: _FallingSprite(entity: item),
                            ),

                          // Desarrollador con su laptop en la parte inferior
                          if (_game.size.width > 0 && _game.size.height > 0)
                            Positioned(
                              left: _game.playerRect.left,
                              top: _game.playerRect.top,
                              width: _game.playerRect.width,
                              height: _game.playerRect.height,
                              child: const _DeveloperSprite(
                                assetPath: DeveloperGame.playerAssetPath,
                              ),
                            ),

                          // Aviso temporal al subir de centena (100, 200, 300...)
                          if (_statusBanner != null && _game.running)
                            Positioned(
                              top: 14,
                              left: 20,
                              right: 20,
                              child: Center(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 8,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      _statusBanner!,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Modal inicial o de "Juego terminado"
                          if (!_game.running)
                            Center(
                              child: Card(
                                elevation: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 24),
                                child: Padding(
                                  padding: const EdgeInsets.all(22),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _game.gameOver
                                            ? 'Juego terminado'
                                            : 'Developer Catcher',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _game.gameOver
                                            ? 'Puntaje final: ${_game.score}\nRécord máximo: ${_game.bestScore}'
                                            : 'Inclina el celular a izquierda o derecha para mover al desarrollador y atrapar lenguajes (+10 pts). Evita los bugs y no dejes caer lenguajes (-1 vida).',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton(
                                        onPressed: _handleStartOrRestart,
                                        child: Text(
                                          _game.gameOver
                                              ? 'Reiniciar'
                                              : 'Jugar / continuar',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

            // Controles táctiles opcionales cuando está activo el modo manual
            if (_manualMode)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildManualDirectionButton(
                      icon: Icons.arrow_back,
                      label: 'Izquierda',
                      tiltValue: -5.5,
                    ),
                    _buildManualDirectionButton(
                      icon: Icons.arrow_forward,
                      label: 'Derecha',
                      tiltValue: 5.5,
                    ),
                  ],
                ),
              ),

            // Lectura diagnóstica del sensor
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Text(
                'Inclinación X: ${_smoothTiltX.toStringAsFixed(1)}   ·   Eje Z: ${_accelZ.toStringAsFixed(1)} m/s²',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HudStat extends StatelessWidget {
  final String label;
  final String value;
  final Color highlightColor;

  const _HudStat({
    required this.label,
    required this.value,
    required this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: highlightColor,
          ),
        ),
      ],
    );
  }
}

class _FallingSprite extends StatelessWidget {
  final FallingEntity entity;

  const _FallingSprite({required this.entity});

  @override
  Widget build(BuildContext context) {
    final isBug = entity.kind == FallingKind.bug;

    return Container(
      decoration: BoxDecoration(
        color: isBug
            ? Colors.red.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isBug ? Colors.redAccent : Colors.indigo.shade200,
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: Image.asset(
        entity.assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(
          child: isBug
              ? const Icon(Icons.bug_report, color: Colors.redAccent, size: 26)
              : Text(
                  entity.label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
        ),
      ),
    );
  }
}

class _DeveloperSprite extends StatelessWidget {
  final String assetPath;

  const _DeveloperSprite({required this.assetPath});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.indigo.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.indigo.shade300, width: 1.5),
      ),
      padding: const EdgeInsets.all(4),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person, size: 24, color: Colors.indigo),
            Icon(Icons.laptop_mac, size: 22, color: Colors.indigo),
          ],
        ),
      ),
    );
  }
}

class _ArenaBackgroundPainter extends CustomPainter {
  final ColorScheme colorScheme;

  _ArenaBackgroundPainter({required this.colorScheme});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xffeef2ff);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = const Color(0xffdbe3f5)
      ..strokeWidth = 1;

    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Franja sutil inferior donde se desplaza el desarrollador
    final floorHeight = 96.0;
    final floorRect = Rect.fromLTWH(
      0,
      size.height - floorHeight,
      size.width,
      floorHeight,
    );
    canvas.drawRect(
      floorRect,
      Paint()..color = colorScheme.primary.withValues(alpha: 0.07),
    );
    canvas.drawLine(
      Offset(0, size.height - floorHeight),
      Offset(size.width, size.height - floorHeight),
      Paint()
        ..color = colorScheme.primary.withValues(alpha: 0.25)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ArenaBackgroundPainter oldDelegate) => false;
}