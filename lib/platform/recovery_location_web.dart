// recovery_location_web.dart — веб дээр хаягийн мөрөөс нууц кодыг арилгана.
import 'dart:ui_web' as ui_web;

void clearRecoveryLocation() {
  const location = ui_web.BrowserPlatformLocation();
  // Flutter хөтчийн түүхэнд өөрийн төлвөө хадгалдаг тул түүнийг хэвээр үлдээнэ.
  location.replaceState(location.state, '', '/recover');
}
