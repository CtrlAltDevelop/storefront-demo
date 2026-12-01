// This adapter is web-only. Keep browser DOM APIs out of VM widget tests.
// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:convert';

import 'package:flutter_web_plugins/url_strategy.dart' show usePathUrlStrategy;

void Function() listenForSocial(
  String apiOrigin,
  void Function(String) onMessage,
) {
  final subscription = html.window.onMessage.listen((event) {
    if (event.origin == apiOrigin &&
        event.source == socialWindow &&
        event.data is String) {
      onMessage(event.data as String);
    }
  });
  return subscription.cancel;
}

void submitGateway(String url, Map<String, String> fields) {
  final form = html.FormElement()
    ..action = url
    ..method = 'POST'
    ..target = '_blank';
  for (final e in fields.entries) {
    form.append(
      html.InputElement(type: 'hidden')
        ..name = e.key
        ..value = e.value,
    );
  }
  html.document.body!.append(form);
  form.submit();
  form.remove();
}

html.WindowBase? socialWindow;
void openSocial(String url) {
  // A named popup is retained only for the provider round trip. Messages are
  // accepted from that window and the configured backend origin, never providers.
  socialWindow = html.window.open(
    url,
    'the-edit-social',
    'popup,width=650,height=760',
  );
}

/// Apply the package-resolved metadata after loading an editorial page. The
/// backend remains the source of fallback titles, social fields and schema.org.
void setPageMetadata(Map<String, dynamic> meta, Map<String, dynamic> jsonLd) {
  html.document.title = '${meta['title'] ?? 'The Edit'}';
  for (final e in {
    'description': meta['description'],
    'og:title': meta['og_title'],
    'og:description': meta['og_description'],
    'og:image': meta['og_image'],
    'og:url': meta['og_url'],
  }.entries) {
    final property = e.key.startsWith('og:');
    final attr = property ? 'property' : 'name';
    final element =
        html.document.querySelector('meta[$attr="${e.key}"]') ??
        html.MetaElement();
    element.setAttribute(attr, e.key);
    element.setAttribute('content', '${e.value ?? ''}');
    if (element.parent == null) html.document.head?.append(element);
  }
  html.document.getElementById('cms-structured-data')?.remove();
  if (jsonLd.isNotEmpty) {
    final element = html.ScriptElement()
      ..id = 'cms-structured-data'
      ..type = 'application/ld+json'
      ..text = jsonEncode(jsonLd);
    html.document.head?.append(element);
  }
}

void configureBrowserRouting() => usePathUrlStrategy();
