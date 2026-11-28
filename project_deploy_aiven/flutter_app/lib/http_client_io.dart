import 'package:http/http.dart' as http;

http.Client createHttpClient() => http.Client();

void attachSessionCookie(http.Request request, String? cookie) {
  if (cookie != null) request.headers['cookie'] = cookie;
}

String? sessionCookieFromResponse(http.Response response) {
  final setCookie = response.headers['set-cookie'];
  if (setCookie == null) return null;
  final cookie = setCookie.split(';').first.trim();
  return cookie.startsWith('merchbox_session=') ? cookie : null;
}
