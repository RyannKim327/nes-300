import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nes300/main.dart';
import 'package:nes300/screens/page_screen.dart';

void main() {
  testWidgets('app opens on the page one game selection', (tester) async {
    await tester.pumpWidget(const Nes300App());
    await tester.pump();

    expect(find.text('GAME MENU'), findsOneWidget);
    expect(find.text('PAGE 1'), findsOneWidget);
    expect(find.textContaining('1. 1942'), findsOneWidget);
    expect(find.byTooltip('Feedback'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
  });

  testWidgets('page screen shows game selection and controls', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PageScreen(page: 1)));
    await tester.pump();

    expect(find.text('GAME MENU'), findsOneWidget);
    expect(find.text('PAGE 1'), findsOneWidget);
    expect(find.textContaining('1. 1942'), findsOneWidget);
    expect(find.textContaining('10. Contra'), findsOneWidget);
    expect(find.text('> '), findsOneWidget);
    expect(find.text('SELECT'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('feedback dialog opens from the game menu', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PageScreen(page: 1)));
    await tester.pump();

    await tester.tap(find.byTooltip('Feedback'));
    await tester.pumpAndSettle();

    expect(find.text('Share your feedback'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Username'), findsWidgets);
    expect(find.text('Feedback'), findsWidgets);
    expect(find.text('Send'), findsOneWidget);
  });

  testWidgets('settings open from the game menu', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PageScreen(page: 1)));
    await tester.pump();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Controls'), findsOneWidget);
    expect(find.text('On-screen buttons'), findsOneWidget);
    expect(find.text('Control visibility'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('SELECT / START gap'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('SELECT / START gap'), findsOneWidget);
  });
}
