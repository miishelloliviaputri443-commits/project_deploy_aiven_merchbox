String defaultApiBaseUrl() {
  final pageUri = Uri.base;
  return Uri(scheme: pageUri.scheme, host: pageUri.host, port: 3000).toString();
}
