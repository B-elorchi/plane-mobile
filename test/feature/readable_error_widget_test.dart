import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plane/widgets/readable_error_widget.dart';

void main() {
  testWidgets('a null field shows a readable message, not the red screen',
      (tester) async {
    final previous = ErrorWidget.builder;
    ReadableErrorWidget.install();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) {
          final Map project = {'is_member': null};
          // Same failure as the Projects tab on current servers.
          final bool member = project['is_member'];
          return Text(member ? 'Member' : 'Not a Member');
        }),
      ),
    ));
    final error = tester.takeException();
    expect(error.toString(), contains("type 'Null' is not a subtype"));
    await tester.pump();
    expect(find.text('Could not show this'), findsOneWidget);
    expect(find.textContaining('Some data from the server is missing'),
        findsOneWidget);
    ErrorWidget.builder = previous;
  });

  test('type errors are described in plain words', () {
    expect(ReadableErrorWidget.describe(TypeError()),
        'This part of the screen could not be shown.');
    expect(
        ReadableErrorWidget.describe(Exception(
            "type 'String' is not a subtype of type 'int' of 'index'")),
        contains('unexpected format'));
  });
}
