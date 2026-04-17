import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../sis_liminar_theme.dart';
import 'sis_liminar_insumo_padronizacao_page.dart';
import 'sis_liminar_setores_page.dart';

/// Preferências locais do módulo + referência aos usuários do sistema (Macro Sigma-H).
class SisLiminarConfiguracoesPage extends StatefulWidget {
  const SisLiminarConfiguracoesPage({super.key, this.repo});

  final LiminaresRepository? repo;

  @override
  State<SisLiminarConfiguracoesPage> createState() =>
      _SisLiminarConfiguracoesPageState();
}

class _SisLiminarConfiguracoesPageState extends State<SisLiminarConfiguracoesPage> {
  String _antec = '24';
  bool e = true, u = true, el = true;
  bool just = true;
  bool logAlt = true, maskCpf = true, logExp = true, restr = true, rbac = false;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth > 900;
              final cardSetores = widget.repo == null
                  ? const SizedBox.shrink()
                  : _card(
                      'Setores das pastas (SAF, ATCRUE, HOME CARE, CRIDAC, NAJ)',
                      Icons.apartment_outlined,
                      [
                        const Text(
                          'Setores responsáveis por cada pasta de assessoramento (1–5), '
                          'com nome/e-mail/ID do assessor para andamento e exibição no painel.',
                          style: TextStyle(height: 1.35),
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.edit_note_outlined),
                          title: const Text('Gerenciar setores e assessores'),
                          subtitle: const Text(
                            'Pastas, descrição, competências e assessor da pasta',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (ctx) => SisLiminarSetoresPage(
                                  repo: widget.repo!,
                                ),
                              ),
                            );
                          },
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.inventory_2_outlined, color: Colors.brown.shade700),
                          title: const Text('Padronizar insumos (manual)'),
                          subtitle: const Text(
                            'Corrigir texto em todas as liminares e unificar duplicatas (ex.: grafia)',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (ctx) => SisLiminarInsumoPadronizacaoPage(
                                  repo: widget.repo!,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
              final cardAlertas = _card(
                  'Configuração de alertas',
                  Icons.notifications_outlined,
                  [
                    const Text('Antecedência para alerta'),
                    DropdownButton<String>(
                      value: _antec,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: '24', child: Text('24 horas')),
                        DropdownMenuItem(value: '48', child: Text('48 horas')),
                        DropdownMenuItem(value: '72', child: Text('72 horas')),
                      ],
                      onChanged: (v) => setState(() => _antec = v ?? '24'),
                    ),
                    const SizedBox(height: 8),
                    const Text('Horários de verificação'),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                            label: const Text('08:00'),
                            selected: true,
                            onSelected: (_) {}),
                        FilterChip(
                            label: const Text('12:00'),
                            selected: true,
                            onSelected: (_) {}),
                        FilterChip(
                            label: const Text('16:00'),
                            selected: true,
                            onSelected: (_) {}),
                        FilterChip(
                            label: const Text('18:00'),
                            selected: true,
                            onSelected: (_) {}),
                      ],
                    ),
                    const Text('Canais'),
                    CheckboxListTile(
                        value: false,
                        onChanged: (_) {},
                        title: const Text('E-mail')),
                    CheckboxListTile(
                        value: false,
                        onChanged: (_) {},
                        title: const Text('Push')),
                    CheckboxListTile(
                        value: true,
                        onChanged: (_) {},
                        title: const Text('In-app (sistema)')),
                  ],
                );
              final cardPrazos = _card(
                  'Regras de prazo',
                  Icons.schedule,
                  [
                    _diaRow('Emergência', '1', e, (v) => setState(() => e = v)),
                    _diaRow('Urgência', '3', u, (v) => setState(() => u = v)),
                    _diaRow('Eletivo', '10', el, (v) => setState(() => el = v)),
                    CheckboxListTile(
                      value: just,
                      onChanged: (v) => setState(() => just = v ?? true),
                      title: const Text(
                          'Justificativa obrigatória para alterar prazo'),
                    ),
                  ],
                );
              final cardUsuarios = _card(
                  'Assessores (acesso à Gestão Jurídica)',
                  Icons.people_outline,
                  [
                    const Text(
                      'Só aparecem usuários com cadastro aprovado no Macro Sigma-H e com acesso '
                      'liberado ao módulo Gestão Jurídica (solicitação em Meus dados e análise em '
                      'Aprovações — Gestão Jurídica). Quem ainda não solicitou ou está aguardando '
                      'aprovação não entra na lista de assessores. Base: public.usuarios.',
                      style: TextStyle(height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<List<UsuarioModel>>(
                      future: UsuarioRepository().getUsuarios(),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const SizedBox(
                            height: 120,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snap.hasError) {
                          return Text(
                            'Não foi possível carregar usuários: ${snap.error}',
                            style: TextStyle(color: Colors.red.shade800),
                          );
                        }
                        final brutos = snap.data ?? [];
                        final list =
                            brutos.where((u) => u.podeSerAssessorLiminares).toList();
                        list.sort((a, b) => a.nome.compareTo(b.nome));
                        if (list.isEmpty) {
                          return Text(
                            brutos.isEmpty
                                ? 'Nenhum usuário retornado. Verifique permissões e a tabela `usuarios`.'
                                : 'Nenhum usuário com acesso à Gestão Jurídica. '
                                    'Colaboradores devem solicitar o módulo em Meus dados; '
                                    'administradores aprovam em Aprovações — Gestão Jurídica.',
                            style: TextStyle(color: Colors.grey.shade700),
                          );
                        }
                        final alturaLista =
                            (MediaQuery.sizeOf(context).height * 0.42)
                                .clamp(200.0, 420.0);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${list.length} com acesso ao módulo jurídico',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: alturaLista,
                              child: Scrollbar(
                                thumbVisibility: true,
                                child: ListView.separated(
                                  itemCount: list.length,
                                  separatorBuilder: (_, __) =>
                                      Divider(height: 1, color: Colors.grey.shade200),
                                  itemBuilder: (context, i) {
                                    final u = list[i];
                                    return ListTile(
                                      dense: true,
                                      leading: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: SisLiminarTheme
                                            .primaryBlue
                                            .withValues(alpha: 0.15),
                                        child: Text(
                                          _iniciais(u.nome),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: SisLiminarTheme.primaryBlue,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        u.nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      subtitle: Text(
                                        [
                                          if (u.email != null &&
                                              u.email!.isNotEmpty)
                                            u.email!,
                                          if (u.cargo != null &&
                                              u.cargo!.isNotEmpty)
                                            u.cargo!,
                                        ].join(' · '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      trailing: Chip(
                                        label: const Text('Jurídico'),
                                        backgroundColor: Colors.green.shade50,
                                        side: BorderSide.none,
                                        labelStyle: TextStyle(
                                          fontSize: 11,
                                          color: Colors.green.shade900,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              final cardSeguranca = _card(
                  'Segurança e auditoria',
                  Icons.shield_outlined,
                  [
                    CheckboxListTile(
                        value: logAlt,
                        onChanged: (v) => setState(() => logAlt = v ?? true),
                        title: const Text('Log de todas as alterações')),
                    CheckboxListTile(
                        value: maskCpf,
                        onChanged: (v) => setState(() => maskCpf = v ?? true),
                        title: const Text('Máscara de CPF em exportações')),
                    CheckboxListTile(
                        value: logExp,
                        onChanged: (v) => setState(() => logExp = v ?? true),
                        title: const Text('Audit log de exportações')),
                    CheckboxListTile(
                        value: restr,
                        onChanged: (v) => setState(() => restr = v ?? true),
                        title: const Text('Restringir exclusão por status')),
                    CheckboxListTile(
                        value: rbac,
                        onChanged: (v) => setState(() => rbac = v ?? false),
                        title: const Text(
                            'RBAC: assessores veem apenas seus processos')),
                  ],
                );
              if (w) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.repo != null) ...[
                      cardSetores,
                      const SizedBox(height: 12),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: cardAlertas),
                        const SizedBox(width: 12),
                        Expanded(child: cardPrazos),
                      ],
                    ),
                    const SizedBox(height: 12),
                    cardUsuarios,
                    const SizedBox(height: 12),
                    cardSeguranca,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.repo != null) ...[
                    cardSetores,
                    const SizedBox(height: 12),
                  ],
                  cardAlertas,
                  const SizedBox(height: 12),
                  cardPrazos,
                  const SizedBox(height: 12),
                  cardUsuarios,
                  const SizedBox(height: 12),
                  cardSeguranca,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: SisLiminarTheme.sidebarBg),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Preferências locais da tela salvas. '
                      'Dados de liminares ficam no Supabase (`liminares`).',
                    ),
                  ),
                );
              },
              child: const Text('Salvar configurações'),
            ),
          ),
        ],
      ),
    );
  }

  String _iniciais(String nome) {
    final p = nome.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }

  Widget _diaRow(String label, String dias, bool on, ValueChanged<bool> ch) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        SizedBox(
          width: 80,
          child: TextFormField(
            initialValue: dias,
            decoration: const InputDecoration(
                isDense: true, border: OutlineInputBorder()),
          ),
        ),
        const Text(' dias úteis'),
      ],
    );
  }

  Widget _card(String title, IconData icon, List<Widget> children) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: SisLiminarTheme.primaryBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                ),
              ],
            ),
            const Divider(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }
}
