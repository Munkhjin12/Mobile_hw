// ╔══════════════════════════════════════════════════════════════════╗
// ║ friend_match.dart — найзаа онлайн өрөгт урих                     ║
// ║                                                                  ║
// ║ PlayFriendButton: «Онлайнаар тоглох» товч                        ║
// ║ MinutePicker: тоглох минутаа сонгох                              ║
// ║ ChallengeScreen: хугацаа сонгож урих, хариу хүлээх               ║
// ║ InviteWatcher: ирсэн урилгыг аль ч дэлгэц дээр харуулах          ║
// ║ Эрх, хугацаа, давхцлыг сервер шалгана (011_friend_games.sql)     ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';
import 'online.dart';
import 'profile.dart';

// ───── БЛОК: Тоглох минутууд ─────
// Шинэ хугацаа нэмбэл серверийн шалгалтад (011_friend_games.sql) мөн нэмнэ.
const gameMinutes = [3, 5, 10, 15, 30];
const defaultMinutes = 10;

// ───── БЛОК: «Онлайнаар тоглох» товч ─────
// Ж: PlayFriendButton(db, friend). friend: username, player_code, rating
class PlayFriendButton extends StatelessWidget {
  final SupabaseClient db;
  final Json friend;
  const PlayFriendButton(this.db, this.friend, {super.key});
  @override
  Widget build(BuildContext context) => MainButton(
    Mn.playFriendOnline,
    () => push(context, ChallengeScreen(db, friend)),
    icon: Icons.public,
  );
}

// ───── БЛОК: Тоглох минутаа сонгох ─────
// onChanged нь null бол сонголт идэвхгүй.
class MinutePicker extends StatelessWidget {
  final int minutes;
  final ValueChanged<int>? onChanged;
  const MinutePicker(this.minutes, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final m in gameMinutes)
          ChoiceChip(
            label: Text(Mn.minuteCount(m)),
            selected: m == minutes,
            onSelected: change == null ? null : (_) => change(m),
          ),
      ],
    );
  }
}

// ═════ ДЭЛГЭЦ: Найзаа урих ═════
class ChallengeScreen extends StatefulWidget {
  final SupabaseClient db;
  final Json friend;
  final int minutes;
  const ChallengeScreen(
    this.db,
    this.friend, {
    this.minutes = defaultMinutes,
    super.key,
  });

  /// Нээлттэй байхад InviteWatcher давхар урилга харуулахгүй.
  static int open = 0;
  @override
  State<ChallengeScreen> createState() => _ChallengeState();
}

class _ChallengeState extends TaskState<ChallengeScreen> {
  // ───── БЛОК: Төлөв ─────
  late int minutes = widget.minutes; // сонгосон хугацаа
  bool waiting = false; // урилга илгээгээд хариу хүлээж байгаа эсэх
  int? counter; // найзын санал болгосон өөр хугацаа
  String? notice; // «урилгыг хүлээж аваагүй» тайлбар
  Timer? timer; // хариуг 2 секунд тутам шалгана
  bool polling = false;

  String get code => widget.friend['player_code'];

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  @override
  void initState() {
    super.initState();
    ChallengeScreen.open++;
  }

  @override
  void dispose() {
    ChallengeScreen.open--;
    timer?.cancel();
    if (waiting) _closeQuietly();
    super.dispose();
  }

  void _closeQuietly() => widget.db
      .rpc('challenge_close', params: {'code': code})
      .then<void>((_) {})
      .catchError((Object _) {});

  // ───── БЛОК: Урих ─────
  // Найз нь ижил хугацаагаар урьчихсан байвал өрөг шууд эхэлнэ.
  Future<void> send() => run(() async {
    notice = null;
    final id = await widget.db.rpc(
      'friend_challenge',
      params: {'code': code, 'minutes': minutes},
    );
    if (!mounted) {
      if (id == null) _closeQuietly();
      return;
    }
    if (id != null) return _play(id);
    counter = null;
    waiting = true;
    timer ??= Timer.periodic(const Duration(seconds: 2), (_) => check());
  });

  // ───── БЛОК: Хариуг шалгах ─────
  Future<void> check() async {
    if (polling || busy || !waiting) return;
    polling = true;
    try {
      final s = Json.from(
        await widget.db.rpc('challenge_state', params: {'code': code}),
      );
      if (!mounted || !waiting || busy) return;
      switch (s['status']) {
        case 'game':
          _play(s['game']);
        case 'counter':
          setState(() => counter = s['minutes']);
        case 'gone':
          setState(() {
            _stop();
            notice = Mn.inviteClosed;
          });
      }
    } catch (_) {
      // Сүлжээ түр тасарвал дараагийн шалгалтаар үргэлжилнэ.
    } finally {
      polling = false;
    }
  }

  // ───── БЛОК: Эсрэг саналыг зөвшөөрөх ─────
  Future<void> accept() => run(() async {
    final id = await widget.db.rpc(
      'challenge_accept',
      params: {'code': code, 'minutes': counter},
    );
    if (mounted) _play(id);
  });

  // ───── БЛОК: Урилгаа цуцлах, саналаас татгалзах ─────
  Future<void> cancel() => run(() async {
    final id = await widget.db.rpc('challenge_close', params: {'code': code});
    if (!mounted) return;
    if (id != null) return _play(id); // яг энэ мөчид найз зөвшөөрчээ
    _stop();
  });

  void _stop() {
    timer?.cancel();
    timer = null;
    waiting = false;
    counter = null;
  }

  // ───── БЛОК: Өрөг рүү орох ─────
  void _play(String id) {
    _stop();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => OnlineGame(widget.db, id)),
    );
  }

  // ───── БЛОК: Төлөвт тохирох хэсэг ─────
  List<Widget> _actions() {
    if (counter case final m?) {
      return [
        Text('${Mn.counterOffer} ${Mn.minuteCount(m)}'),
        gap,
        MainButton(Mn.accept, busy ? null : accept),
        const SizedBox(height: 8),
        SecondButton(Mn.decline, busy ? null : cancel),
      ];
    }
    if (waiting) {
      return [
        const Text(Mn.inviteWaiting),
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
        gap,
        SecondButton(Mn.cancelInvite, busy ? null : cancel),
      ];
    }
    return [
      if (notice case final text?) ...[Text(text), gap],
      MainButton(Mn.invite, busy ? null : send, icon: Icons.send),
    ];
  }

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    gradient: true,
    appBar: AppBar(title: const Text(Mn.playFriendOnline)),
    body: Body([
      PlayerHeader(
        name: widget.friend['username'],
        code: code,
        rating: widget.friend['rating'],
      ),
      const SectionHeading(Mn.timeEach),
      MinutePicker(
        minutes,
        busy || waiting ? null : (m) => setState(() => minutes = m),
      ),
      const SizedBox(height: 12),
      const Text(Mn.friendGameUnrated),
      gap,
      if (error != null) feedback,
      ..._actions(),
    ]),
  );
}

// ═════ БЛОК: Ирсэн урилгыг ажиглах ═════
// Нүүр дэлгэцийг ороож тавина. 5 секунд тутам шалгаж, урилгыг дээд талд гаргана.
class InviteWatcher extends StatefulWidget {
  final SupabaseClient db;
  final Widget child;
  const InviteWatcher({required this.db, required this.child, super.key});
  @override
  State<InviteWatcher> createState() => _InviteWatcherState();
}

class _InviteWatcherState extends State<InviteWatcher>
    with WidgetsBindingObserver {
  Timer? timer;
  Json? invite; // одоо харуулж буй урилга
  OverlayEntry? card;
  bool polling = false, answering = false;
  int sequence = 0; // хариулахаас өмнө явсан шалгалтын хариуг үл тооно

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
    timer = Timer.periodic(const Duration(seconds: 5), (_) => check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    card?.remove();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  // ───── БЛОК: Урилга шалгах ─────
  Future<void> check() async {
    if (polling || answering) return;
    if (ChallengeScreen.open > 0) return show(null);
    polling = true;
    final seq = sequence;
    try {
      final rows = await widget.db.rpc('challenge_inbox') as List?;
      if (!mounted || seq != sequence) return;
      final first = ChallengeScreen.open > 0 ? null : rows?.firstOrNull;
      show(first == null ? null : Json.from(first));
    } catch (_) {
      // Сүлжээгүй үед урилга ирэхгүй, аппын бусад хэсэг хэвийн ажиллана.
    } finally {
      polling = false;
    }
  }

  // ───── БЛОК: Картыг бүх дэлгэцийн дээр гаргах, хаах ─────
  void show(Json? next) {
    invite = next;
    if (next == null) {
      card?.remove();
      card = null;
    } else if (card == null) {
      card = OverlayEntry(builder: _card);
      Overlay.of(context).insert(card!);
    } else {
      card!.markNeedsBuild();
    }
  }

  // ───── БЛОК: Хариулах ─────
  Future<void> answer(String rpc, Json params) async {
    final from = invite;
    if (from == null || answering) return;
    answering = true;
    sequence++;
    card?.markNeedsBuild();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final id = await widget.db.rpc(
        rpc,
        params: {'code': from['player_code'], ...params},
      );
      if (!mounted) return;
      show(null);
      if (id != null) {
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => OnlineGame(widget.db, id)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      show(null);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message(e))));
    } finally {
      answering = false;
    }
  }

  void suggest() {
    final from = invite!;
    sequence++;
    show(null);
    push(context, ChallengeScreen(widget.db, from, minutes: from['minutes']));
  }

  // ───── БЛОК: Урилгын карт ─────
  Widget _card(BuildContext context) {
    final from = invite!;
    final colors = Theme.of(context).colorScheme;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Card(
              elevation: 8,
              color: colors.surfaceContainerHigh,
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: BlockGroup([
                  Row(
                    children: [
                      PlayerAvatar(from['username']),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            Mn.invited(from['username'], from['minutes']),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      MainButton(
                        Mn.accept,
                        answering
                            ? null
                            : () => answer('challenge_accept', {
                                'minutes': from['minutes'],
                              }),
                      ),
                      SecondButton(Mn.otherTime, answering ? null : suggest),
                      LinkButton(
                        Mn.decline,
                        answering
                            ? null
                            : () => answer('challenge_close', const {}),
                      ),
                    ],
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
