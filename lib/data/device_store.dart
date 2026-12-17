// device_store.dart — төхөөрөмж дээр хадгалах тохиргоо ба хичээлийн ахиц.
// Сервер, бүртгэл шаардахгүй тул офлайн ажиллана.
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Аппын хаанаас ч ашиглах нэг хадгалалт. main() дотор load() дуудна.
final deviceStore = DeviceStore();

class DeviceStore extends ChangeNotifier {
  SharedPreferences? _prefs; // null үед зөвхөн санах ойд ажиллана

  // ───── БЛОК: Тоглолтын тохиргоо (анхны утгууд) ─────
  bool _coordinates = true, _legalMoves = true, _autoFlip = false;

  bool get coordinates => _coordinates; // самбарын a–h, 1–8
  bool get legalMoves => _legalMoves; // нүүж болох нүдний тэмдэг
  bool get autoFlip => _autoFlip; // нэг төхөөрөмжийн өрөгт самбар эргүүлэх

  set coordinates(bool v) => _setting('coordinates', _coordinates = v);
  set legalMoves(bool v) => _setting('legal_moves', _legalMoves = v);
  set autoFlip(bool v) => _setting('auto_flip', _autoFlip = v);

  void _setting(String key, bool value) {
    _prefs?.setBool(key, value);
    notifyListeners();
  }

  // ───── БЛОК: Хичээлийн ахиц ─────
  // Түлхүүр нь хичээлийн эхний нүүдлүүд тул жагсаалтын дараалал солигдоход
  // ахиц алдагдахгүй. Утга: {attack: нүүдлийн тоо, attack_done: true, ...}
  Map<String, dynamic> _lessons = {};
  String? lastLesson; // сүүлд үзсэн хичээлийн түлхүүр
  bool lastDefend = false;

  String _mode(bool defend) => defend ? 'defense' : 'attack';

  int lessonIndex(String lesson, bool defend) =>
      _lessons[lesson]?[_mode(defend)] as int? ?? 0;

  bool lessonDone(String lesson, bool defend) =>
      _lessons[lesson]?['${_mode(defend)}_done'] == true;

  void saveLesson(String lesson, bool defend, int index, {bool done = false}) {
    final row = Map<String, dynamic>.from(_lessons[lesson] as Map? ?? {});
    row[_mode(defend)] = done ? 0 : index;
    if (done) row['${_mode(defend)}_done'] = true;
    _lessons[lesson] = row;
    lastLesson = lesson;
    lastDefend = defend;
    _prefs?.setString(
      'lessons',
      jsonEncode({'items': _lessons, 'last': lesson, 'defend': defend}),
    );
    notifyListeners();
  }

  // ───── БЛОК: Апп асахад сэргээх ─────
  Future<void> load() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      _coordinates = prefs.getBool('coordinates') ?? true;
      _legalMoves = prefs.getBool('legal_moves') ?? true;
      _autoFlip = prefs.getBool('auto_flip') ?? false;
      _lessons = {};
      lastLesson = null;
      lastDefend = false;
      final saved = prefs.getString('lessons');
      if (saved != null) {
        final data = jsonDecode(saved) as Map<String, dynamic>;
        _lessons = Map<String, dynamic>.from(data['items'] as Map);
        lastLesson = data['last'] as String?;
        lastDefend = data['defend'] == true;
      }
    } catch (e) {
      // Хадгалалт гэмтсэн бол анхны утгаар үргэлжлүүлнэ.
      debugPrint('DeviceStore: $e');
    }
    notifyListeners();
  }
}
