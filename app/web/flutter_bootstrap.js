{{flutter_js}}
{{flutter_build_config}}

// Older offline builds may still be controlled by Flutter's retired service
// worker. Version the entry point so the new app is fetched on this first load.
const scope = new URL('./', document.baseURI);
const appVersion = {{flutter_service_worker_version}};
for (const build of _flutter.buildConfig.builds) {
  if (build.mainJsPath) build.mainJsPath += '?v=' + encodeURIComponent(appVersion);
}
(async () => {
  if ('serviceWorker' in navigator) {
    try {
      const registration = await navigator.serviceWorker.getRegistration(scope.href);
      const worker = registration?.active || registration?.waiting;
      if (registration?.scope === scope.href && worker &&
          new URL(worker.scriptURL).pathname === new URL('flutter_service_worker.js', scope).pathname) {
        await registration.unregister();
      }
    } catch (_) { /* Offline startup can proceed without worker cleanup. */ }
  }
  _flutter.loader.load();
})();
