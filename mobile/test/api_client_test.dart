import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paceify/core/constants/api_constants.dart';
import 'package:paceify/core/network/api_client.dart';

void main() {
  test('the local emulator URL stays the default', () {
    expect(ApiConstants.baseUrl, 'http://10.0.2.2:4000/api');
  });

  test(
      'every request goes to base URL + path, with or without a trailing slash',
      () async {
    for (final base in [
      'https://paceify.example.com/api',
      'https://paceify.example.com/api/',
    ]) {
      final seen = <Uri>[];
      final api = ApiClient(
        baseUrl: base,
        httpClient: MockClient((request) async {
          seen.add(request.url);
          return http.Response('{"success":true}', 200);
        }),
      );
      await api.get('/auth/me');
      await api.get('/tasks', query: {'status': 'pending'});
      await api.patch('/tasks/7/complete');
      expect(
          seen.map((u) => '$u'),
          [
            'https://paceify.example.com/api/auth/me',
            'https://paceify.example.com/api/tasks?status=pending',
            'https://paceify.example.com/api/tasks/7/complete',
          ],
          reason: base);
    }
  });
}
