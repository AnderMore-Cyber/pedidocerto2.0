// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../sis_liminar_theme.dart';

/// Web: iframe nativo — evita `webview_flutter`, onde `setJavaScriptMode` não está implementado.
Widget sisLiminarLookerEmbedBody(Uri uri) {
  return _LookerIframeBody(uri: uri);
}

class _LookerIframeBody extends StatefulWidget {
  const _LookerIframeBody({required this.uri});

  final Uri uri;

  @override
  State<_LookerIframeBody> createState() => _LookerIframeBodyState();
}

class _LookerIframeBodyState extends State<_LookerIframeBody> {
  late final String _viewType;
  static int _seq = 0;

  @override
  void initState() {
    super.initState();
    _viewType = 'sis-liminar-looker-${_seq++}';
    final src = widget.uri.toString();
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = src
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allowFullscreen = true;
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
