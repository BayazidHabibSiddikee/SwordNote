{{flutter_js}}
{{flutter_build_config}}

// Bundle the renderer with SwordNote, rather than relying on a CDN.
// Resolve against the app base so installs under subpaths work too.
_flutter.loader.load({
  config: { canvasKitBaseUrl: new URL("canvaskit/", document.baseURI).href },
});
