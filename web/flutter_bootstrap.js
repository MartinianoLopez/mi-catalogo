{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Usa CanvasKit y fuentes de símbolos locales del mismo dominio (nada de CDN externo).
    canvasKitBaseUrl: 'canvaskit',
    fontFallbackBaseUrl: 'fonts_fallback/s/',
  },
});
