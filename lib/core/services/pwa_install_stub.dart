String get pwaInstallState => 'manual';

Future<String> promptPwaInstall() async => 'unavailable';

void Function() listenForPwaInstallChanges(void Function() onChange) => () {};
