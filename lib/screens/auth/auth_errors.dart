/// Mensagem no topo do login após cadastro ou quando o perfil ainda está pendente.
const mensagemCadastroAguardaAdministrador =
    'Solicitação de cadastro foi enviada ao Administrador';

/// Login bloqueado quando o administrador desativou o cadastro em `usuarios.situacao`.
const mensagemAcessoDesativado =
    'Seu acesso ao sistema foi desativado. Entre em contato com o administrador.';

/// Converte mensagens de erro do Supabase para texto amigável em português.
String mensagemErroAuthAmigavel(String mensagem) {
  var raw = mensagem.trim();
  if (raw.startsWith('Exception:')) {
    raw = raw.substring('Exception:'.length).trim();
  }
  if (raw.startsWith('PostgrestException')) {
    final msgMatch = RegExp(r'message:\s*([^,)]+)').firstMatch(raw);
    if (msgMatch != null) {
      raw = msgMatch.group(1)?.trim().replaceAll('"', '') ?? raw;
    }
  }
  final m = raw.toLowerCase();
  if (m.contains('email rate limit') ||
      m.contains('rate limit exceeded') ||
      m.contains('over_email_send_rate_limit') ||
      m.contains('over_request_rate_limit') ||
      m.contains('too many requests')) {
    return 'Limite de tentativas atingido: o Supabase bloqueia temporariamente '
        'após muitos logins falhos ou vários e-mails de recuperação. '
        'Aguarde alguns minutos. No painel: Authentication → Rate Limits '
        '(em desenvolvimento dá para afrouxar).';
  }
  // GoTrue costuma retornar "Invalid login credentials" (evite mapear só "invalid email",
  // pois outras mensagens de validação de e-mail seriam confundidas com senha errada).
  if (m.contains('invalid login') ||
      m.contains('invalid email or password') ||
      m.contains('invalid credentials') ||
      m.contains('wrong password')) {
    return 'E-mail ou senha inválidos. Verifique e tente novamente.';
  }
  if (m.contains('auth session missing')) {
    return 'O link de recuperação não gerou uma sessão válida (expirou ou o app não leu o link). '
        'Solicite outro e-mail em "Esqueci minha senha" e abra o link logo em seguida neste navegador.';
  }
  if (m.contains('email not confirmed') || m.contains('not confirmed')) {
    return 'Confirme seu e-mail antes de entrar. Verifique sua caixa de entrada e o spam.';
  }
  if (m.contains('already registered') || m.contains('already exists')) {
    return 'Este e-mail já está cadastrado. Faça login ou use "Esqueci minha senha".';
  }
  if (m.contains('password')) {
    return 'A senha deve ter no mínimo 6 caracteres.';
  }
  if (m.contains('já existe um usuário cadastrado') ||
      m.contains('ja existe um usuario cadastrado')) {
    if (m.contains('e-mail') ||
        m.contains('email') ||
        m.contains('este e-mail')) {
      return 'Já existe uma conta com este e-mail. Faça login ou use «Esqueci minha senha».';
    }
    return 'Já existe um usuário cadastrado com estes dados. Verifique matrícula e e-mail ou fale com o suporte.';
  }
  return raw;
}
