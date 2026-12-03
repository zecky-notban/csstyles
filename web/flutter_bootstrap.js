{{flutter_js}}
{{flutter_build_config}}

// Custom bootstrap: we do NOT let Flutter register its deprecated service
// worker (which just unregisters itself). `web/sw.js` is registered from
// index.html instead and provides real offline caching.
_flutter.loader.load();
