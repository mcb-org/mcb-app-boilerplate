import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mcb_app_boilerplate/app/boot_error_app.dart';
import 'package:mcb_app_boilerplate/shared/widgets/app_feedback.dart';

void main() {
  testWidgets('BootErrorApp explains missing configuration', (tester) async {
    await tester.pumpWidget(
      const BootErrorApp(message: 'Missing APP_ROLE'),
    );

    expect(find.text('App configuration required'), findsOneWidget);
    expect(find.text('Missing APP_ROLE'), findsOneWidget);
  });

  testWidgets('AppErrorView triggers retry callback', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppErrorView(
            message: 'Something failed',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Something failed'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
