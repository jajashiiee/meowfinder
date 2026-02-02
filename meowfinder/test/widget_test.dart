import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meowfinder/main.dart';

void main() {
  testWidgets('App loads and shows title', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/cats') {
        final body = jsonEncode(
          List.generate(
            40,
            (i) => {
              'id': 'a$i',
              'tags': ['t${i % 3}'],
            },
          ),
        );
        return http.Response(
          body,
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not found', 404);
    });

    await tester.pumpWidget(CatSwiperApp(httpClient: client));
    expect(find.text('MeowFinder'), findsOneWidget);

    // Let the async load complete.
    await tester.pumpAndSettle();

    // Shows swipe hint once loaded.
    expect(find.textContaining('Swipe right to like'), findsOneWidget);
  });
}