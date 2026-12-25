import 'package:deadwax/ui/widgets/marquee_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('MarqueeText restarts scrolling when text changes to another overflowing title', (
    WidgetTester tester,
  ) async {
    Future<void> pumpMarquee(String text) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 120,
                child: MarqueeText(
                  text: text,
                  style: const TextStyle(fontSize: 16),
                  velocityPxPerSecond: 120,
                  initialPause: const Duration(milliseconds: 50),
                  endPause: const Duration(milliseconds: 50),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpMarquee(
      'First Very Long Track Title That Definitely Overflows Narrow Width',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 200));

    ScrollableState scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable),
    );
    expect(scrollable.position.pixels, greaterThan(0));

    // Switch to a second overflowing title at the exact same container width.
    await pumpMarquee(
      'Second Very Long Track Title That Must Restart Horizontal Marquee',
    );
    await tester.pump();

    scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.pixels, equals(0));

    // Advance past initialPause (fires timer) + scroll frames; marquee must move again.
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scrollable.position.pixels, greaterThan(0));

    // Dispose cleanly to cancel any pending pause timers.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
