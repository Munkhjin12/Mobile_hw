-- Freemium загвар (chess.com-ын адил):
--  * Үнэгүй: бүртгэлтэй хэрэглэгч онлайн рейтингтэй өрөг тоглоно, өдөрт 5 бодлого, 1 шинжилгээ.
--  * Premium: админ review_payment-ээр баталсан хэрэглэгч бодлого, шинжилгээг хязгааргүй ашиглана.
-- 005-ийн request_payment / pending_payments / review_payment / paid_until хэвээр үлдэнэ.

-- 1. Тоглох эрхийн шалгалтыг "нэвтэрсэн эсэх" болгож сулруулна.
create or replace function shatar_billing.require_access() returns void language plpgsql stable set search_path='' as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
end $$;

-- 2. Төлбөргүй хэрэглэгчийн өрөг, нүүдэл, бодлого, шинжилгээг нуудаг restrictive бодлогыг авна.
drop policy if exists paid_games on public.games;
drop policy if exists paid_moves on public.moves;
drop policy if exists paid_attempts on public.puzzle_attempts;
drop policy if exists paid_analyses on public.analyses;

-- 3. Дараалалд орохдоо төлбөргүй тоглогчдыг устгахаа болино.
create or replace function public.join_queue(seconds integer) returns uuid language plpgsql security definer set search_path='' as $$
begin
  perform shatar_billing.require_access();
  return shatar_billing.join_queue(seconds);
end $$;

-- 4. Өдрийн үнэгүй хязгаар. Premium (paid_until) идэвхтэй бол хязгааргүй.
create or replace function public.consume_quota(kind text) returns table(allowed boolean,remaining integer,ticket uuid)
language plpgsql security definer set search_path='' as $$
declare
  uid uuid:=auth.uid(); puzzle_key text; used integer; cap integer;
  premium boolean; today date:=(now() at time zone 'Asia/Ulaanbaatar')::date;
begin
  if uid is null then raise exception 'unauthorized'; end if;
  if kind is null or kind not in ('puzzle','analysis') then raise exception 'invalid_kind'; end if;
  perform 1 from public.profiles where id=uid for update;
  premium := public.paid_until() is not null;
  cap := case when kind='puzzle' then 5 else 1 end;
  select coalesce(case when kind='puzzle' then u.puzzle else u.analysis end,0) into used
    from public.usage_daily u where u.user_id=uid and u.day=today;
  used := coalesce(used,0);
  if not premium and used>=cap then return query select false,0,null::uuid; return; end if;
  if kind='puzzle' then
    select p.id into puzzle_key from public.puzzles p
      order by exists(select 1 from public.puzzle_attempts a where a.user_id=uid and a.puzzle_id=p.id),random() limit 1;
    if puzzle_key is null then raise exception 'no_puzzles'; end if;
    insert into public.puzzle_attempts(user_id,puzzle_id) values(uid,puzzle_key) returning id into ticket;
  else
    insert into public.analyses(user_id) values(uid) returning id into ticket;
  end if;
  insert into public.usage_daily(user_id,day,puzzle,analysis) values(uid,today,(kind='puzzle')::int,(kind='analysis')::int)
    on conflict(user_id,day) do update set puzzle=usage_daily.puzzle+excluded.puzzle, analysis=usage_daily.analysis+excluded.analysis;
  allowed:=true;
  remaining:=case when premium then null else cap-used-1 end;
  return next;
end $$;
revoke all on function public.consume_quota(text),public.join_queue(integer) from public,anon;
grant execute on function public.consume_quota(text),public.join_queue(integer) to authenticated;
