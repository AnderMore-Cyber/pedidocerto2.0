import 'dart:convert';

import 'dart:html' as html;

/// Faz o navegador baixar um arquivo de texto (CSV) com o nome e conteúdo informados.
void downloadCsv(String filename, String content) {
  final bytes = utf8.encode(content);
  final blob = html.Blob([bytes]);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)..setAttribute('download', filename);
  anchor.click();
  html.Url.revokeObjectUrl(url);
}
