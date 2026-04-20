import 'package:supabase_flutter/supabase_flutter.dart';

/// Mensagens legíveis para exceções do módulo Gestão de Projetos (PostgREST / triggers Postgres).
String mensagemUsuarioGestaoProjetos(Object e) {
  if (e is PostgrestException) {
    final m = e.message;
    if (m.contains('existem tarefas fora do novo período da demanda')) {
      return 'Não foi possível salvar o período desta entrega: existe pelo menos uma '
          'tarefa com início ou fim fora do novo intervalo de datas. '
          'Ajuste primeiro as datas das tarefas no plano para ficarem dentro do período '
          'da entrega (ou amplie o período da entrega para cobrir todas as tarefas).';
    }
    if (m.contains('existem demandas fora do novo período da área')) {
      return 'Não foi possível salvar o período desta etapa: existe pelo menos uma entrega '
          'com datas fora do novo intervalo. Ajuste as datas das entregas desta etapa e tente novamente.';
    }
    if (m.contains('project_demands: período fora da área')) {
      return 'O período desta entrega precisa estar contido no período da etapa. '
          'Ajuste as datas da etapa ou da entrega.';
    }
    if (m.contains('tasks: período fora da demanda')) {
      return 'As datas da tarefa precisam ficar dentro do período da entrega. '
          'Ajuste a tarefa ou amplie o período da entrega.';
    }
    if (m.contains('projects: ajuste ou remova áreas')) {
      return 'O novo período do projeto conflita com datas de etapas. '
          'Ajuste ou remova etapas que fiquem fora do intervalo do projeto.';
    }
    if (m.trim().isNotEmpty) {
      return m;
    }
    return 'Erro ao comunicar com o servidor (código ${e.code ?? '—'}).';
  }
  return e.toString();
}
