// Сүлжээгүй дэлгэцийн тест: HTTP хариуг санах ойгоос өгдөг Supabase client.
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shatarplus/data/cloud.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeCloud {
  FakeCloud({this.admin = false, this.premium = false});

  bool admin, premium;
  bool offline = false; // true бол бүх хүсэлт 500 алдаа өгнө
  Completer<void>? hold; // дуустал хүсэлтүүд ачаалж буй төлөвт үлдэнэ
  int solved = 23, total = 105; // бодлогын ахиц
  int? remaining = 3;
  bool allowed = true;
  List<Json> friends = [];
  List<Json> games = [];
  List<Json> players = [];
  String? paymentStatus;
  List<Json> invites = []; // надад ирсэн урилга
  Json challenge = {'status': 'waiting'}; // илгээсэн урилгын төлөв
  Json? live; // явж буй онлайн өрөг
  List<String> liveLine = []; // түүний нүүдлүүд
  Completer<bool>? answer; // нүүдлийн хариу: true бол хадгална
  int? lastMinutes; // урилгад илгээсэн хугацаа
  final calls = <String>[]; // дуудсан RPC, функцийн нэрс

  static const me = '00000000-0000-4000-a000-000000000001';

  // Нэг нүүдлийн бодлого: хар a8 рүү нүүж, цагаан b8-д мадлана.
  final line = ['a2a8', 'b1a1'];
  Json attempt = {
    'id': 'attempt',
    'number': 24,
    'fen': '6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 0 1',
    'played': ['a2a8'],
    'rating': 910,
    'status': 'active',
    'revision': 0,
    'hint': null,
  };

  late final db = SupabaseClient(
    'http://fake.test',
    'key',
    httpClient: MockClient(_handle),
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: _Storage(),
    ),
  );

  Json get session {
    String part(Object o) =>
        base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    return {
      'access_token':
          '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': me, 'exp': 4102444800, 'role': 'authenticated'})}.c2ln',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh',
      'user': {
        'id': me,
        'aud': 'authenticated',
        'email': 'saruul@example.test',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    };
  }

  Future<void> signIn() => db.auth.recoverSession(jsonEncode(session));

  Json get path => {
    'next': solved < total ? solved + 1 : null,
    'resume': false,
    'premium': premium,
    'remaining': premium ? null : remaining,
    'items': [
      for (var i = 1; i <= total; i++)
        {
          'number': i,
          'rating': 399 + i * 4,
          'state': i <= solved
              ? 'solved'
              : i == solved + 1
              ? 'open'
              : 'locked',
        },
    ],
  };

  String? get until => premium ? '2030-01-31T16:00:00Z' : null;

  Object? _rpc(String name, Json args) {
    switch (name) {
      case 'puzzle_path':
        return path;
      case 'open_puzzle':
        return [
          {
            'allowed': allowed,
            'remaining': premium ? null : remaining,
            'ticket': allowed ? 'attempt' : null,
          },
        ];
      case 'puzzle_state':
        return attempt = {
          ...attempt,
          'hint': args['show_hint'] == true ? 'b1' : null,
        };
      case 'puzzle_turn':
        final move = args['move_uci'];
        final revision = (attempt['revision'] as int) + 1;
        if (move == null) {
          return attempt = {
            ...attempt,
            'status': 'active',
            'played': line.take(1).toList(),
            'revision': revision,
          };
        }
        final right = move == line[1];
        return attempt = {
          ...attempt,
          'status': right ? 'solved' : 'failed',
          'played': right ? line : line.take(1).toList(),
          'revision': revision,
        };
      case 'paid_until':
        return until;
      case 'friend_list':
        return friends;
      case 'find_players':
        return players;
      case 'friend_request':
        friends = [
          ...friends,
          {...players.first, 'relation': 'outgoing'},
        ];
        return 'pending';
      case 'friend_respond':
        friends = [
          for (final f in friends)
            if (f['player_code'] != args['code'])
              f
            else if (args['accept'] == true)
              {...f, 'relation': 'friend'},
        ];
        return null;
      case 'friend_cancel' || 'friend_remove':
        friends = [
          for (final f in friends)
            if (f['player_code'] != args['code']) f,
        ];
        return null;
      case 'game_snapshot':
        return {
          'game': live,
          'line': liveLine,
          'now': DateTime.now().toUtc().toIso8601String(),
        };
      case 'challenge_inbox':
        return invites;
      case 'challenge_state':
        return challenge;
      case 'challenge_close':
        invites = [];
        return null;
      case 'friend_challenge':
        lastMinutes = args['minutes'];
        return null;
      case 'admin_stats':
        return [
          {
            'users': 128,
            'premium': 12,
            'pending': 1,
            'games_today': 34,
            'puzzles': total,
          },
        ];
      case 'admin_members':
        return [
          {
            'id': me,
            'username': 'Саруул',
            'email': 'saruul@example.test',
            'rating': 1216,
            'is_admin': false,
            'premium_until': until,
          },
        ];
      case 'pending_payments':
        return [
          {
            'id': 'p1',
            'username': 'Саруул',
            'email': 'saruul@example.test',
            'reference': null,
            'submitted_at': '2026-12-10T04:00:00Z',
          },
        ];
    }
    return null;
  }

  Future<http.Response> _handle(http.Request r) async {
    await hold?.future;
    http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: r,
    );
    if (offline) return json({'message': 'down'}, 500);
    final path = r.url.path;
    // Параметргүй RPC-ийн бие хоосон эсвэл null ирдэг.
    final body = r.body.isEmpty ? null : jsonDecode(r.body);
    final args = body is Map ? Json.from(body) : <String, dynamic>{};
    if (path == '/auth/v1/token') return json(session);
    if (path == '/auth/v1/user') return json(session['user'] as Json);
    if (path.startsWith('/auth/v1/')) return json({});
    if (path.startsWith('/rest/v1/rpc/')) {
      final name = path.split('/').last;
      calls.add(name);
      return json(_rpc(name, args));
    }
    if (path == '/functions/v1/play-move') {
      calls.add('play-move ${args['uci']}');
      if (!await answer!.future) return json({'error': 'invalid_move'}, 422);
      liveLine = [...liveLine, args['uci']];
      live = {
        ...live!,
        'ply': liveLine.length,
        'turn': liveLine.length.isEven ? 'w' : 'b',
      };
      return json({'ok': true});
    }
    if (path == '/functions/v1/add-puzzle') {
      calls.add('add-puzzle ${jsonEncode(args)}');
      return json({'number': total + 1, 'created': true});
    }
    return json(switch (path) {
      '/rest/v1/profiles' => {
        'username': 'Саруул',
        'rating': 1216,
        'player_code': 'K7M2QX9P',
        'is_admin': admin,
      },
      '/rest/v1/games' =>
        r.url.queryParameters['finished_at'] == 'is.null' ? [] : games,
      '/rest/v1/payment_requests' => [
        if (paymentStatus != null &&
            r.url.queryParameters['status'] != 'neq.$paymentStatus')
          {'status': paymentStatus, 'submitted_at': '2026-12-10T04:00:00Z'},
      ],
      _ => [],
    });
  }
}

Json fakePlayer(String name, String code, [String? relation]) => {
  'username': name,
  'player_code': code,
  'rating': 1204,
  'relation': ?relation,
};

Json fakeGame(int i, {String? winner = 'w', int delta = 16}) => {
  'id': 'g$i',
  'white_id': FakeCloud.me,
  'black_id': 'other',
  'white_name': 'Саруул',
  'black_name': 'Тэмүүлэн',
  'white_rating': 1200,
  'black_rating': 1210,
  'reason': winner == null ? 'agreement' : 'mate',
  'winner': winner,
  'rating_delta': delta,
  'finished_at': '2026-12-1${i}T08:00:00Z',
};

class _Storage implements GotrueAsyncStorage {
  final items = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => items[key];
  @override
  Future<void> setItem({required String key, required String value}) async =>
      items[key] = value;
  @override
  Future<void> removeItem({required String key}) async => items.remove(key);
}
