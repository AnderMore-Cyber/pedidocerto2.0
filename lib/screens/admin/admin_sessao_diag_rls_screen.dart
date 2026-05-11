import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Ferramentas na Área de Administradores: explica como o PostgREST/RLS usa o JWT para
/// `is_administrador_global` e mostra dados da própria sessão (somente valores da sessão atual).
///
/// Também permite definir `perfil_sistema = administrador` em `usuarios` por e-mail,
/// quando a sessão for reconhecida como admin no portal (mesma folga dos claims que o hub usa).
class AdminSessaoDiagRlsScreen extends StatefulWidget {
  const AdminSessaoDiagRlsScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<AdminSessaoDiagRlsScreen> createState() =>
      _AdminSessaoDiagRlsScreenState();
}

class _AdminSessaoDiagRlsScreenState extends State<AdminSessaoDiagRlsScreen> {
  final _emailCtr = TextEditingController();
  bool _carregandoDiag = false;
  bool _promovendo = false;
  Object? _jsonDiagRaw;
  String? _erroDiag;

  @override
  void initState() {
    super.initState();
    _emailCtr.text =
        Supabase.instance.client.auth.currentUser?.email?.trim() ?? '';
    _carregarDiag();
  }

  @override
  void dispose() {
    _emailCtr.dispose();
    super.dispose();
  }

  Future<void> _carregarDiag() async {
    setState(() {
      _carregandoDiag = true;
      _erroDiag = null;
    });
    try {
      final r = await Supabase.instance.client
          .rpc('sessao_diag_administrador_global');
      if (mounted) setState(() => _jsonDiagRaw = r);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erroDiag =
              '$e — A migration com a função sessao_diag_administrador_global foi aplicada no projeto? '
              '(veja supabase/migrations/*sessao_diag*.)';
          _jsonDiagRaw = null;
        });
      }
    } finally {
      if (mounted) setState(() => _carregandoDiag = false);
    }
  }

  Future<void> _promover() async {
    final email = _emailCtr.text.trim();
    if (email.length < 5 || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um e-mail válido.')),
      );
      return;
    }
    setState(() => _promovendo = true);
    try {
      final r = await Supabase.instance.client
          .rpc('admin_promover_admin_global_email', params: {'p_email': email});
      if (!mounted) return;
      final map = Map<String, dynamic>.from(r as Map);
      final ok = map['ok'] == true || map['ok'] == 'true';
      final n = map['linhas_atualizadas'];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Perfil «administrador» aplicado (${n ?? '?'} linha(s) em usuarios pelo e-mail).'
                : (map['erro']?.toString() ??
                    'Nenhuma linha atualizada ou sem permissão (veja sessao_eh_admin_hub_portal no diagnóstico).'),
          ),
        ),
      );
      await _carregarDiag();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao promover: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _promovendo = false);
    }
  }

  String _prettyJson() {
    if (_jsonDiagRaw == null) return '—';
    try {
      return const JsonEncoder.withIndent('  ').convert(_jsonDiagRaw);
    } catch (_) {
      return _jsonDiagRaw.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
          tooltip: 'Voltar',
        ),
        title: const Text(
          'Diagnóstico · administrador global (JWT / RLS)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: PedidoCertoTheme.brandNavy,
      ),
      body: ConstrainedContent(
        maxWidth: 720,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline,
                              color: PedidoCertoTheme.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Por que o DELETE pode falhar?',
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'O PostgREST envia seu JWT ao PostgreSQL nas requisições (select/update/delete). '
                        'Políticas de RLS em tabelas como liminares consultam '
                        '`is_administrador_global()`, que só retorna verdadeiro se conseguirmos '
                        'amarrar a sessão atual a uma linha em `public.usuarios` com perfil '
                        '`administrador`, usando principalmente:',
                        style:
                            theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• o mesmo UUID em `usuarios.id` e `auth.uid()` (ou igual ao `sub` do JWT),\n'
                        '• OU o e-mail cadastrado em `usuarios.email` igual a algum e-mail encontrado nos claims do JWT,\n'
                        '• OU a matrícula em `usuarios.matricula` igual à matrícula presente nos metadados do token.',
                        style:
                            theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Se o diagnóstico mostrar «is_administrador_global» true mas a exclusão de liminar '
                        'no app ainda falhar, atualize o banco com a migration que desliga temporariamente a RLS '
                        'dentro da função «liminar_excluir_se_permitido» (arquivo mais recente `liminar_excluir_rpc_bypass_local_rls`). '
                        'Também confira na consola/debug se aparece erro da RPC antes do DELETE REST.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _carregandoDiag ? null : _carregarDiag,
                    icon: _carregandoDiag
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white.withValues(alpha: 0.9)))
                        : const Icon(Icons.refresh, size: 20),
                    label: const Text('Consultar servidor'),
                  ),
                ],
              ),
              if (_erroDiag != null) ...[
                const SizedBox(height: 12),
                Text(_erroDiag!,
                    style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 14),
              Text('Resultado (sessão atual)',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color:
                          PedidoCertoTheme.borderGray.withValues(alpha: 0.6)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(_prettyJson(),
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 12)),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text('Promover usuário por e-mail',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                'Define `perfil_sistema = administrador` em todas as linhas com o e-mail indicado '
                '(só se você tiver permissão de hub: veja sessao_eh_admin_hub_portal no JSON acima).',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtr,
                decoration: const InputDecoration(
                  labelText: 'E-mail (usuarios.email)',
                  border: OutlineInputBorder(),
                  hintText: 'usuario@secretaria.mt.gov.br',
                ),
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _promovendo ? null : _promover,
                icon: _promovendo
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.admin_panel_settings_outlined),
                label:
                    const Text('Salvar como administrador global neste email'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
