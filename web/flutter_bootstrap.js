{{flutter_js}}
{{flutter_build_config}}

// O build de release deve usar --no-web-resources-cdn (ver vercel.json): o CanvasKit
// passa a vir do mesmo domínio do app, evitando tela branca no celular quando o CDN
// gstatic.com está lento, bloqueado ou com falha de rede.
_flutter.loader.load();
