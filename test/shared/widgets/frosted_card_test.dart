import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/settings/presentation/widgets/settings_ui_components.dart';
import 'package:shonenx/shared/widgets/frosted_card.dart';
import 'package:shonenx/shared/widgets/liquid_glass.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  group('LiquidGlass & FrostedCard', () {
    testWidgets('renders without missing shader exception', (tester) async {
      await tester.pumpWidget(
        wrap(
          const FrostedCard(
            radius: 18,
            blurSigma: 8,
            borderColor: Colors.orange,
            borderWidth: 2,
            child: Text('Frosted content'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Frosted content'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final glass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
      expect(glass.borderColor, Colors.orange);
      expect(glass.borderWidth, 2);
      expect(glass.radius, 18);
    });

    testWidgets('FrostedSettingsSection renders title, subtitle, and dividers', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const FrostedSettingsSection(
            title: 'Display',
            subtitle: 'Visual preferences',
            children: [
              ListTile(title: Text('Item 1')),
              ListTile(title: Text('Item 2')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DISPLAY'), findsOneWidget);
      expect(find.text('Visual preferences'), findsOneWidget);
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
    });

    testWidgets('SettingsSection avoids blur by default', (tester) async {
      await tester.pumpWidget(
        wrap(
          SettingsSection(
            title: 'General',
            children: [
              SettingsNavTile(
                icon: Icons.palette_outlined,
                title: 'Appearance',
                subtitle: 'Theme settings',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FrostedSettingsSection), findsNothing);
      expect(find.byType(FrostedCard), findsNothing);
      expect(find.text('GENERAL'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
    });

    testWidgets('SettingsSection opts into FrostedSettingsSection', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          SettingsSection(
            title: 'General',
            frosted: true,
            children: [
              SettingsNavTile(
                icon: Icons.palette_outlined,
                title: 'Appearance',
                subtitle: 'Theme settings',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FrostedSettingsSection), findsOneWidget);
      expect(find.byType(FrostedCard), findsOneWidget);
      expect(find.text('GENERAL'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
    });
  });
}
