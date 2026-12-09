import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_developer_game/main.dart';

void main() {
  testWidgets('Muestra el menú inicial y permite iniciar la partida',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DeveloperGameApp());

    expect(find.text('Developer Catcher · Flutter'), findsOneWidget);
    expect(find.text('Developer Catcher'), findsOneWidget);
    expect(find.text('Jugar / continuar'), findsOneWidget);

    await tester.tap(find.text('Jugar / continuar'));
    await tester.pump();

    expect(find.text('Jugar / continuar'), findsNothing);
  });
}