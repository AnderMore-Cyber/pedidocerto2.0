import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// URL e chave anônima do projeto (mesma do main.dart) para chamar a Edge Function.
const _apiBaseUrl = 'https://bwdyzdhguwknbcagdado.supabase.co';
const _anonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ3ZHl6ZGhndXdrbmJjYWdkYWRvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzIxMjc4MTIsImV4cCI6MjA4NzcwMzgxMn0.K8r2jN4b9AH6fev9zUfQ5yJa7hb42MvepC78dPAkXtw';

/// Tela na área admin para visualizar a API de usuários (leitura), com orientação de uso e teste.
class ApiUsuariosScreen extends StatefulWidget {
  const ApiUsuariosScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<ApiUsuariosScreen> createState() => _ApiUsuariosScreenState();
}

class _ApiUsuariosScreenState extends State<ApiUsuariosScreen> {
  final _apiKeyController = TextEditingController();
  final _limitController = TextEditingController(text: '5');
  final _perfilController = TextEditingController();
  bool _chamando = false;
  String? _resultado;
  bool _resultadoErro = false;

  @override
  void dispose() {
    _apiKeyController.dispose();
    _limitController.dispose();
    _perfilController.dispose();
    super.dispose();
  }

  Future<void> _chamarApi() async {
    final apiKey = _apiKeyController.text.trim();
    if (apiKey.isEmpty) {
      setState(() {
        _resultado = 'Informe a API Key (a mesma configurada em API_LEITURA_USUARIOS_KEY no Supabase).';
        _resultadoErro = true;
      });
      return;
    }

    setState(() {
      _chamando = true;
      _resultado = null;
    });

    try {
      final query = <String, String>{};
      final limit = _limitController.text.trim();
      final perfil = _perfilController.text.trim();
      if (limit.isNotEmpty) query['limit'] = limit;
      if (perfil.isNotEmpty) query['perfil_sistema'] = perfil;
      final uri = Uri.parse('$_apiBaseUrl/functions/v1/usuarios-api').replace(queryParameters: query.isNotEmpty ? query : null);

      final res = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $_anonKey',
          'x-api-key': apiKey,
        },
      );

      final body = res.body;
      Object data;
      try {
        data = jsonDecode(body) as Object;
      } catch (_) {
        data = body;
      }

      if (!mounted) return;
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final total = data is Map ? (data['total'] ?? (data['usuarios'] as List?)?.length) : null;
        setState(() {
          _resultado = 'HTTP ${res.statusCode}\nTotal: $total usuário(s)\n\n${const JsonEncoder.withIndent('  ').convert(data is Map ? data : {'body': body})}';
          _resultadoErro = false;
        });
      } else {
        String extra = '';
        if (res.statusCode == 401) {
          final msg = (data is Map ? data['message']?.toString() : null) ?? '';
          if (msg.toLowerCase().contains('authorization')) {
            extra = '\n\nConfira se a função foi deployada e se o secret API_LEITURA_USUARIOS_KEY está configurado no Supabase.';
          } else {
            extra = '\n\nUse a mesma chave definida em: supabase secrets set API_LEITURA_USUARIOS_KEY=sua_chave';
          }
        }
        setState(() {
          _resultado = 'HTTP ${res.statusCode}\n${const JsonEncoder.withIndent('  ').convert(data is Map ? data : {'body': body})}$extra';
          _resultadoErro = true;
        });
      }
    } catch (e, st) {
      if (!mounted) return;
      setState(() {
        _resultado = 'Erro: $e\n\n$st';
        _resultadoErro = true;
      });
    } finally {
      if (mounted) setState(() => _chamando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedContent(
      maxWidth: 720,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.onBack != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextButton.icon(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Voltar'),
                ),
              ),
            Text(
              'API de usuários (leitura)',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: PedidoCertoTheme.primaryBlue,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Outro sistema pode consumir os dados da tabela de usuários em somente leitura. '
              'Configure a chave no Supabase e envie os dois headers na requisição.',
            ),
            const SizedBox(height: 24),

            // Como usar
            Card(
              margin: EdgeInsets.zero,
              child: ExpansionTile(
                initiallyExpanded: true,
                title: const Text('Como usar', style: TextStyle(fontWeight: FontWeight.w600)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('1. No Supabase (uma vez):', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        SelectableText(
                          'supabase secrets set API_LEITURA_USUARIOS_KEY=sua_chave_secreta\nsupabase functions deploy usuarios-api',
                          style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.grey.shade800),
                        ),
                        const SizedBox(height: 12),
                        const Text('2. Endpoint:', style: TextStyle(fontWeight: FontWeight.w600)),
                        SelectableText(
                          'GET $_apiBaseUrl/functions/v1/usuarios-api',
                          style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.grey.shade800),
                        ),
                        const SizedBox(height: 12),
                        const Text('3. Headers obrigatórios:', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SelectableText(
                          '• Authorization: Bearer <chave_anon_do_projeto> (Settings → API no Dashboard)\n'
                          '• x-api-key: <sua_chave_secreta> (a mesma do secret API_LEITURA_USUARIOS_KEY)',
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        const Text('4. Parâmetros opcionais (query):', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SelectableText(
                          '• limit — máximo de registros (ex: 100)\n'
                          '• perfil_sistema — usuario | administrador | pendente_aprovacao\n'
                          '• offset — para paginação',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Testar agora
            Text('Testar agora', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API Key (x-api-key)',
                hintText: 'Chave configurada em API_LEITURA_USUARIOS_KEY',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _limitController,
                    decoration: const InputDecoration(
                      labelText: 'Limit (opcional)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _perfilController,
                    decoration: const InputDecoration(
                      labelText: 'Perfil (opcional)',
                      hintText: 'usuario | administrador | pendente_aprovacao',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _chamando ? null : _chamarApi,
              icon: _chamando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow),
              label: Text(_chamando ? 'Chamando...' : 'Chamar API'),
            ),
            if (_resultado != null) ...[
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _resultadoErro ? Colors.red.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _resultadoErro ? Colors.red.shade200 : Colors.green.shade200),
                ),
                child: SelectableText(
                  _resultado!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: _resultadoErro ? Colors.red.shade900 : Colors.green.shade900,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
