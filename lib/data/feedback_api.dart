import 'dart:convert';

import 'package:http/http.dart' as http;

const String feedbackApiBase = 'https://portfolio-backend-pi-nine.vercel.app';
const String feedbackApplication = 'NES300';

/// Sends user feedback to the shared portfolio feedback endpoint.
///
/// The endpoint expects a temporary cookie from `/set-cookie`, which is then
/// forwarded to `/feedback/submit` along with the application, message, and
/// username.
Future<void> submitFeedback({
  required String username,
  required String message,
}) async {
  final cookieResponse = await http
      .get(Uri.parse('$feedbackApiBase/set-cookie'))
      .timeout(const Duration(seconds: 15));
  if (cookieResponse.statusCode < 200 || cookieResponse.statusCode >= 300) {
    throw Exception('Cookie request failed (${cookieResponse.statusCode})');
  }

  final cookieBody = jsonDecode(cookieResponse.body);
  if (cookieBody is! Map<String, dynamic>) {
    throw Exception('Unexpected cookie response');
  }
  final token = cookieBody['token'];
  if (token is! String || token.isEmpty) {
    throw Exception('Missing temporary cookie token');
  }

  final response = await http
      .post(
        Uri.parse('$feedbackApiBase/feedback/submit'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': 'temporary=$token',
        },
        body: jsonEncode({
          'application': feedbackApplication,
          'message': message,
          'userId': username,
        }),
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Request failed (${response.statusCode})');
  }
}
