# Flutter Developer Game

Videojuego móvil desarrollado en **Flutter y Dart** donde controlas a un desarrollador con su laptop en la parte inferior de la pantalla inclinando el dispositivo para atrapar lenguajes de programación y evitar errores (`bug`).

## Descripción y objetivo del videojuego

El objetivo del juego es sumar la mayor cantidad de puntos posible capturando símbolos de lenguajes de programación que caen desde la parte superior de la pantalla antes de que lleguen al fondo, mientras evitas atrapar símbolos de *bug*.

### Reglas y mecánicas

* **Lenguajes objetivo (10):** C++, Python, Java, JS, TypeScript, HTML, CSS, Dart, SQL y C#
* **Puntuación:** Capturar un lenguaje suma **+10 puntos**
* **Vidas:** Se inicia con **3 vidas**; se pierde **1 vida** al capturar un *bug* o al dejar caer un lenguaje sin atraparlo (si un *bug* llega al fondo sin ser capturado, no resta vida)
* **Dificultad progresiva:** Cada vez que el puntaje alcanza una nueva centena (`100`, `200`, `300`...), aumenta gradualmente la velocidad de caída y el ritmo de aparición
* **Récord local:** La puntuación máxima alcanzada se guarda de forma persistente en el dispositivo mediante `shared_preferences`
* **Estados de partida:** Cuenta con pantalla/tarjeta inicial para comenzar (*"Jugar / continuar"*) y pantalla de *"Juego terminado"* al quedarse sin vidas, con opción de reiniciar

## Sensores utilizados y explicación de su funcionamiento

El juego utiliza el **acelerómetro** del dispositivo a través del paquete `sensors_plus` (`accelerometerEventStream` con `SensorInterval.gameInterval`).

* **Qué mide y cómo se usa:** Mide aceleración lineal en m/s² (incluyendo componente gravitatoria). Al inclinar el teléfono hacia la izquierda o derecha en orientación vertical bloqueada (`portraitUp`), se utiliza el componente horizontal (`-event.x`) para desplazar lateralmente al desarrollador en su carril inferior.
* **Suavizado y zona muerta:** Se aplica un filtro de suavizado exponencial y un umbral mínimo para reducir el temblor natural del pulso y evitar movimientos no deseados en reposo.
* **Ciclo de vida y control manual:** La suscripción al sensor se pausa cuando la aplicación pasa a segundo plano y se reanuda al volver (`WidgetsBindingObserver`). Además, incluye un interruptor de **Control manual** (botones de izquierda y derecha) para probar en PC/emulador o como respaldo si el sensor presenta fallos.

## Arquitectura de la solución

El proyecto separa la lógica del juego, la persistencia local y la interfaz/sensores en módulos independientes:

```text
Flutter_developer_game/
├── assets/
│   └── images/           # Imágenes de lenguajes, bug y desarrollador con laptop
├── lib/
│   ├── game.dart         # Motor del juego: entidades, movimiento, colisiones y progresión
│   ├── score_storage.dart# Persistencia local del récord máximo con shared_preferences
│   └── main.dart         # UI, acelerómetro, control manual, ciclo de vida y canvas
└── test/
    ├── game_test.dart    # Pruebas unitarias de reglas y motor
    └── widget_test.dart  # Pruebas de interfaz y flujo inicial
```

- lib/game.dart (DeveloperGame): Mantiene el estado (score, bestScore, lives, running, gameOver, playerX, entities), calcula el multiplicador de velocidad por centena y resuelve colisiones y caídas en cada paso (step). 
- lib/score_storage.dart (ScoreStorage): Lee y guarda el puntaje máximo (best_score) de forma local. 
- lib/main.dart (DeveloperGameApp, GameScreen): Coordina el Ticker de cuadros, el StreamSubscription del acelerómetro, la retroalimentación háptica (HapticFeedback), el dibujo del escenario con CustomPainter, los sprites con respaldo visual (errorBuilder) y los modales de inicio y fin de partida


## Instrucciones de instalación y ejecución
### 1. Requisitos previos
•	Flutter SDK y Dart SDK configurados (flutter doctor -v sin errores) 
•	Android SDK / Android Studio (o un dispositivo Android físico con Depuración USB habilitada) 
### 2. Instalar dependencias y preparar recursos
```
flutter pub get
```
Verifica que existan las imágenes correspondientes dentro de assets/images/ (dev_laptop.png, bug.png, cpp.png, python.png, java.png, js.png, typescript.png, html.png, css.png, dart.png, sql.png y csharp.png) y que assets/images/ esté declarada en pubspec.yaml

### 3. Analizar y ejecutar pruebas
```
flutter analyze
flutter test
```

### 4. Ejecutar en dispositivo físico o generar APK
Conecta el teléfono por USB y autoriza la depuración:
```
flutter devices
flutter run
```
Para compilar la APK (de prueba o de lanzamiento):
```
flutter build apk --debug
flutter build apk --release
```
La APK generada quedará en build/app/outputs/flutter-apk/.   

---
## Capturas de pantalla de la aplicación
---
| Movimiento con Sensor | Movimiento con Botones | 
|:---:|:---:|
| <img width="579" height="1280" alt="img1" src="https://github.com/user-attachments/assets/39adb6bc-870f-4aaf-a133-61e583bcb6c3" /> | <img width="579" height="1280" alt="img2" src="https://github.com/user-attachments/assets/adc73ccc-01fe-4b78-b355-f4ca03117b95" /> |
| Juego Terminado | Progreso de Juego |
| <img width="579" height="1280" alt="img3" src="https://github.com/user-attachments/assets/1a75d540-440c-4919-ae10-c9092aeef588" /> | <img width="579" height="1280" alt="img4" src="https://github.com/user-attachments/assets/78271909-e0f4-4e6a-a4ab-cf41680ec6d9" /> |

---
## APK

https://drive.google.com/file/d/1Y9raO2MwMHU0uSZ9LeLW9nyc3g7Y6zkm/view?usp=sharing

