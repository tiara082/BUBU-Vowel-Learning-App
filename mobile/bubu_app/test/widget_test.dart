import 'package:flutter_test/flutter_test.dart';
import 'package:bubu_app/main.dart';

void main() {
  testWidgets('BubuApp shows splash screen then home screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BubuApp());
    expect(find.text('BUBU'), findsOneWidget);
    expect(find.text('Belajar Huruf Vokal Anak'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('BUBU • Huruf Vokal'), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Galeri'), findsOneWidget);
  });
}
