(() => {
  let deferredPrompt = null;
  const standalone = window.matchMedia('(display-mode: standalone)');

  const notify = () => window.dispatchEvent(new Event('hkd-install-change'));
  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault();
    deferredPrompt = event;
    notify();
  });
  window.addEventListener('appinstalled', () => {
    deferredPrompt = null;
    notify();
  });
  standalone.addEventListener?.('change', notify);

  window.hkdInstallState = () => {
    if (standalone.matches || navigator.standalone === true) return 'installed';
    return deferredPrompt ? 'ready' : 'manual';
  };

  window.hkdPromptInstall = async () => {
    const prompt = deferredPrompt;
    if (!prompt) return 'unavailable';
    deferredPrompt = null;
    try {
      await prompt.prompt();
      return (await prompt.userChoice).outcome;
    } catch {
      return 'unavailable';
    } finally {
      notify();
    }
  };
})();
