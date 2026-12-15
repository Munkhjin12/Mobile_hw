// recovery_location_web.dart — веб дээр хаягийн мөрөөс нууц кодыг арилгана.
import 'dart:ui_web' as ui_web;

void clearRecoveryLocation() {
  const ui_web.BrowserPlatformLocation().replaceState(null, '', '/recover');
}
