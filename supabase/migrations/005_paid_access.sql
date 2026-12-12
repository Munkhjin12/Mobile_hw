-- Payment decisions are retained independently of the historical demo Plus flag.
create table public.payment_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  reference text not null check (length(trim(reference)) between 3 and 100),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer uuid references public.profiles,
  valid_until timestamptz,
  check ((status='pending') = (reviewed_at is null)),
  check ((status='approved') = (valid_until is not null))
);
create unique index payment_one_pending on public.payment_requests(user_id) where status='pending';
create unique index payment_credited_once on public.payment_requests(lower(trim(reference))) where status='approved';
create index payment_membership on public.payment_requests(user_id,valid_until desc) where status='approved';
alter table public.payment_requests enable row level security;
revoke all on public.payment_requests from public, anon, authenticated;
grant select on public.payment_requests to authenticated;
create policy payment_owner on public.payment_requests for select to authenticated using (user_id=(select auth.uid()));

create function public.paid_until() returns timestamptz language sql stable security definer set search_path='' as $$
  select max(r.valid_until) from public.payment_requests r
  where r.user_id=auth.uid() and r.status='approved' and r.valid_until>now()
$$;

create function public.request_payment(transfer_reference text) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); existing uuid;
begin
  perform 1 from public.profiles where id=uid for update;
  if not found then raise exception 'unauthorized'; end if;
  if public.paid_until() is not null then raise exception 'already_active'; end if;
  select id into existing from public.payment_requests where user_id=uid and status='pending';
  if found then return existing; end if;
  if transfer_reference is null or length(trim(transfer_reference)) not between 3 and 100 then raise exception 'invalid_reference'; end if;
  insert into public.payment_requests(user_id,reference) values (uid,trim(transfer_reference)) returning id into existing;
  return existing;
end $$;

create function public.pending_payments() returns table(id uuid,username text,email text,reference text,submitted_at timestamptz)
language plpgsql stable security definer set search_path='' as $$
begin
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'forbidden'; end if;
  return query select r.id,p.username,u.email::text,r.reference,r.submitted_at from public.payment_requests r
    join public.profiles p on p.id=r.user_id join auth.users u on u.id=r.user_id
    where r.status='pending' order by r.submitted_at,r.id limit 100;
end $$;

create function public.review_payment(request_id uuid, approve boolean, expires_at timestamptz default null) returns void
language plpgsql security definer set search_path='' as $$
declare r public.payment_requests;
begin
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'forbidden'; end if;
  select * into strict r from public.payment_requests where id=request_id for update;
  if r.user_id=auth.uid() then raise exception 'self_review'; end if;
  if approve is null then raise exception 'invalid_decision'; end if;
  if r.status=(case when approve then 'approved' else 'rejected' end) then return; end if;
  if r.status<>'pending' then raise exception 'already_reviewed'; end if;
  if approve and (expires_at is null or not isfinite(expires_at) or expires_at<=now()) then raise exception 'invalid_expiry'; end if;
  update public.payment_requests set status=case when approve then 'approved' else 'rejected' end,
    reviewer=auth.uid(),reviewed_at=now(),valid_until=case when approve then expires_at end where id=r.id;
  if approve then
    -- Only GoTrue's server-managed app metadata is used for returning offline players.
    update auth.users set raw_app_meta_data=coalesce(raw_app_meta_data,'{}') || jsonb_build_object('shatar_paid_until',expires_at) where id=r.user_id;
  end if;
exception when unique_violation then raise exception 'reference_used';
end $$;

revoke execute on function public.activate_plus() from public,anon,authenticated;
revoke all on function public.paid_until(),public.request_payment(text),public.pending_payments(),public.review_payment(uuid,boolean,timestamptz) from public,anon,authenticated;
grant execute on function public.paid_until(),public.request_payment(text),public.pending_payments(),public.review_payment(uuid,boolean,timestamptz) to authenticated;

create schema shatar_billing;
revoke all on schema shatar_billing from public,anon,authenticated;
create function shatar_billing.require_access() returns void language plpgsql stable set search_path='' as $$
begin
  if public.paid_until() is null then raise exception 'payment_required'; end if;
end $$;

-- Keep the earlier RPC signatures and game rules. Only gated entry points remain public.
alter function public.puzzle_state(uuid,boolean) set schema shatar_billing;
alter function public.puzzle_move(uuid,integer,text) set schema shatar_billing;
alter function public.puzzle_turn(uuid,bigint,text) set schema shatar_billing;
alter function public.game_action(uuid,text) set schema shatar_billing;
alter function public.join_queue(integer) set schema shatar_billing;

create function public.puzzle_state(attempt uuid,show_hint boolean default false) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin perform shatar_billing.require_access(); return shatar_billing.puzzle_state(attempt,show_hint); end $$;
create function public.puzzle_move(attempt uuid,expected_cursor integer,move_uci text) returns jsonb
language plpgsql security definer set search_path='' as $$
begin perform shatar_billing.require_access(); return shatar_billing.puzzle_move(attempt,expected_cursor,move_uci); end $$;
create function public.puzzle_turn(attempt uuid,expected_revision bigint,move_uci text default null) returns jsonb
language plpgsql security definer set search_path='' as $$
begin perform shatar_billing.require_access(); return shatar_billing.puzzle_turn(attempt,expected_revision,move_uci); end $$;
create function public.game_action(gid uuid,action text) returns void
language plpgsql security definer set search_path='' as $$
begin perform shatar_billing.require_access(); perform shatar_billing.game_action(gid,action); end $$;
create function public.join_queue(seconds integer) returns uuid language plpgsql security definer set search_path='' as $$
begin
  perform shatar_billing.require_access();
  perform pg_advisory_xact_lock(73624190);
  delete from public.queue q where not exists (
    select 1 from public.payment_requests r where r.user_id=q.user_id and r.status='approved' and r.valid_until>now());
  return shatar_billing.join_queue(seconds);
end $$;
revoke all on all functions in schema shatar_billing from public,anon,authenticated;
revoke all on function public.puzzle_state(uuid,boolean),public.puzzle_move(uuid,integer,text),public.puzzle_turn(uuid,bigint,text),public.game_action(uuid,text),public.join_queue(integer) from public,anon,authenticated;
grant execute on function public.puzzle_state(uuid,boolean),public.puzzle_move(uuid,integer,text),public.puzzle_turn(uuid,bigint,text),public.game_action(uuid,text),public.join_queue(integer) to authenticated;

-- game_snapshot and the Edge Function read the games policy before accepting a move.
create policy paid_games on public.games as restrictive for select to authenticated using ((select public.paid_until()) is not null);
create policy paid_moves on public.moves as restrictive for select to authenticated using ((select public.paid_until()) is not null);
create policy paid_attempts on public.puzzle_attempts as restrictive for select to authenticated using ((select public.paid_until()) is not null);
create policy paid_analyses on public.analyses as restrictive for all to authenticated
 using ((select public.paid_until()) is not null) with check ((select public.paid_until()) is not null);

create or replace function public.consume_quota(kind text) returns table(allowed boolean,remaining integer,ticket uuid)
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); puzzle_key text; today date:=(now() at time zone 'Asia/Ulaanbaatar')::date;
begin
  if uid is null then raise exception 'unauthorized'; end if;
  if kind is null or kind not in ('puzzle','analysis') then raise exception 'invalid_kind'; end if;
  if public.paid_until() is null then return query select false,0,null::uuid; return; end if;
  perform 1 from public.profiles where id=uid for update;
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
  allowed:=true; remaining:=null; return next;
end $$;
