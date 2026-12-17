-- Найзаа онлайн өрөгт урих. Хугацааг хоёр тоглогч өөрсдөө сонгоно: 3, 5, 10, 15, 30 минут.
-- Найзын өрөг рейтингэд нөлөөлөхгүй: хоёр найз санаатай хожигдож рейтинг өсгөхөөс сэргийлнэ.

-- 1. Өргийн хүснэгт: нэмэлт хугацаа (15, 30 минут), рейтинггүй өрөг.
alter table public.games drop constraint games_control_check;
alter table public.games add constraint games_control_check check(control in (180,300,600,900,1800));
alter table public.games add column rated boolean not null default true;

-- 007-ийн finish_game-тэй ижил, зөвхөн рейтинггүй өрөгт рейтинг тооцохгүй.
create or replace function public.finish_game(gid uuid,why text,victor text,at_time timestamptz) returns void
language plpgsql security definer set search_path='' as $$
declare g public.games; wr integer; br integer; delta integer; actual numeric;
begin
 update public.games set reason=why,winner=victor,finished_at=at_time,draw_from=null
 where id=gid and finished_at is null returning * into g;
 if not found or not g.rated then return; end if;
 perform id from public.profiles where id in (g.white_id,g.black_id) order by id for update;
 select rating into wr from public.profiles where id=g.white_id;
 select rating into br from public.profiles where id=g.black_id;
 actual:=case victor when 'w' then 1 when 'b' then 0 else 0.5 end;
 delta:=round(32*(actual-1/(1+power(10::numeric,(br-wr)/400.0))))::integer;
 update public.profiles set rating=rating+case when id=g.white_id then delta else -delta end where id in(g.white_id,g.black_id);
 update public.games set rating_delta=delta where id=gid;
end $$;

-- 2. Урилга. Хоёр найзын хооронд нэг л мөр. Найзаас хасахад хамт устна.
-- Урьсан хүн хүлээх дэлгэцдээ байх хугацаанд л (heartbeat) хүчинтэй.
create table public.challenges (
  low uuid not null, high uuid not null,
  from_id uuid not null check(from_id in (low,high)),
  control integer not null check(control in (180,300,600,900,1800)),
  heartbeat timestamptz not null default clock_timestamp(),
  game_id uuid references public.games on delete cascade, -- зөвшөөрсний дараа
  primary key(low,high),
  foreign key(low,high) references public.friendships on delete cascade
);
alter table public.challenges enable row level security;
revoke all on public.challenges from public,anon,authenticated;

create function shatar_billing.challenge_open(c public.challenges) returns boolean
language sql volatile set search_path='' as $$
  select c.game_id is null and c.heartbeat>clock_timestamp()-interval '35 seconds';
$$;
create function shatar_billing.active_game(uid uuid) returns uuid
language sql stable security definer set search_path='' as $$
  select id from public.games where finished_at is null and uid in (white_id,black_id) limit 1;
$$;

-- 3. Өрөг эхлүүлэх. Дуудагч нь 73624190 түгжээг барьсан байна (өрсөлдөгч хайхтай нийтлэг).
create function shatar_billing.start_challenge(c public.challenges) returns uuid
language plpgsql security definer set search_path='' as $$
declare w public.profiles; b public.profiles; white uuid; black uuid; gid uuid;
begin
  if shatar_billing.active_game(auth.uid()) is not null then raise exception 'in_game'; end if;
  if shatar_billing.active_game(case when c.low=auth.uid() then c.high else c.low end) is not null then
    raise exception 'friend_in_game';
  end if;
  delete from public.queue where user_id in (c.low,c.high);
  -- Цагаан, харыг санамсаргүй хуваарилна.
  if random()<0.5 then white:=c.low; black:=c.high; else white:=c.high; black:=c.low; end if;
  select * into strict w from public.profiles where id=white;
  select * into strict b from public.profiles where id=black;
  insert into public.games(white_id,black_id,white_name,black_name,control,white_ms,black_ms,turn_started_at,rated)
    values(w.id,b.id,w.username,b.username,c.control,c.control*1000,c.control*1000,clock_timestamp(),false)
    returning id into gid;
  update public.challenges set game_id=gid where low=c.low and high=c.high;
  return gid;
end $$;

-- 4. Урих. Өрөг шууд эхэлсэн бол ID, үгүй бол null буцаана.
-- Найз нь ижил хугацаагаар урьчихсан байвал эхэлнэ. Өөр хугацаа бол эсрэг санал болно.
create function public.friend_challenge(code text,minutes integer) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code); c public.challenges;
begin
  if minutes is null or minutes not in (3,5,10,15,30) then raise exception 'invalid_minutes'; end if;
  perform pg_advisory_xact_lock(73624190);
  if not exists(select 1 from public.friendships f
    where f.low=least(uid,other) and f.high=greatest(uid,other) and f.status='accepted') then
    raise exception 'not_friends';
  end if;
  if shatar_billing.active_game(uid) is not null then raise exception 'in_game'; end if;
  if shatar_billing.active_game(other) is not null then raise exception 'friend_in_game'; end if;
  select * into c from public.challenges where low=least(uid,other) and high=greatest(uid,other) for update;
  if found and shatar_billing.challenge_open(c) and c.from_id=other and c.control=minutes*60 then
    return shatar_billing.start_challenge(c);
  end if;
  insert into public.challenges(low,high,from_id,control) values(least(uid,other),greatest(uid,other),uid,minutes*60)
    on conflict(low,high) do update set from_id=uid,control=excluded.control,heartbeat=clock_timestamp(),game_id=null;
  return null;
end $$;

-- 5. Зөвшөөрөх. Дэлгэц дээр харсан хугацаа нь өөрчлөгдсөн бол эхлүүлэхгүй.
create function public.challenge_accept(code text,minutes integer) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code); c public.challenges;
begin
  perform pg_advisory_xact_lock(73624190);
  select * into c from public.challenges where low=least(uid,other) and high=greatest(uid,other) for update;
  if not found or c.from_id<>other or c.control is distinct from minutes*60 then raise exception 'challenge_missing'; end if;
  -- Давхар дарсан бол нэгэнт эхэлсэн өргийг буцаана.
  if c.game_id is not null and c.game_id=shatar_billing.active_game(uid) then return c.game_id; end if;
  if not shatar_billing.challenge_open(c) then raise exception 'challenge_missing'; end if;
  return shatar_billing.start_challenge(c);
end $$;

-- 6. Цуцлах эсвэл татгалзах. Яг тэр мөчид өрөг эхэлсэн бол ID-г нь буцаана.
create function public.challenge_close(code text) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code); gid uuid;
begin
  perform pg_advisory_xact_lock(73624190);
  delete from public.challenges where low=least(uid,other) and high=greatest(uid,other) and game_id is null;
  if found then return null; end if;
  select g.id into gid from public.challenges c join public.games g on g.id=c.game_id
    where c.low=least(uid,other) and c.high=greatest(uid,other) and g.finished_at is null;
  return gid;
end $$;

-- 7. Урьсан хүний хүлээх дэлгэц 2 секунд тутам асууна. Урилгыг мөн хүчинтэй байлгана.
-- waiting: хүлээж байна, game: эхэлсэн, counter: найз өөр хугацаа санал болгосон, gone: татгалзсан.
create function public.challenge_state(code text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code); c public.challenges;
begin
  update public.challenges set heartbeat=clock_timestamp()
    where low=least(uid,other) and high=greatest(uid,other) and from_id=uid and game_id is null;
  select * into c from public.challenges where low=least(uid,other) and high=greatest(uid,other);
  if not found then return jsonb_build_object('status','gone'); end if;
  if c.game_id is not null then return jsonb_build_object('status','game','game',c.game_id); end if;
  if c.from_id=uid then return jsonb_build_object('status','waiting'); end if;
  if not shatar_billing.challenge_open(c) then return jsonb_build_object('status','gone'); end if;
  return jsonb_build_object('status','counter','minutes',c.control/60);
end $$;

-- 8. Надад ирсэн урилгууд. Онлайн өрөг тоглож байхад харуулахгүй.
create function public.challenge_inbox() returns table(username text,player_code text,rating integer,minutes integer)
language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid();
begin
  perform shatar_billing.require_access();
  if shatar_billing.active_game(uid) is not null then return; end if;
  return query select p.username,p.player_code,p.rating,c.control/60
    from public.challenges c join public.profiles p on p.id=c.from_id
    where uid in (c.low,c.high) and c.from_id<>uid and c.game_id is null
      and c.heartbeat>clock_timestamp()-interval '35 seconds'
    order by c.heartbeat desc;
end $$;

revoke all on all functions in schema shatar_billing from public,anon,authenticated;
revoke all on function public.friend_challenge(text,integer),public.challenge_accept(text,integer),
  public.challenge_close(text),public.challenge_state(text),public.challenge_inbox() from public,anon,authenticated;
grant execute on function public.friend_challenge(text,integer),public.challenge_accept(text,integer),
  public.challenge_close(text),public.challenge_state(text),public.challenge_inbox() to authenticated;
