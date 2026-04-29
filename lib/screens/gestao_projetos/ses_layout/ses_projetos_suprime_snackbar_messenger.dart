import 'package:flutter/material.dart';

/// Devolve um controller compatível com [ScaffoldMessenger.showSnackBar] sem
/// enfileirar nada no messenger (evita flicker e animações).
class _SnackBarSesProjetosSuprimidoController
    implements ScaffoldFeatureController<SnackBar, SnackBarClosedReason> {
  @override
  Future<SnackBarClosedReason> get closed =>
      Future.value(SnackBarClosedReason.remove);

  @override
  VoidCallback get close => () {};

  @override
  StateSetter? get setState => null;
}

/// ScaffoldMessenger próprio ao SES Projetos: **não exibe** barras inferiores (SnackBar),
/// incluindo as com ação («Abrir plano», etc.).
///
/// Envolver o shell e rotas lançadas em pilha (**ex.** [ProjetoWorkspaceScreen]) porque
/// o messenger mais próximo ganha precedência sobre o do app.
class SesProjetosSuprimeSnackbarsMessenger extends ScaffoldMessenger {
  const SesProjetosSuprimeSnackbarsMessenger({
    super.key,
    required super.child,
  });

  @override
  ScaffoldMessengerState createState() =>
      _SesProjetosSuprimeSnackbarsMessengerState();
}

class _SesProjetosSuprimeSnackbarsMessengerState
    extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    // Descarta o pedido: sem super.showSnackBar, sem setState no Scaffold, sem flicker.
    return _SnackBarSesProjetosSuprimidoController();
  }
}
