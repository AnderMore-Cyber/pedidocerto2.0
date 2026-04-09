import 'package:flutter/material.dart';

import '../models/gestao_projetos_models.dart';
import 'tap_hierarquia_codigo.dart';

/// Código TAP + nome da entrega referenciada (ex.: `1.2 Nome`), ou null se não achar no plano.
String? legendaDependenciaEntrega(ProjectTree tree, String? depDemandId) {
  if (depDemandId == null || depDemandId.isEmpty) return null;
  for (var ai = 0; ai < tree.areas.length; ai++) {
    final at = tree.areas[ai];
    for (var di = 0; di < at.demands.length; di++) {
      if (at.demands[di].demand.id == depDemandId) {
        final cod = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
        return '$cod ${at.demands[di].demand.nome}';
      }
    }
  }
  return null;
}

/// A etapa depende de uma entrega **ou** alguma entrega/tarefa filha referencia outra entrega.
bool etapaContemPreRequisitoEntrega(ProjectAreaTree at) {
  if ((at.area.dependsOnDemandId ?? '').isNotEmpty) return true;
  return etapaTemFilhoComDependenciaDeEntrega(at);
}

bool etapaTemFilhoComDependenciaDeEntrega(ProjectAreaTree at) {
  for (final dt in at.demands) {
    if ((dt.demand.dependsOnDemandId ?? '').isNotEmpty) return true;
    for (final tk in dt.tasks) {
      if ((tk.dependsOnDemandId ?? '').isNotEmpty) return true;
    }
  }
  return false;
}

bool demandaOuTarefasComDependencia(ProjectDemandTree dt) {
  if ((dt.demand.dependsOnDemandId ?? '').isNotEmpty) return true;
  return dt.tasks.any((tk) => (tk.dependsOnDemandId ?? '').isNotEmpty);
}

bool demandaTemTarefaComDependencia(ProjectDemandTree dt) =>
    dt.tasks.any((tk) => (tk.dependsOnDemandId ?? '').isNotEmpty);

/// Quando só as tarefas (não a entrega) referenciam outra entrega.
Widget avisoDemandaIncluiTarefasComPreRequisito(ProjectDemandTree dt, {bool compact = false}) {
  if (!demandaTemTarefaComDependencia(dt)) return const SizedBox.shrink();
  if ((dt.demand.dependsOnDemandId ?? '').isNotEmpty) return const SizedBox.shrink();
  const msg = 'Inclui tarefa(s) que dependem de outra entrega.';
  if (compact) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: _chipDependencia(
        tooltip: msg,
        label: 'Tarefas com vínculo',
        icon: Icons.task_alt,
      ),
    );
  }
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.task_alt, size: 14, color: Colors.deepOrange.shade700),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            msg,
            style: TextStyle(
              fontSize: 11,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: Colors.brown.shade800,
            ),
          ),
        ),
      ],
    ),
  );
}

String _encurtarLegenda(String s, {int max = 30}) {
  final t = s.trim();
  if (t.length <= max) return t;
  return '${t.substring(0, max - 1)}…';
}

Widget _chipDependencia({
  required String tooltip,
  required String label,
  IconData icon = Icons.link,
}) {
  return Tooltip(
    message: tooltip,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFB74D).withValues(alpha: 0.9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.deepOrange.shade800),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Colors.brown.shade900,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Versão compacta (Kanban / cartões): chip com tooltip.
Widget preRequisitoEntregaCompacto(
  ProjectTree tree,
  String? depDemandId, {
  String prefixo = 'Após entrega',
}) {
  if (depDemandId == null || depDemandId.isEmpty) return const SizedBox.shrink();
  final leg = legendaDependenciaEntrega(tree, depDemandId);
  final completo = leg != null ? '$prefixo $leg' : 'Pré-requisito: entrega não encontrada neste plano';
  final curto = leg != null ? '$prefixo ${_encurtarLegenda(leg, max: 26)}' : 'Pré-requisito';
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: _chipDependencia(tooltip: completo, label: curto),
  );
}

/// Faixa laranja com ícone: pré-requisito de outra entrega.
Widget preRequisitoEntregaBanner(
  ProjectTree tree,
  String? depDemandId, {
  String prefixo = 'Após entrega',
}) {
  if (depDemandId == null || depDemandId.isEmpty) return const SizedBox.shrink();
  final leg = legendaDependenciaEntrega(tree, depDemandId);
  final texto = leg != null ? '$prefixo $leg' : 'Pré-requisito: entrega não encontrada neste plano';
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFFB74D).withValues(alpha: 0.85)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.link, size: 15, color: Colors.deepOrange.shade800),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w600,
                color: Colors.brown.shade900,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Aviso quando a etapa não depende diretamente, mas contém entregas/tarefas com vínculo.
Widget avisoEtapaComItensDependentes() {
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.account_tree, size: 15, color: Colors.deepOrange.shade700),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Nesta etapa há entrega(s) ou tarefa(s) que dependem de outra entrega.',
            style: TextStyle(
              fontSize: 11,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: Colors.brown.shade800,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget subtituloComDependenciasEtapa(
  ProjectTree tree,
  ProjectAreaTree at, {
  required Widget linhaBase,
  bool compact = false,
}) {
  if (!compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        linhaBase,
        if ((at.area.dependsOnDemandId ?? '').isNotEmpty)
          preRequisitoEntregaBanner(tree, at.area.dependsOnDemandId, prefixo: 'Etapa só após'),
        if (etapaTemFilhoComDependenciaDeEntrega(at)) avisoEtapaComItensDependentes(),
      ],
    );
  }
  final chips = <Widget>[];
  if ((at.area.dependsOnDemandId ?? '').isNotEmpty) {
    final leg = legendaDependenciaEntrega(tree, at.area.dependsOnDemandId);
    final tip = leg != null ? 'Etapa só após $leg' : 'Etapa com pré-requisito não resolvido no plano';
    final lab = leg != null ? 'Etapa após ${_encurtarLegenda(leg, max: 22)}' : 'Etapa: pré-requisito';
    chips.add(_chipDependencia(tooltip: tip, label: lab, icon: Icons.flag_outlined));
  }
  if (etapaTemFilhoComDependenciaDeEntrega(at)) {
    chips.add(
      _chipDependencia(
        tooltip: 'Nesta etapa há entrega(s) ou tarefa(s) que dependem de outra entrega.',
        label: 'Vínculos no plano',
        icon: Icons.account_tree,
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      linhaBase,
      if (chips.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(spacing: 6, runSpacing: 6, children: chips),
        ),
    ],
  );
}
