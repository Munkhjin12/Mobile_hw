// Локал Supabase дээрх интеграцын тестийн туслахууд. Cloud руу хандахгүй.
import 'dart:io';
import 'dart:math' as math;
import 'package:supabase_flutter/supabase_flutter.dart';

final localKey = Platform.environment['LOCAL_ANON_KEY'] ?? '';

class LocalUser {
  LocalUser(this.db, this.id, this.email, this.password);
  final SupabaseClient db;
  final String id, email, password;
}

SupabaseClient localClient() => SupabaseClient(
  'http://127.0.0.1:54321',
  localKey,
  authOptions: AuthClientOptions(pkceAsyncStorage: MemoryStorage()),
);

/// Түр данс үүсгээд нэвтрүүлнэ. Нууц үг санамсаргүй.
Future<LocalUser> createUser(String name, {bool admin = false}) async {
  final db = localClient();
  final tag =
      '${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(999999)}';
  final email = 'flutter-$tag@example.test', password = 'Shatar-$tag!';
  final result = await db.auth.signUp(
    email: email,
    password: password,
    data: {'username': name},
  );
  final id = result.user!.id;
  if (admin) {
    await psql("update public.profiles set is_admin=true where id='$id'::uuid");
  }
  return LocalUser(db, id, email, password);
}

Future<String> psql(String sql) async {
  final r = await Process.run('docker', [
    ...['exec', 'supabase_db_shatarplus', 'psql', '-U', 'postgres'],
    ...['-X', '-At', '-v', 'ON_ERROR_STOP=1', '-c', sql],
  ]);
  if (r.exitCode != 0) throw StateError('${r.stderr}');
  return (r.stdout as String).trim();
}

/// Тестийн үүсгэсэн данс, өргийг устгана. Бусад локал өгөгдөлд хүрэхгүй.
Future<void> removeUsers(List<LocalUser> users) async {
  for (final u in users) {
    await u.db.dispose();
  }
  final ids = users.map((u) => "'${u.id}'").join(',');
  if (ids.isEmpty) return;
  await psql(
    'delete from public.games where white_id in ($ids) or black_id in ($ids);'
    'update public.payment_requests set reviewer=null where reviewer in ($ids);'
    'delete from auth.users where id in ($ids);',
  );
}

class MemoryStorage implements GotrueAsyncStorage {
  final items = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => items[key];
  @override
  Future<void> setItem({required String key, required String value}) async =>
      items[key] = value;
  @override
  Future<void> removeItem({required String key}) async => items.remove(key);
}
