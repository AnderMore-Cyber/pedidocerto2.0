import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../sis_liminar_theme.dart';

/// Mobile / desktop: `webview_flutter` (não usar na web — APIs como [WebViewController.setJavaScriptMode] não existem).
Widget sisLiminarLookerEmbedBody(Uri uri) {
  return _LookerWebViewBody(uri: uri);
}

class _LookerWebViewBody extends StatefulWidget {
  const _LookerWebViewBody({required this.uri});

  final Uri uri;

  @override
  State<_LookerWebViewBody> createState() => _LookerWebViewBodyState();
}

class _LookerWebViewBodyState extends State<_LookerWebViewBody> {
  late final WebViewController _controller;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(SisLiminarTheme.pageBg)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(widget.uri);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (_loading)
          const Center(
            child: CircularProgressIndicator(),
          ),
      ],
    );
  }
}
