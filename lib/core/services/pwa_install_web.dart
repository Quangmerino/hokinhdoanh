import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('hkdInstallState')
external JSFunction? get _readInstallState;

@JS('hkdPromptInstall')
external JSFunction? get _requestInstall;

String get pwaInstallState =>
    (_readInstallState?.callAsFunction(web.window) as JSString?)?.toDart ??
    'manual';

Future<String> promptPwaInstall() async {
  final promise =
      _requestInstall?.callAsFunction(web.window) as JSPromise<JSString>?;
  return promise == null ? 'unavailable' : (await promise.toDart).toDart;
}

void Function() listenForPwaInstallChanges(void Function() onChange) {
  const event = 'hkd-install-change';
  final listener = ((web.Event _) => onChange()).toJS;
  web.window.addEventListener(event, listener);
  return () => web.window.removeEventListener(event, listener);
}
