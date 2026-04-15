import 'package:flutter/material.dart';

/// Navigator raiz do app — permite [showDialog] após o cadastro, quando o Auth já desmontou a tela de registro.
final GlobalKey<NavigatorState> pedidoCertoNavigatorKey =
    GlobalKey<NavigatorState>();
