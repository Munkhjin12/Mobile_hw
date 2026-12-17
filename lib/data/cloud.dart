// cloud.dart — Supabase холболт ба алдааны тайлбар.
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../mn.dart';

typedef Json = Map<String, dynamic>;
// ───── БЛОК: Supabase-тэй холбогдох ─────
// Хаяг, нийтийн түлхүүрийг config/cloud.json файлаас уншина.
Future<SupabaseClient?> connectCloud({bool detectSessionInUri = true}) async {
  const overrideUrl = String.fromEnvironment('SUPABASE_URL');
  const overrideKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  const offline = bool.fromEnvironment('OFFLINE_ONLY');
  if (offline) return null;
  final bundled =
      jsonDecode(await rootBundle.loadString('config/cloud.json')) as Json;
  final custom = overrideUrl.isNotEmpty || overrideKey.isNotEmpty;
  final url = custom ? overrideUrl : bundled['SUPABASE_URL'] as String;
  final key = custom
      ? overrideKey
      : bundled['SUPABASE_PUBLISHABLE_KEY'] as String;
  if (url.isEmpty || key.isEmpty) return null;
  await Supabase.initialize(
    url: url,
    publishableKey: key,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUri: detectSessionInUri,
      // /recover хуудас: pkce холбоос зөвхөн хүсэлт гаргасан хөтөч дээрээ
      // нээгддэг. Имэйлийн апп өөр хөтөч нээдэг тул implicit хэрэглэнэ.
      authFlowType: detectSessionInUri
          ? AuthFlowType.pkce
          : AuthFlowType.implicit,
    ),
  );
  return Supabase.instance.client;
}

// ───── БЛОК: Нүүдэл шалгах функцийн байршил ─────
// Функцийг өгөгдлийн сантай нэг бүсэд (Токио) ажиллуулбал нүүдэл хурдан хадгална.
const moveRegion = {'forceFunctionRegion': 'ap-northeast-1'};

// ───── БЛОК: Нууц үг сэргээх үеийн алдааны текст ─────
String recoveryRequestError(AuthException e) {
  final status = int.tryParse(e.statusCode ?? '');
  if (status == 429 ||
      e.code == 'over_email_send_rate_limit' ||
      e.code == 'over_request_rate_limit') {
    return Mn.emailRateLimit;
  }
  if (e.code == 'email_address_not_authorized') return Mn.emailSenderRestricted;
  if (e.code == 'email_address_invalid') return Mn.invalidEmail;
  if (e is AuthRetryableFetchException && status == null) {
    return Mn.recoveryNetworkError;
  }
  if (e.message.toLowerCase().contains('sending recovery email')) {
    return Mn.recoveryMailError;
  }
  return status == null
      ? Mn.recoveryRequestFailed
      : '${Mn.recoveryRequestFailed} (HTTP $status)';
}

// ───── БЛОК: Бусад алдааг монгол текст болгох ─────
String message(Object e) {
  if (e is AuthException) {
    return switch (e.code) {
      'email_address_not_authorized' => Mn.emailSenderRestricted,
      'email_not_confirmed' => Mn.emailUnconfirmed,
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => Mn.emailRateLimit,
      'email_address_invalid' || 'validation_failed' => Mn.invalidEmail,
      'user_already_exists' || 'email_exists' => Mn.existingUser,
      'weak_password' => Mn.passwordRule,
      'unexpected_failure' when e.message.toLowerCase().contains('email') =>
        Mn.emailSendFailed,
      _ => Mn.authError,
    };
  }
  if (e is FunctionException) {
    final details = e.details;
    return switch (details is Map ? details['error'] : null) {
      'invalid_position' => Mn.invalidPosition,
      'invalid_line' => Mn.invalidLine,
      'invalid_rating' => Mn.ratingRule,
      'invalid_themes' => Mn.invalidThemes,
      'forbidden' => Mn.forbidden,
      _ => Mn.error,
    };
  }
  if (e is PostgrestException) {
    switch (e.message) {
      case 'no_puzzles':
        return Mn.allSolved;
      case 'puzzle_locked':
        return Mn.puzzleLocked;
      case 'puzzle_missing':
        return Mn.noPuzzle;
      case 'forbidden':
        return Mn.forbidden;
      case 'search_limit':
        return Mn.searchLimit;
      case 'player_missing':
        return Mn.notFound;
      case 'self_request':
        return Mn.selfRequest;
      case 'already_requested':
        return Mn.alreadyRequested;
      case 'already_friends':
        return Mn.alreadyFriends;
      case 'request_missing':
        return Mn.requestMissing;
      case 'request_limit':
        return Mn.requestLimit;
      case 'not_friends':
        return Mn.notFriends;
      case 'in_game':
        return Mn.inGame;
      case 'friend_in_game':
        return Mn.friendInGame;
      case 'challenge_missing':
        return Mn.inviteMissing;
      case 'reference_used':
        return Mn.paymentUsed;
      case 'self_review':
        return Mn.selfReview;
      case 'invalid_reference':
        return Mn.invalidReference;
      case 'admin_account':
        return Mn.adminAccount;
      case 'already_active':
        return Mn.alreadyActive;
      case 'already_reviewed':
        return Mn.checkStatus;
    }
  }
  if (e is FormatException) return Mn.invalidPuzzle;
  return Mn.error;
}

// ───── БЛОК: Туслах функцууд ─────
/// Серверийн жагсаалтыг текстийн жагсаалт болгоно.
List<String> strings(dynamic value) => List<String>.from(value as List);

/// Өдрийн эрхээс нэгийг ашиглана. [kind]: 'puzzle' эсвэл 'analysis'.
Future<Json> quota(SupabaseClient db, String kind) async {
  final rows = await db.rpc('consume_quota', params: {'kind': kind});
  return Json.from(rows.single as Map);
}
