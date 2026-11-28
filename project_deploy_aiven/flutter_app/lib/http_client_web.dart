import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

http.Client createHttpClient() {
  final client = BrowserClient();
  client.withCredentials = true;
  return client;
}

void attachSessionCookie(http.Request request, String? cookie) {}

String? sessionCookieFromResponse(http.Response response) => null;
