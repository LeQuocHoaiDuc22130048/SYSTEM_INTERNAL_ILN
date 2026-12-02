import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:system_inverter_likenew/widgets/animated_lucide_icon.dart';

void main() {
  test('AnimatedLucideIcon infers lucide-animated preset kinds by icon', () {
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.bell),
      LucideAnimationKind.ring,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.headset),
      LucideAnimationKind.ring,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.settings),
      LucideAnimationKind.spin,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.house),
      LucideAnimationKind.bounceUp,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.sendHorizontal),
      LucideAnimationKind.nudgeRight,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.clipboardList),
      LucideAnimationKind.tilt,
    );
    expect(
      AnimatedLucideIcon.inferKind(LucideIcons.layoutGrid),
      LucideAnimationKind.pop,
    );
  });

  testWidgets('AnimatedLucideIcon plays bounded animation on active change and settles cleanly', (
    tester,
  ) async {
    bool active = false;
    late StateSetter setLocalState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) {
              setLocalState = setState;
              return AnimatedLucideIcon(
                LucideIcons.bell,
                size: 24,
                color: Colors.blue,
                isActive: active,
              );
            },
          ),
        ),
      ),
    );

    expect(find.byIcon(LucideIcons.bell), findsOneWidget);

    setLocalState(() => active = true);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(Transform), findsWidgets);

    // Must finish and settle cleanly (bounded animation)
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.bell), findsOneWidget);
  });
}
