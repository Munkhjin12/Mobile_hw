import 'dart:ui_web' as ui_web;

void clearRecoveryLocation() {
  const ui_web.BrowserPlatformLocation().replaceState(null, '', '/recover');
}
