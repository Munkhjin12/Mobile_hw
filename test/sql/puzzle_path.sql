-- Бодлогын дараалал, ахиц, эрх. Бүх өөрчлөлт буцна. Локал сан дээр postgres эрхээр ажиллуулна.
begin;
insert into auth.users(id,raw_user_meta_data) values
 ('a1000000-0000-4000-a000-000000000001','{}'),('a1000000-0000-4000-a000-000000000002','{}'),
 ('a1000000-0000-4000-a000-000000000003','{}');
update public.profiles set is_admin=true where id='a1000000-0000-4000-a000-000000000003';

-- Дугаар 1-ээс тасралтгүй, давхардалгүй.
do $$ begin
 assert (select count(*)=max(number) and count(distinct number)=count(*) and min(number)=1 from public.puzzles);
end $$;

create function pg_temp.solve(t uuid) returns void language plpgsql security definer as $$
begin update public.puzzle_attempts set status='solved' where id=t; end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','a1000000-0000-4000-a000-000000000001',true);
do $$
declare p jsonb; t record; first uuid; n integer; s jsonb;
begin
 p:=public.puzzle_path();
 assert p->>'next'='1' and p->>'remaining'='5' and not (p->>'resume')::boolean;
 assert jsonb_array_length(p->'items')>=500;
 -- Жагсаалт хариу, FEN, ID агуулахгүй.
 assert (select array_agg(k order by k) from jsonb_object_keys(p->'items'->0) k)=array['number','rating','state'];
 assert p->'items'->0->>'state'='open' and p->'items'->1->>'state'='locked';
 begin perform 1 from public.puzzles; raise exception 'puzzles readable'; exception when insufficient_privilege then null; end;
 begin insert into public.puzzle_progress values(auth.uid(),'00008'); raise exception 'progress writable'; exception when insufficient_privilege then null; end;

 -- Түгжээтэй, байхгүй дугаар.
 begin perform public.open_puzzle(2); raise exception 'opened'; exception when raise_exception then assert sqlerrm='puzzle_locked'; end;
 begin perform public.open_puzzle(99999); raise exception 'opened'; exception when raise_exception then assert sqlerrm='puzzle_missing'; end;

 -- Дахин нээхэд ижил оролдлого, эрх нэг л удаа хасагдана.
 select * into t from public.open_puzzle(1); first:=t.ticket;
 assert t.allowed and t.remaining=4;
 select * into t from public.open_puzzle(null); assert t.ticket=first and t.remaining=4;
 select * into t from public.consume_quota('puzzle'); assert t.ticket=first and t.remaining=4;
 assert (public.puzzle_path()->>'resume')::boolean;

 -- Буруу нүүдэл дараагийнхыг нээхгүй, нээлттэй оролдлого эрх хасахгүй.
 s:=public.puzzle_state(first); assert s->>'number'='1' and not s ? 'moves';
 s:=public.puzzle_turn(first,(s->>'revision')::bigint,'a1a1'); assert s->>'status'='failed';
 select * into t from public.open_puzzle(1); assert t.ticket=first and t.remaining=4;
 begin perform public.open_puzzle(2); raise exception 'opened'; exception when raise_exception then assert sqlerrm='puzzle_locked'; end;

 perform pg_temp.solve(first);
 p:=public.puzzle_path(); assert p->>'next'='2' and p->'items'->0->>'state'='solved' and p->'items'->1->>'state'='open';
 -- Бодсоныг давтахад эрх хасахгүй, ахиц хэвээр.
 select * into t from public.open_puzzle(1); assert t.ticket=first and t.remaining=4;
 assert public.puzzle_state(first)->>'status'='active' and public.puzzle_path()->>'next'='2';

 -- Өдрийн 5 эрх.
 for n in 2..5 loop
  select * into t from public.open_puzzle(n); assert t.allowed and t.remaining=5-n; perform pg_temp.solve(t.ticket);
 end loop;
 select * into t from public.open_puzzle(null); assert not t.allowed and t.remaining=0 and t.ticket is null;
 select * into t from public.open_puzzle(3); assert t.allowed; -- давталт нээлттэй
end $$;

-- Premium үед хязгааргүй.
reset role;
insert into public.payment_requests(user_id,reference,status,reviewed_at,valid_until)
 values('a1000000-0000-4000-a000-000000000001','path-fixture','approved',now(),now()+interval '1 day');
-- Өчигдрийн хэрэглээ өнөөдрийн эрхэд нөлөөлөхгүй.
insert into public.usage_daily(user_id,day,puzzle,analysis) values
 ('a1000000-0000-4000-a000-000000000002',(now() at time zone 'Asia/Ulaanbaatar')::date-1,5,1);
set local role authenticated;
do $$ declare t record; begin
 select * into t from public.open_puzzle(6); assert t.allowed and t.remaining is null;
 assert (public.puzzle_path()->>'premium')::boolean and public.puzzle_path()->'remaining'='null'::jsonb;
end $$;

-- Өөр хэрэглэгчийн ахиц, оролдлого тусдаа.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-a000-000000000002',true);
do $$ declare t record; begin
 assert public.puzzle_path()->>'next'='1' and public.puzzle_path()->>'remaining'='5';
 assert not exists(select 1 from public.puzzle_progress) and not exists(select 1 from public.puzzle_attempts);
 assert not has_function_privilege('authenticated','public.commit_valid_puzzle(uuid,text,text[],integer,text[])','execute');
 assert not has_function_privilege('authenticated','public.admin_add_puzzle(text,text[],integer,text[])','execute');
 assert not has_function_privilege('anon','public.puzzle_path()','execute');
end $$;
-- Админ данс бодлого бодохгүй.
select set_config('request.jwt.claim.sub','a1000000-0000-4000-a000-000000000003',true);
do $$ begin perform public.open_puzzle(1); raise exception 'opened'; exception when raise_exception then assert sqlerrm='admin_account'; end $$;

-- Админы бодлого төгсгөлд орж, давхар илгээхэд нэг л мөр үүснэ.
reset role;
do $$
declare a constant uuid:='a1000000-0000-4000-a000-000000000003'; r jsonb; top integer:=(select max(number) from public.puzzles);
begin
 r:=public.commit_valid_puzzle(a,'6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 0 1',array['a2a8','b1a1'],400,array['мад']);
 assert (r->>'created')::boolean and (r->>'number')::integer=top+1;
 r:=public.commit_valid_puzzle(a,'6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 5 9',array['a2a8','b1a1'],400,'{}');
 assert not (r->>'created')::boolean and (r->>'number')::integer=top+1;
 begin perform public.commit_valid_puzzle('a1000000-0000-4000-a000-000000000001','x',array['a2a8','b1a1'],400,'{}');
  raise exception 'saved'; exception when raise_exception then assert sqlerrm='forbidden'; end;
end $$;
rollback;
