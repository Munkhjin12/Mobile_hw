-- Бодлогын дараалал: дугаар, хэрэглэгчийн ахиц, дарааллаар нээх эрх, админы шалгалттай нэмэлт.
-- Хуучин бодлого, оролдлого, өдрийн хэрэглээ, Premium эрх хэвээр үлдэнэ.

-- 1. Дугаар. Нэг удаа оноож, дараа нь өөрчлөхгүй. Шинэ бодлого төгсгөлд орно.
alter table public.puzzles add column number integer;
create unique index puzzles_number on public.puzzles(number);

-- Дугааргүй мөрүүдийг рейтинг, дараа нь ID-аар эрэмбэлж төгсгөлд залгана.
-- Админы өмнө нэмсэн (UUID дугаартай) бодлогууд Lichess-ийн бодлогын ард орно.
create function shatar_billing.number_puzzles() returns void
language plpgsql security definer set search_path='' as $$
begin
  perform pg_advisory_xact_lock(73624191);
  update public.puzzles p set number=o.n from (
    select id,(select coalesce(max(number),0) from public.puzzles)
      + row_number() over(order by length(id)=36, rating, id collate "C") as n
    from public.puzzles where number is null) o
  where o.id=p.id;
end $$;
create function shatar_billing.number_new_puzzles() returns trigger
language plpgsql security definer set search_path='' as $$
begin perform shatar_billing.number_puzzles(); return null; end $$;
select shatar_billing.number_puzzles();
-- Statement trigger: seed.sql-ийн 500 мөр нэг дор орсон ч рейтингийн дараалал хадгалагдана.
create trigger puzzles_number_new after insert on public.puzzles
  for each statement execute function shatar_billing.number_new_puzzles();

-- 2. Ахиц. Буцаах, дахин бодоход мөр устахгүй.
create table public.puzzle_progress (
  user_id uuid not null references public.profiles on delete cascade,
  puzzle_id text not null references public.puzzles on delete cascade,
  solved_at timestamptz not null default now(),
  primary key(user_id,puzzle_id)
);
alter table public.puzzle_progress enable row level security;
revoke all on public.puzzle_progress from public,anon,authenticated;
grant select on public.puzzle_progress to authenticated;
create policy progress_owner on public.puzzle_progress for select to authenticated
  using (user_id=(select auth.uid()));
insert into public.puzzle_progress(user_id,puzzle_id,solved_at)
  select user_id,puzzle_id,min(created_at) from public.puzzle_attempts
  where status='solved' group by user_id,puzzle_id;

create function shatar_billing.record_solved() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  insert into public.puzzle_progress(user_id,puzzle_id) values(new.user_id,new.puzzle_id)
    on conflict do nothing;
  return null;
end $$;
create trigger attempts_record_solved after update of status on public.puzzle_attempts
  for each row when (new.status='solved' and old.status<>'solved')
  execute function shatar_billing.record_solved();

-- Бодоогүй хамгийн бага дугаар. Үүнээс хойших бодоогүй бодлого түгжээтэй.
create function shatar_billing.next_puzzle(uid uuid) returns integer
language sql stable security definer set search_path='' as $$
  select min(p.number) from public.puzzles p where not exists(
    select 1 from public.puzzle_progress s where s.user_id=uid and s.puzzle_id=p.id)
$$;

-- 3. Жагсаалт. FEN, нүүдлийн дараалал, бодлогын ID агуулахгүй.
create function public.puzzle_path() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid(); upcoming integer; premium boolean; used integer;
begin
  perform shatar_billing.require_access();
  upcoming:=shatar_billing.next_puzzle(uid);
  premium:=public.paid_until() is not null;
  select u.puzzle into used from public.usage_daily u
    where u.user_id=uid and u.day=(now() at time zone 'Asia/Ulaanbaatar')::date;
  return jsonb_build_object(
    'next',upcoming,
    'resume',exists(select 1 from public.puzzle_attempts a join public.puzzles p on p.id=a.puzzle_id
      where a.user_id=uid and p.number=upcoming and a.status<>'solved'),
    'premium',premium,
    'remaining',case when not premium then greatest(0,5-coalesce(used,0)) end,
    'items',coalesce((select jsonb_agg(jsonb_build_object('number',p.number,'rating',p.rating,
        'state',case when s.user_id is not null then 'solved' when p.number<=upcoming then 'open' else 'locked' end)
        order by p.number)
      from public.puzzles p left join public.puzzle_progress s on s.puzzle_id=p.id and s.user_id=uid),'[]'::jsonb));
end $$;

-- 4. Бодлого нээх. Дугаар өгөөгүй бол дарааллын дагуух бодлогыг нээнэ.
-- Өмнөх оролдлогыг дахин нээхэд, бодсон бодлогыг давтахад өдрийн эрх хасахгүй.
create function public.open_puzzle(puzzle_number integer default null)
returns table(allowed boolean,remaining integer,ticket uuid)
language plpgsql security definer set search_path='' as $$
declare
  uid uuid:=auth.uid(); upcoming integer; target text; solved boolean;
  a public.puzzle_attempts; used integer; premium boolean;
  today date:=(now() at time zone 'Asia/Ulaanbaatar')::date;
begin
  perform shatar_billing.require_access();
  -- Нэг хэрэглэгчийн зэрэгцээ хүсэлтийг дараалалд оруулна.
  perform 1 from public.profiles where id=uid for update;
  upcoming:=shatar_billing.next_puzzle(uid);
  puzzle_number:=coalesce(puzzle_number,upcoming);
  if puzzle_number is null then raise exception 'no_puzzles'; end if;
  select p.id into target from public.puzzles p where p.number=puzzle_number;
  if target is null then raise exception 'puzzle_missing'; end if;
  solved:=exists(select 1 from public.puzzle_progress s where s.user_id=uid and s.puzzle_id=target);
  if not solved and puzzle_number>upcoming then raise exception 'puzzle_locked'; end if;

  premium:=public.paid_until() is not null;
  select u.puzzle into used from public.usage_daily u where u.user_id=uid and u.day=today;
  used:=coalesce(used,0);
  remaining:=case when not premium then greatest(0,5-used) end;

  select * into a from public.puzzle_attempts t where t.user_id=uid and t.puzzle_id=target
    order by t.status='solved',t.created_at desc,t.id limit 1 for update;
  if found then
    if a.status='solved' then
      update public.puzzle_attempts set cursor=1,status='active' where id=a.id;
    end if;
    allowed:=true; ticket:=a.id; return next; return;
  end if;
  if not solved then
    if not premium and used>=5 then allowed:=false; remaining:=0; return next; return; end if;
    insert into public.usage_daily(user_id,day,puzzle) values(uid,today,1)
      on conflict(user_id,day) do update set puzzle=usage_daily.puzzle+1;
    remaining:=case when not premium then 4-used end;
  end if;
  insert into public.puzzle_attempts(user_id,puzzle_id) values(uid,target) returning id into ticket;
  allowed:=true; return next;
end $$;

-- 008-ын consume_quota. 'puzzle' нь одоо дарааллын дагуух бодлогыг нээнэ.
create or replace function public.consume_quota(kind text) returns table(allowed boolean,remaining integer,ticket uuid)
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); used integer; premium boolean; today date:=(now() at time zone 'Asia/Ulaanbaatar')::date;
begin
  perform shatar_billing.require_access();
  if kind is null or kind not in ('puzzle','analysis') then raise exception 'invalid_kind'; end if;
  if kind='puzzle' then return query select * from public.open_puzzle(null); return; end if;
  perform 1 from public.profiles where id=uid for update;
  premium:=public.paid_until() is not null;
  select u.analysis into used from public.usage_daily u where u.user_id=uid and u.day=today;
  used:=coalesce(used,0);
  if not premium and used>=1 then return query select false,0,null::uuid; return; end if;
  insert into public.analyses(user_id) values(uid) returning id into ticket;
  insert into public.usage_daily(user_id,day,analysis) values(uid,today,1)
    on conflict(user_id,day) do update set analysis=usage_daily.analysis+1;
  allowed:=true; remaining:=case when not premium then 0 end; return next;
end $$;

-- 004-ийн puzzle_state дээр дугаар нэмсэн.
create or replace function shatar_billing.puzzle_state(attempt uuid, show_hint boolean default false) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
   'id',a.id,'number',p.number,'fen',p.fen,'played',p.moves[1:a.cursor],'rating',p.rating,
   'status',a.status,'revision',a.revision,
   'hint',case when show_hint and a.status='active' then left(p.moves[a.cursor+1],2) end)
 from public.puzzle_attempts a join public.puzzles p on p.id=a.puzzle_id
 where a.id=attempt and a.user_id=auth.uid();
$$;

-- 5. Админы бодлого. Шатрын дүрмийг add-puzzle Edge Function шалгаад service_role-оор хадгална.
-- Дүрэм шалгадаггүй хуучин RPC-г хаана.
revoke execute on function public.admin_add_puzzle(text,text[],integer,text[]) from public,anon,authenticated;
create function public.commit_valid_puzzle(actor uuid,position_fen text,line text[],difficulty integer,tags text[])
returns jsonb language plpgsql security definer set search_path='' as $$
declare existing integer; pid text:=gen_random_uuid()::text; core text;
begin
  if not exists(select 1 from public.profiles where id=actor and is_admin) then raise exception 'forbidden'; end if;
  if coalesce(cardinality(line),0)<2 or cardinality(line)%2<>0 then raise exception 'invalid_line'; end if;
  if difficulty is null or difficulty not between 100 and 4000 then raise exception 'invalid_rating'; end if;
  perform pg_advisory_xact_lock(73624191);
  -- Нүүдлийн тоолуураас бусад нь ижил байрлал, ижил шийдэл бол давхар хадгалахгүй.
  core:=array_to_string((string_to_array(position_fen,' '))[1:4],' ');
  select p.number into existing from public.puzzles p
    where p.moves=line and array_to_string((string_to_array(p.fen,' '))[1:4],' ')=core order by p.number limit 1;
  if existing is not null then return jsonb_build_object('number',existing,'created',false); end if;
  insert into public.puzzles(id,fen,moves,rating,themes) values(pid,position_fen,line,difficulty,coalesce(tags,'{}'));
  return jsonb_build_object('number',(select number from public.puzzles where id=pid),'created',true);
end $$;

revoke all on all functions in schema shatar_billing from public,anon,authenticated;
revoke all on function public.puzzle_path(),public.open_puzzle(integer),public.consume_quota(text),
  public.commit_valid_puzzle(uuid,text,text[],integer,text[]) from public,anon,authenticated;
grant execute on function public.puzzle_path(),public.open_puzzle(integer),public.consume_quota(text) to authenticated;
grant execute on function public.commit_valid_puzzle(uuid,text,text[],integer,text[]) to service_role;
