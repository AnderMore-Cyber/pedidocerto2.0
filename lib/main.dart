import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_public.dart';
import 'services/offline/connectivity_listenable.dart';
import 'widgets/offline_system_banner.dart';
import 'url_strategy_stub.dart' if (dart.library.html) 'url_strategy_web.dart'
    as url_strategy;
import 'modules/permissoes/services/permissao_service.dart';
import 'modules/usuarios/models/usuario_model.dart';
import 'modules/usuarios/repositories/usuario_repository.dart';
import 'screens/auth/auth_errors.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/nova_senha_screen.dart';
import 'screens/auth/recuperar_senha_identidade_screen.dart';
import 'screens/configuracoes/configuracoes_screen.dart';
import 'screens/profile/atualizar_dados_screen.dart';
import 'screens/organograma/organograma_screen.dart';
import 'screens/fluxos/fluxo_isometrico_inicio_screen.dart';
import 'screens/unidades/unidades_hospitalares_screen.dart';
import 'screens/portal/portal_modulos_screen.dart';
import 'services/background_preference_service.dart';
import 'services/web_push_logout_cleanup.dart';
import 'theme/pedido_certo_theme.dart';
import 'widgets/constrained_content.dart';
import 'widgets/aprovar_usuario_cadastro_dialog.dart';
import 'widgets/app_update_floating_prompt.dart';
import 'widgets/sistema_aviso_global_layer.dart';
import 'app_navigator.dart';
import 'webview_platform_register_stub.dart'
    if (dart.library.html) 'webview_platform_register_web.dart'
    as webview_platform_register;

/// True quando o usuário entrou pelo link "Redefinir senha" do e-mail (web).
bool _pendingPasswordRecovery = false;
bool get pendingPasswordRecovery => _pendingPasswordRecovery;
void clearPendingPasswordRecovery() {
  _pendingPasswordRecovery = false;
}

/// Inicialização assíncrona do app. Primeiro pinta splash (web não fica em branco
/// esperando o Supabase), depois inicializa cliente e monta [PedidoCertoApp].
Future<void> runPedidoCerto() async {
  WidgetsFlutterBinding.ensureInitialized();
  webview_platform_register.registerWebViewPlatformIfWeb();
  ensurePedidoCertoConnectivityHooked();
  url_strategy.configureUrlStrategy();

  // Detectar link de redefinição de senha (antes do Supabase processar a URL)
  if (kIsWeb) {
    final uri = Uri.base;
    if (uri.fragment.contains('type=recovery') ||
        uri.queryParameters['type'] == 'recovery') {
      _pendingPasswordRecovery = true;
    }
  }

  runApp(const _SplashConexaoInicial());

  try {
    await Supabase.initialize(
      url: kSupabaseUrl,
      anonKey:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ3ZHl6ZGhndXdrbmJjYWdkYWRvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzIxMjc4MTIsImV4cCI6MjA4NzcwMzgxMn0.K8r2jN4b9AH6fev9zUfQ5yJa7hb42MvepC78dPAkXtw',
      authOptions: const FlutterAuthClientOptions(
        // O link do e-mail de recuperação vem com tokens no fragmento (#access_token=…&type=recovery).
        // Com PKCE o SDK só trata callbacks com ?code= na query, então a sessão de recovery nunca
        // é aplicada e "Redefinir senha" falha com "Auth session missing!". Implicit alinha com esse link.
        authFlowType: AuthFlowType.implicit,
      ),
    );
    // Projeto não usa Postgres Changes / broadcast; manter WebSocket fechado reduz carga no Realtime.
    await Supabase.instance.client.realtime.disconnect();
  } catch (e, stack) {
    runApp(_ErroInicializacaoApp(erro: e, stack: stack));
    return;
  }

  if (kIsWeb) {
    unawaited((() async {
      try {
        await http.get(Uri.parse(kSupabaseAuthHealthUrl));
      } catch (_) {}
    })());
  }

  runApp(const PedidoCertoApp());
}

void main() async {
  await runPedidoCerto();
}

/// Exibido enquanto aguardamos [Supabase.initialize] — primeiro frame rápido na web.
class _SplashConexaoInicial extends StatelessWidget {
  const _SplashConexaoInicial();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: PedidoCertoTheme.theme,
      home: Scaffold(
        backgroundColor: PedidoCertoTheme.brandNavy,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  PedidoCertoTheme.logoAsset,
                  height: 56,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 56),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Macro Sigma-H',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Conectando aos serviços…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.8,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mostra o erro na tela quando a inicialização (ex.: Supabase) falha.
class _ErroInicializacaoApp extends StatelessWidget {
  const _ErroInicializacaoApp({required this.erro, this.stack});

  final Object erro;
  final StackTrace? stack;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Erro ao iniciar o app',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text(erro.toString()),
                  if (stack != null) ...[
                    const SizedBox(height: 16),
                    Text(stack.toString(),
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PedidoCertoApp extends StatelessWidget {
  const PedidoCertoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: pedidoCertoNavigatorKey,
      title: 'Macro Sigma-H',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const OfflineSystemBanner(),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  child ?? const SizedBox.shrink(),
                  const AppUpdateFloatingPrompt(),
                  const SistemaAvisoGlobalLayer(),
                ],
              ),
            ),
          ],
        );
      },
      theme: PedidoCertoTheme.theme,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [
        Locale('pt', 'BR'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthWrapper(),
    );
  }
}

/// Exibe Login ou Criar conta; após login redireciona para atualizar dados.
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _showRegister = false;
  bool _showRecuperarSenhaIdentidade = false;

  /// Enquanto `true`, não monta o painel logado (evita flash de «Meu perfil» no pós-cadastro).
  bool _suprimePerfilDurantePosCadastro = false;

  /// Aviso na tela de login (ex.: cadastro enviado, aguardando aprovação).
  String? _mensagemAvisoLogin;
  LoginAvisoTopoTipo? _loginAvisoTipo;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _goToLoggedIn() {
    setState(() {});
  }

  /// Encerra sessão Supabase e reconstrói a árvore (volta ao login).
  void _sair() {
    PermissaoService.limparCache();
    limparInscricoesPushWebAntesDoLogout().whenComplete(() {
      Supabase.instance.client.auth.signOut().whenComplete(() {
        if (mounted) {
          setState(() {
            _suprimePerfilDurantePosCadastro = false;
            _mensagemAvisoLogin = null;
            _loginAvisoTipo = null;
          });
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null && pendingPasswordRecovery) {
      return NovaSenhaScreen(
        onSucesso: () {
          clearPendingPasswordRecovery();
          setState(() {});
        },
      );
    }
    if (session != null && _suprimePerfilDurantePosCadastro) {
      return const ColoredBox(color: Colors.black);
    }
    if (session != null) {
      return LoggedInWrapper(
        onSair: _sair,
        onContaPendenteDeAprovacao: () {
          if (!mounted) return;
          setState(() {
            _showRegister = false;
            _mensagemAvisoLogin = mensagemCadastroAguardaAdministrador;
            _loginAvisoTipo = LoginAvisoTopoTipo.sucesso;
          });
        },
      );
    }
    if (_showRecuperarSenhaIdentidade) {
      return RecuperarSenhaIdentidadeScreen(
        onVoltar: () => setState(() {
          _showRecuperarSenhaIdentidade = false;
        }),
        onLoginSuccess: () {
          setState(() {
            _showRecuperarSenhaIdentidade = false;
            _showRegister = false;
            _mensagemAvisoLogin = null;
            _loginAvisoTipo = null;
          });
        },
      );
    }
    if (_showRegister) {
      return RegisterScreen(
        onNavigateToLogin: () => setState(() {
          _showRegister = false;
          _showRecuperarSenhaIdentidade = false;
          _suprimePerfilDurantePosCadastro = false;
          _mensagemAvisoLogin = null;
          _loginAvisoTipo = null;
        }),
        onCadastroEnviadoIrParaLogin: (cadastroGerouSessao) => setState(() {
          _showRegister = false;
          _suprimePerfilDurantePosCadastro = cadastroGerouSessao;
          _mensagemAvisoLogin = mensagemCadastroAguardaAdministrador;
          _loginAvisoTipo = LoginAvisoTopoTipo.sucesso;
        }),
        onPosCadastroEncerrouSessao: () {
          if (_suprimePerfilDurantePosCadastro) {
            setState(() => _suprimePerfilDurantePosCadastro = false);
          }
        },
        onCadastroFalhouMostrarLogin: (mensagem) => setState(() {
          _showRegister = false;
          _suprimePerfilDurantePosCadastro = false;
          _mensagemAvisoLogin = mensagem;
          _loginAvisoTipo = LoginAvisoTopoTipo.erro;
        }),
      );
    }
    return LoginScreen(
      onNavigateToRegister: () => setState(() {
        _showRegister = true;
        _showRecuperarSenhaIdentidade = false;
        _mensagemAvisoLogin = null;
        _loginAvisoTipo = null;
      }),
      onAbrirRecuperarSenhaIdentidade: () => setState(() {
        _showRecuperarSenhaIdentidade = true;
        _showRegister = false;
        _mensagemAvisoLogin = null;
        _loginAvisoTipo = null;
      }),
      onLoginSuccess: () {
        setState(() {
          _showRegister = false;
          _mensagemAvisoLogin = null;
          _loginAvisoTipo = null;
        });
        _goToLoggedIn();
      },
      avisoTopo: _mensagemAvisoLogin,
      avisoTopoTipo: _loginAvisoTipo,
      onFecharAvisoTopo: () => setState(() {
        _mensagemAvisoLogin = null;
        _loginAvisoTipo = null;
      }),
    );
  }
}

/// Após login: carrega perfil do usuário. Pendente de aprovação só vê "Meus dados"; aprovados acessam o painel.
class LoggedInWrapper extends StatefulWidget {
  const LoggedInWrapper({
    super.key,
    required this.onSair,
    this.onContaPendenteDeAprovacao,
  });

  final VoidCallback onSair;

  /// Chamado antes do signOut quando o perfil em `usuarios` está pendente de aprovação.
  final VoidCallback? onContaPendenteDeAprovacao;

  @override
  State<LoggedInWrapper> createState() => _LoggedInWrapperState();
}

class _LoggedInWrapperState extends State<LoggedInWrapper> {
  UsuarioModel? _usuarioLogado;
  bool _carregandoPerfil = true;

  @override
  void initState() {
    super.initState();
    _carregarPerfil();
  }

  Future<void> _carregarPerfil() async {
    final email = Supabase.instance.client.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() => _carregandoPerfil = false);
      return;
    }
    try {
      final u = await UsuarioRepository().getUsuarioByEmail(email);
      if (u != null && u.isAcessoDesativado) {
        if (mounted) {
          setState(() {
            _carregandoPerfil = false;
          });
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text(mensagemAcessoDesativado)),
          );
        }
        await Supabase.instance.client.auth.signOut();
        return;
      }
      if (u != null && u.isPendenteAprovacao) {
        widget.onContaPendenteDeAprovacao?.call();
        await Supabase.instance.client.auth.signOut();
        return;
      }
      unawaited(PermissaoService.carregarParaUsuario(u));
      if (mounted) {
        setState(() {
          _usuarioLogado = u;
          _carregandoPerfil = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _carregandoPerfil = false);
    }
  }

  bool get _podeAcessarPainel {
    if (_usuarioLogado == null) return false;
    return !_usuarioLogado!.isPendenteAprovacao;
  }

  @override
  Widget build(BuildContext context) {
    if (_carregandoPerfil) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_podeAcessarPainel) {
      return PortalModulosScreen(
        usuarioLogado: _usuarioLogado,
        onSair: widget.onSair,
        onPerfilAtualizado: _carregarPerfil,
      );
    }
    return AtualizarDadosScreen(
      podeAcessarPainel: false,
      iniciarEmModoVisualizacaoPerfil: true,
      onIrParaPainel: () {},
      onSair: widget.onSair,
      onPerfilAtualizado: _carregarPerfil,
    );
  }
}

class TesteUsuariosPage extends StatefulWidget {
  const TesteUsuariosPage({
    super.key,
    this.usuarioLogado,
    this.onAbrirMeusDados,
    this.onSair,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirMeusDados;
  final VoidCallback? onSair;
  final VoidCallback? onPerfilAtualizado;

  @override
  State<TesteUsuariosPage> createState() => _TesteUsuariosPageState();
}

class _TesteUsuariosPageState extends State<TesteUsuariosPage> {
  final _repository = UsuarioRepository();
  List<UsuarioModel> _usuarios = [];
  List<UsuarioModel> _pendentes = [];
  String? _erro;
  bool _carregando = true;
  String? _backgroundPath;

  bool get _ehAdmin => widget.usuarioLogado?.isAdministrador ?? false;

  @override
  void initState() {
    super.initState();
    _carregar();
    _loadBackground();
  }

  Future<void> _loadBackground() async {
    final path = await BackgroundPreferenceService.getBackgroundPath();
    if (mounted) setState(() => _backgroundPath = path);
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final futures = <Future>[_repository.getUsuarios()];
      if (_ehAdmin) futures.add(_repository.getUsuariosPendentes());
      final results = await Future.wait(futures);
      final lista = results[0] as List<UsuarioModel>;
      setState(() {
        _usuarios = lista;
        _pendentes = results.length > 1 ? results[1] as List<UsuarioModel> : [];
        _carregando = false;
      });
    } catch (e, st) {
      setState(() {
        _erro = '$e\n$st';
        _carregando = false;
      });
    }
  }

  Future<void> _aprovar(UsuarioModel u) async {
    if (u.id == null || u.id!.isEmpty) return;
    final modulos = await mostrarDialogAprovarUsuarioCadastroModulos(
      context,
      nomeUsuario: u.nome,
      modulosSolicitados: u.modulosSolicitados,
    );
    if (modulos == null || !mounted) return;
    try {
      await _repository.aprovarCadastroPendenteComModulos(
        u,
        modulosIds: modulos,
      );
      if (mounted) {
        if (modulos.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Cadastro aprovado sem módulos do portal. Pode liberar depois no menu de ações.',
              ),
            ),
          );
        }
        widget.onPerfilAtualizado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao aprovar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Macro Sigma-H'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Configurações',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => ConfiguracoesScreen(
                    isAdmin: _ehAdmin,
                    onBackgroundChanged: _loadBackground,
                  ),
                ),
              );
              _loadBackground();
            },
          ),
          IconButton(
            icon: const Icon(Icons.account_tree),
            tooltip: 'Organograma',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => OrganogramaScreen(
                    usuarioLogado: widget.usuarioLogado,
                    onAbrirMeusDados: widget.onAbrirMeusDados,
                    onSair: widget.onSair,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.hub_outlined),
            tooltip: 'Módulo de fluxos (isométrico)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => FluxoIsometricoInicioScreen(
                    usuarioLogado: widget.usuarioLogado,
                    onAbrirMeusDados: widget.onAbrirMeusDados,
                    onSair: widget.onSair,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.business),
            tooltip: 'Unidades Hospitalares',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => UnidadesHospitalaresScreen(
                    usuarioLogado: widget.usuarioLogado,
                    onAbrirMeusDados: widget.onAbrirMeusDados,
                    onSair: widget.onSair,
                  ),
                ),
              );
            },
          ),
          if (widget.onAbrirMeusDados != null)
            IconButton(
              icon: const Icon(Icons.person),
              tooltip: 'Meus dados',
              onPressed: widget.onAbrirMeusDados,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await limparInscricoesPushWebAntesDoLogout();
              await Supabase.instance.client.auth.signOut();
              if (context.mounted) {
                widget.onSair?.call();
                final state =
                    context.findAncestorStateOfType<_AuthWrapperState>();
                state?.setState(() {});
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          if (_backgroundPath != null && _backgroundPath!.isNotEmpty) ...[
            Positioned.fill(
              child: _backgroundPath!.startsWith('http')
                  ? Image.network(
                      _backgroundPath!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    )
                  : Image.asset(
                      _backgroundPath!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
            ),
            Positioned.fill(
              child: Container(
                color: Theme.of(context)
                    .colorScheme
                    .surface
                    .withValues(alpha: 0.92),
              ),
            ),
          ],
          _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? ConstrainedContent(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline,
                                size: 48, color: Colors.red),
                            const SizedBox(height: 16),
                            Text(
                              'Erro ao conectar',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: SingleChildScrollView(
                                child: SelectableText(
                                  _erro!,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildBodyConteudo(context),
        ],
      ),
    );
  }

  Widget _buildBodyConteudo(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? '';
    final nome = user?.userMetadata?['nome'] as String? ?? email;

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(kContentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra do usuário (estilo sistema profissional)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child: Text(
                        nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                        style: TextStyle(
                          color:
                              Theme.of(context).colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            nome,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (email.isNotEmpty)
                            Text(
                              email,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.outline,
                                  ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Acesso rápido
            Text(
              'Acesso rápido',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 520;
                void abrirOrganograma() {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => OrganogramaScreen(
                        usuarioLogado: widget.usuarioLogado,
                        onAbrirMeusDados: widget.onAbrirMeusDados,
                        onSair: widget.onSair,
                      ),
                    ),
                  );
                }

                void abrirUnidades() {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => UnidadesHospitalaresScreen(
                        usuarioLogado: widget.usuarioLogado,
                        onAbrirMeusDados: widget.onAbrirMeusDados,
                        onSair: widget.onSair,
                      ),
                    ),
                  );
                }

                void abrirFluxos() {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => FluxoIsometricoInicioScreen(
                        usuarioLogado: widget.usuarioLogado,
                        onAbrirMeusDados: widget.onAbrirMeusDados,
                        onSair: widget.onSair,
                      ),
                    ),
                  );
                }

                if (isWide) {
                  return Row(
                    children: [
                      Expanded(
                        child: _CardAcesso(
                          icon: Icons.account_tree,
                          label: 'Organograma',
                          onTap: abrirOrganograma,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CardAcesso(
                          icon: Icons.business,
                          label: 'Unidades Hospitalares',
                          onTap: abrirUnidades,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CardAcesso(
                          icon: Icons.hub_outlined,
                          label: 'Fluxos (isométrico)',
                          onTap: abrirFluxos,
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    _CardAcesso(
                      icon: Icons.account_tree,
                      label: 'Organograma',
                      onTap: abrirOrganograma,
                    ),
                    const SizedBox(height: 12),
                    _CardAcesso(
                      icon: Icons.business,
                      label: 'Unidades Hospitalares',
                      onTap: abrirUnidades,
                    ),
                    const SizedBox(height: 12),
                    _CardAcesso(
                      icon: Icons.hub_outlined,
                      label: 'Fluxos (isométrico)',
                      onTap: abrirFluxos,
                    ),
                  ],
                );
              },
            ),
            if (_ehAdmin && _pendentes.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text(
                'Pendentes de aprovação',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: _pendentes.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final u = _pendentes[i];
                    return ListTile(
                      title: Text(u.nome),
                      subtitle: Text(u.email ?? '—'),
                      trailing: FilledButton.icon(
                        onPressed: () => _aprovar(u),
                        icon: const Icon(Icons.check_circle, size: 18),
                        label: const Text('Aprovar'),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 28),
            Text(
              'Usuários do sistema',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            if (_usuarios.isEmpty && _erro == null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.people_outline,
                          size: 48,
                          color: Theme.of(context).colorScheme.outline),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhum usuário carregado',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _carregar,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Recarregar'),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: _usuarios.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final u = _usuarios[i];
                    final parts = <String>[
                      if (u.email != null && u.email!.isNotEmpty) u.email!,
                      if (u.cargo != null && u.cargo!.isNotEmpty) u.cargo!,
                    ];
                    return ListTile(
                      title: Text(u.nome),
                      subtitle: Text(parts.isEmpty ? '—' : parts.join(' · ')),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardAcesso extends StatelessWidget {
  const _CardAcesso({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Row(
            children: [
              Icon(icon,
                  size: 28, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
              Icon(Icons.arrow_forward_ios,
                  size: 14, color: Theme.of(context).colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}
