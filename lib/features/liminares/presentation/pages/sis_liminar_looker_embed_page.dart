import 'package:flutter/material.dart';

import '../../data/sis_liminar_looker_embed_repository.dart';
import '../sis_liminar_theme.dart';
import 'sis_liminar_looker_embed_impl_stub.dart'
    if (dart.library.html) 'sis_liminar_looker_embed_impl_web.dart'
    as looker_embed_impl;

/// Painel Looker Studio incorporado no SisLiminar.
///
/// Na **web** usa iframe (`HtmlElementView`). Em **mobile/desktop** usa `webview_flutter`.
///
/// A URL vem do Supabase (`sis_liminar_embed_settings`) ou de `--dart-define=SIS_LIMINAR_LOOKER_EMBED`.
class SisLiminarLookerEmbedPage extends StatefulWidget {
  const SisLiminarLookerEmbedPage({super.key});

  @override
  State<SisLiminarLookerEmbedPage> createState() =>
      _SisLiminarLookerEmbedPageState();
}

class _SisLiminarLookerEmbedPageState extends State<SisLiminarLookerEmbedPage> {
  Future<Uri?>? _future;

  @override
  void initState() {
    super.initState();
    _future = SisLiminarLookerEmbedRepository.instance.resolveEmbedUri();
  }

  void _retry() {
    setState(() {
      SisLiminarLookerEmbedRepository.instance.invalidateCache();
      _future = SisLiminarLookerEmbedRepository.instance.resolveEmbedUri(
        forceRefresh: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: FutureBuilder<Uri?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final uri = snapshot.data;
          if (uri == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Não foi possível carregar o painel.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _retry,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            );
          }
          return looker_embed_impl.sisLiminarLookerEmbedBody(uri);
        },
      ),
    );
  }
}
