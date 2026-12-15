void Function() listenForSocial(
  String apiOrigin,
  void Function(String) onMessage,
) => () {};
void submitGateway(String url, Map<String, String> fields) =>
    throw UnsupportedError('Hosted POST checkout needs the web app.');
void openSocial(String url) =>
    throw UnsupportedError('Provider sign-in needs the web app.');

void setPageMetadata(Map<String, dynamic> meta, Map<String, dynamic> jsonLd) {}

void configureBrowserRouting() {}
