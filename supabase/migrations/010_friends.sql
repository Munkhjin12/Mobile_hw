-- Тоглогчийн ID, найз хайх, найзын хүсэлт.

-- 1. Тогтмол, давтагдашгүй тоглогчийн ID. Андуурагдах 0, O, 1, I, L тэмдэгт ороогүй.
alter table public.profiles add column player_code text;
create function public.new_player_code() returns text
language plpgsql volatile security definer set search_path='' as $$
declare alphabet constant text:='23456789ABCDEFGHJKMNPQRSTUVWXYZ'; code text;
begin
  loop
    select string_agg(substr(alphabet,1+floor(random()*31)::integer,1),'') into code from generate_series(1,8);
    exit when not exists(select 1 from public.profiles where player_code=code);
  end loop;
  return code;
end $$;
do $$
declare r record;
begin
  for r in select id from public.profiles loop
    update public.profiles set player_code=public.new_player_code() where id=r.id;
  end loop;
end $$;
alter table public.profiles alter column player_code set not null;
alter table public.profiles alter column player_code set default public.new_player_code();
alter table public.profiles add constraint player_code_format check(player_code ~ '^[2-9A-HJKMNP-Z]{8}$');
create unique index profiles_player_code on public.profiles(player_code);

-- 2. Хоёр тоглогчийн хооронд нэг л мөр байна. low < high тул урвуу давхар мөр үүсэхгүй.
create table public.friendships (
  low uuid not null references public.profiles on delete cascade,
  high uuid not null references public.profiles on delete cascade,
  requested_by uuid not null,
  status text not null default 'pending' check(status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  primary key(low,high),
  check(low<high), check(requested_by in (low,high)),
  check((status='accepted')=(accepted_at is not null))
);
create index friendships_high on public.friendships(high);
alter table public.friendships enable row level security;
revoke all on public.friendships from public,anon,authenticated;
grant select on public.friendships to authenticated;
create policy friendship_members on public.friendships for select to authenticated
  using ((select auth.uid()) in (low,high));

-- 3. Хайлтын хязгаар: нэг хэрэглэгч минутад 30 удаа.
create table public.search_usage (
  user_id uuid primary key references public.profiles on delete cascade,
  minute timestamptz not null, used integer not null
);
alter table public.search_usage enable row level security;
revoke all on public.search_usage from public,anon,authenticated;

-- Зөвхөн нэр, тоглогчийн ID, рейтинг буцаана.
create function public.find_players(query text,by_code boolean)
returns table(username text,player_code text,rating integer)
language plpgsql volatile security definer set search_path='' as $$
declare
  uid uuid:=auth.uid(); spent integer;
  code text:=upper(regexp_replace(coalesce(query,''),'[^A-Za-z0-9]','','g'));
  needle text:=lower(regexp_replace(trim(coalesce(query,'')),'\s+',' ','g') collate "und-x-icu");
begin
  perform shatar_billing.require_access();
  if by_code is null or (by_code and length(code)<>8) or (not by_code and length(needle) not between 2 and 24) then
    raise exception 'invalid_search';
  end if;
  insert into public.search_usage as s values(uid,date_trunc('minute',now()),1)
    on conflict(user_id) do update set
      used=case when s.minute=excluded.minute then s.used+1 else 1 end,minute=excluded.minute
    returning s.used into spent;
  if spent>30 then raise exception 'search_limit'; end if;
  if by_code then
    return query select p.username,p.player_code,p.rating from public.profiles p
      where p.player_code=code and p.id<>uid and not p.is_admin;
  else
    -- strpos ашигласан тул %, _ тэмдэгт тусгай утгагүй.
    return query select p.username,p.player_code,p.rating from public.profiles p
      where strpos(lower(p.username collate "und-x-icu"),needle)>0 and p.id<>uid and not p.is_admin
      order by strpos(lower(p.username collate "und-x-icu"),needle),length(p.username),p.username,p.player_code
      limit 20;
  end if;
end $$;

-- 4. Хүсэлтийн үйлдлүүд. Нөгөө хүнийг тоглогчийн ID-аар заана, дотоод UUID ил гарахгүй.
create function shatar_billing.other_player(code text) returns uuid
language plpgsql stable security definer set search_path='' as $$
declare other uuid;
begin
  perform shatar_billing.require_access();
  select id into other from public.profiles where player_code=code and not is_admin;
  if other is null then raise exception 'player_missing'; end if;
  if other=auth.uid() then raise exception 'self_request'; end if;
  return other;
end $$;

create function public.friend_request(code text) returns text
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code); f public.friendships;
begin
  loop
    select * into f from public.friendships where low=least(uid,other) and high=greatest(uid,other) for update;
    if found then
      if f.status='accepted' then raise exception 'already_friends'; end if;
      if f.requested_by=uid then raise exception 'already_requested'; end if;
      -- Нөгөө тал түрүүлж хүсэлт илгээсэн бол хоёул зөвшөөрсөнд тооцно.
      update public.friendships set status='accepted',accepted_at=now() where low=f.low and high=f.high;
      return 'accepted';
    end if;
    if (select count(*) from public.friendships where requested_by=uid and status='pending')>=50 then
      raise exception 'request_limit';
    end if;
    insert into public.friendships(low,high,requested_by) values(least(uid,other),greatest(uid,other),uid)
      on conflict do nothing;
    if found then return 'pending'; end if;
    -- Яг зэрэг орсон хүсэлт байвал дахин уншиж нэг төлөвт шийднэ.
  end loop;
end $$;

create function public.friend_respond(code text,accept boolean) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code);
begin
  if accept is null then raise exception 'invalid_decision'; end if;
  if accept then
    update public.friendships set status='accepted',accepted_at=now()
      where low=least(uid,other) and high=greatest(uid,other) and status='pending' and requested_by=other;
  else
    delete from public.friendships
      where low=least(uid,other) and high=greatest(uid,other) and status='pending' and requested_by=other;
  end if;
  if not found then raise exception 'request_missing'; end if;
end $$;

create function public.friend_cancel(code text) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code);
begin
  delete from public.friendships
    where low=least(uid,other) and high=greatest(uid,other) and status='pending' and requested_by=uid;
  if not found then raise exception 'request_missing'; end if;
end $$;

create function public.friend_remove(code text) returns void
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); other uuid:=shatar_billing.other_player(code);
begin
  delete from public.friendships
    where low=least(uid,other) and high=greatest(uid,other) and status='accepted';
  if not found then raise exception 'request_missing'; end if;
end $$;

create function public.friend_list() returns table(username text,player_code text,rating integer,relation text)
language plpgsql stable security definer set search_path='' as $$
declare uid uuid:=auth.uid();
begin
  perform shatar_billing.require_access();
  return query select p.username,p.player_code,p.rating,
      case when f.status='accepted' then 'friend' when f.requested_by=uid then 'outgoing' else 'incoming' end
    from public.friendships f join public.profiles p on p.id=case when f.low=uid then f.high else f.low end
    where uid in (f.low,f.high)
    order by lower(p.username collate "und-x-icu"),p.player_code;
end $$;

revoke all on all functions in schema shatar_billing from public,anon,authenticated;
revoke all on function public.new_player_code(),public.find_players(text,boolean),public.friend_request(text),
  public.friend_respond(text,boolean),public.friend_cancel(text),public.friend_remove(text),public.friend_list()
  from public,anon,authenticated;
grant execute on function public.find_players(text,boolean),public.friend_request(text),
  public.friend_respond(text,boolean),public.friend_cancel(text),public.friend_remove(text),public.friend_list()
  to authenticated;
