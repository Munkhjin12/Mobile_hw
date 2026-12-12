-- 1) Premium хүсэлтийг гүйлгээний дугааргүйгээр илгээх боломжтой болгоно.
-- 2) Админ данс тоглолт, бодлого, шинжилгээнд оролцохгүй, зөвхөн удирдлагын хэсгийг ашиглана.
-- 3) Админы самбарт хэрэгтэй статистик, хэрэглэгчийн жагсаалт.

alter table public.payment_requests alter column reference drop not null;
alter table public.payment_requests drop constraint if exists payment_requests_reference_check;
alter table public.payment_requests add constraint payment_requests_reference_check
  check (reference is null or length(trim(reference)) between 3 and 100);

create function public.request_premium() returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); existing uuid; admin boolean;
begin
  select p.is_admin into admin from public.profiles p where p.id=uid for update;
  if not found then raise exception 'unauthorized'; end if;
  if admin then raise exception 'admin_account'; end if;
  if public.paid_until() is not null then raise exception 'already_active'; end if;
  select id into existing from public.payment_requests where user_id=uid and status='pending';
  if found then return existing; end if;
  insert into public.payment_requests(user_id) values (uid) returning id into existing;
  return existing;
end $$;

-- Админ тоглох, бодлого бодох, дараалалд орохыг серверт хаана.
create or replace function shatar_billing.require_access() returns void language plpgsql stable set search_path='' as $$
begin
  if auth.uid() is null then raise exception 'unauthorized'; end if;
  if exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'admin_account'; end if;
end $$;

-- 006-ийн consume_quota, эхэнд нь админы шалгалт нэмсэн.
create or replace function public.consume_quota(kind text) returns table(allowed boolean,remaining integer,ticket uuid)
language plpgsql security definer set search_path='' as $$
declare
  uid uuid:=auth.uid(); puzzle_key text; used integer; cap integer;
  premium boolean; today date:=(now() at time zone 'Asia/Ulaanbaatar')::date;
begin
  if uid is null then raise exception 'unauthorized'; end if;
  if exists(select 1 from public.profiles p where p.id=uid and p.is_admin) then raise exception 'admin_account'; end if;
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

create function public.admin_stats() returns table(users bigint,premium bigint,pending bigint,games_today bigint,puzzles bigint)
language plpgsql stable security definer set search_path='' as $$
begin
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'forbidden'; end if;
  return query select
    (select count(*) from public.profiles where not is_admin),
    (select count(distinct r.user_id) from public.payment_requests r where r.status='approved' and r.valid_until>now()),
    (select count(*) from public.payment_requests r where r.status='pending'),
    (select count(*) from public.games g where (g.created_at at time zone 'Asia/Ulaanbaatar')::date=(now() at time zone 'Asia/Ulaanbaatar')::date),
    (select count(*) from public.puzzles);
end $$;

create function public.admin_members(page_offset integer default 0)
returns table(id uuid,username text,email text,rating integer,is_admin boolean,premium_until timestamptz)
language plpgsql stable security definer set search_path='' as $$
begin
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'forbidden'; end if;
  return query select p.id,p.username,u.email::text,p.rating,p.is_admin,
    (select max(r.valid_until) from public.payment_requests r where r.user_id=p.id and r.status='approved' and r.valid_until>now())
    from public.profiles p join auth.users u on u.id=p.id
    order by p.is_admin desc,p.username,p.id limit 50 offset greatest(0,page_offset);
end $$;

revoke all on function public.request_premium(),public.admin_stats(),public.admin_members(integer) from public,anon,authenticated;
grant execute on function public.request_premium(),public.admin_stats(),public.admin_members(integer) to authenticated;
revoke all on function public.consume_quota(text) from public,anon;
grant execute on function public.consume_quota(text) to authenticated;
