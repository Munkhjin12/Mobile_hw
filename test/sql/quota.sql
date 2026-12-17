-- Run with seeded local Supabase as postgres. All fixtures roll back.
begin;
insert into auth.users(id,raw_user_meta_data) values
 ('45051f77-a98d-4dba-a110-93cb9f902d17','{}'),('aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099','{}');
update public.profiles set is_admin=true where id='aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099';
update public.profiles set is_plus=true where id='45051f77-a98d-4dba-a110-93cb9f902d17';
-- 009: дараагийн бодлогыг нээхийн тулд одоогийнхыг бодсон болгоно.
create function pg_temp.solve(t uuid) returns void language plpgsql security definer as $$
begin update public.puzzle_attempts set status='solved' where id=t; end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','45051f77-a98d-4dba-a110-93cb9f902d17',true);
do $$
declare req uuid; t record; n integer;
begin
  -- Freemium: free account gets 5 puzzles and 1 analysis per Ulaanbaatar day.
  for n in 1..5 loop
    select * into strict t from public.consume_quota('puzzle');
    assert t.allowed and t.remaining=5-n and t.ticket is not null;
    perform pg_temp.solve(t.ticket);
  end loop;
  select * into strict t from public.consume_quota('puzzle');
  assert not t.allowed and t.remaining=0 and t.ticket is null;
  assert (select allowed from public.consume_quota('analysis'));
  assert not (select allowed from public.consume_quota('analysis'));
  assert not has_function_privilege(current_user,'public.activate_plus()','execute');
  assert not has_schema_privilege(current_user,'shatar_billing','usage');
  req:=public.request_payment('quota-fixture');
  assert public.request_payment('quota-fixture')=req;
  assert public.paid_until() is null;
  perform public.join_queue(300);
  perform public.leave_queue();
  begin perform public.review_payment(req,true,now()+interval '1 day'); raise exception 'review succeeded';
  exception when raise_exception then if sqlerrm<>'forbidden' then raise; end if; end;
  begin perform public.pending_payments(); raise exception 'inbox visible';
  exception when raise_exception then if sqlerrm<>'forbidden' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub','aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099',true);
do $$
declare req uuid:=(select id from public.pending_payments() where reference='quota-fixture');
begin
 assert req is not null and not exists(select 1 from public.payment_requests);
 perform public.review_payment(req,false);
end $$;
select set_config('request.jwt.claim.sub','45051f77-a98d-4dba-a110-93cb9f902d17',true);
select public.request_payment('quota-fixture-corrected');
select set_config('request.jwt.claim.sub','aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099',true);
do $$
declare req uuid:=(select id from public.pending_payments() where reference='quota-fixture-corrected');
begin
 perform public.review_payment(req,true,now()+interval '1 day');
 perform public.review_payment(req,true,now()+interval '1 day');
end $$;
select set_config('request.jwt.claim.sub','45051f77-a98d-4dba-a110-93cb9f902d17',true);
do $$
declare n integer; t record;
begin
 assert public.paid_until()>now();
 for n in 1..5 loop
   select * into strict t from public.consume_quota('puzzle');
   assert t.allowed and t.remaining is null and t.ticket is not null;
   perform pg_temp.solve(t.ticket);
 end loop;
 for n in 1..2 loop
   assert (select allowed from public.consume_quota('analysis'));
 end loop;
 assert exists(select 1 from public.usage_daily where day=(now() at time zone 'Asia/Ulaanbaatar')::date and puzzle=10 and analysis=3);
 perform public.join_queue(300);
end $$;
reset role;
update public.payment_requests set valid_until=now()-interval '1 second' where reference='quota-fixture-corrected';
set local role authenticated;
do $$ begin
 assert public.paid_until() is null;
 assert not (select allowed from public.consume_quota('analysis'));
 assert (select count(*) from public.analyses)=3;
end $$;
rollback;
