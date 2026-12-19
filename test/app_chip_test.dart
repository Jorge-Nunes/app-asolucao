import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';

void main() {
  testWidgets('chip tem área de toque de 44 px', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(child: AppChip(label: 'Todos', count: 2, onTap: () {})),
        ),
      ),
    );

    expect(tester.getSize(find.byType(AppChip)).height, 44);
    expect(tester.getSize(find.byType(AppPressable)).height, 44);
  });

  testWidgets('chip compacto também mantém 44 px de toque', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: AppChip(
              label: 'Seguir',
              icon: Icons.gps_fixed_rounded,
              compact: true,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(AppChip)).height, 44);
    expect(tester.getSize(find.byType(AppPressable)).height, 44);
  });
}
