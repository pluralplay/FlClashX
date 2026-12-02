import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    bool isSelected = true,
    bool outlinesSelection = true,
    bool remote = false,
    bool glass = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: RemoteFocusAdapter(
        enabled: remote,
        child: LiquidGlassScope(
          enabled: glass,
          quality: LiquidGlassQuality.ultra,
          child: Center(
            child: CommonCard(
              isSelected: isSelected,
              outlinesSelection: outlinesSelection,
              radius: AppCorner.lg,
              onPressed: () {},
              child: const SizedBox.square(dimension: 80),
            ),
          ),
        ),
      ),
    ),
  );

  BorderSide? sideOf(WidgetTester tester, Set<WidgetState> states) => tester
      .widget<FilledButton>(find.byType(FilledButton))
      .style!
      .side!
      .resolve(states);

  ColorScheme schemeOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(FilledButton))).colorScheme;

  testWidgets('a selected card that outlines it takes a thin primary line', (
    tester,
  ) async {
    await pump(tester);

    final side = sideOf(tester, const {});
    expect(side?.color, schemeOf(tester).primary);
    expect(side?.width, 1);
  });

  testWidgets('an unselected card, or one not asked to, draws no line', (
    tester,
  ) async {
    await pump(tester, isSelected: false);
    expect(sideOf(tester, const {}), BorderSide.none);

    await pump(tester, outlinesSelection: false);
    expect(sideOf(tester, const {}), BorderSide.none);
  });

  testWidgets('the focus ring takes the place of the line', (tester) async {
    await pump(tester, remote: true);

    final side = sideOf(tester, const {WidgetState.focused});
    expect(side, focusRingSide(schemeOf(tester)));
  });

  testWidgets('on glass the line is drawn over the frosted pane', (
    tester,
  ) async {
    await pump(tester, glass: true);

    final over = find.descendant(
      of: find.byType(FilledButton),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground,
      ),
    );
    expect(over, findsOneWidget);
    expect(
      find.descendant(of: over, matching: find.byType(LiquidGlass)),
      findsOneWidget,
    );
    final shape =
        (tester.widget<DecoratedBox>(over).decoration as ShapeDecoration).shape
            as OutlinedBorder;
    expect(shape.side.color, schemeOf(tester).primary);
  });
}
