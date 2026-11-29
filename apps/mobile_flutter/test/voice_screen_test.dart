import 'package:aarogya_saathi/app/theme/theme.dart';
import 'package:aarogya_saathi/features/voice/voice_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('voice screen lays out the composer with a send button', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: buildTheme(), home: const VoiceScreen()),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('भेजें'), findsOneWidget); // default language is Hindi
  });
}
