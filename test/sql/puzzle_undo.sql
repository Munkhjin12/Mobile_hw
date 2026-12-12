-- Local database only. Fixture and attempts roll back together.
begin;
insert into auth.users(id,raw_user_meta_data) values
 ('13000000-0000-4000-a000-000000000001','{}'),('13000000-0000-4000-a000-000000000002','{}');
insert into public.puzzles(id,fen,moves,rating)
 values('undo-fixture','rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
 array['e2e4','e7e5','g1f3','b8c6','f1b5','a7a6'],1000);
insert into public.puzzle_attempts(id,user_id,puzzle_id) values
 ('13000000-0000-4000-a000-000000000003','13000000-0000-4000-a000-000000000001','undo-fixture');
insert into public.payment_requests(user_id,reference,status,reviewed_at,valid_until)
 select id,id::text,'approved',now(),now()+interval '1 day' from public.profiles where id in
 ('13000000-0000-4000-a000-000000000001','13000000-0000-4000-a000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub','13000000-0000-4000-a000-000000000001',true);
do $$
declare id constant uuid:='13000000-0000-4000-a000-000000000003'; s jsonb;
begin
 s:=public.puzzle_turn(id,0); assert s->>'revision'='0' and jsonb_array_length(s->'played')=1;
 s:=public.puzzle_turn(id,0,'e7e5'); assert s->>'revision'='1' and jsonb_array_length(s->'played')=3;
 s:=public.puzzle_turn(id,1); assert s->>'revision'='2' and jsonb_array_length(s->'played')=1;
 s:=public.puzzle_turn(id,0,'e7e5'); assert s->>'revision'='2' and jsonb_array_length(s->'played')=1;
 s:=public.puzzle_turn(id,2,'c7c5'); assert s->>'status'='failed';
 s:=public.puzzle_turn(id,3); assert s->>'status'='active' and jsonb_array_length(s->'played')=1;
 s:=public.puzzle_turn(id,4,'e7e5'); s:=public.puzzle_turn(id,5,'b8c6');
 s:=public.puzzle_turn(id,6,'a7a6'); assert s->>'status'='solved' and jsonb_array_length(s->'played')=6;
 s:=public.puzzle_turn(id,7); assert s->>'revision'='8' and s->>'status'='active' and jsonb_array_length(s->'played')=5;
 s:=public.puzzle_turn(id,7); assert s->>'revision'='8' and jsonb_array_length(s->'played')=5;
 s:=public.puzzle_turn(id,8,'a7a6'); assert s->>'status'='solved';
 assert not exists(select 1 from public.usage_daily);
end $$;
select set_config('request.jwt.claim.sub','13000000-0000-4000-a000-000000000002',true);
do $$
begin
 perform public.puzzle_turn('13000000-0000-4000-a000-000000000003',9);
 raise exception 'cross-account undo succeeded';
exception when no_data_found then null;
end $$;
rollback;
