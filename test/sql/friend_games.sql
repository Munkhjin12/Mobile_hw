-- Найзын урилга: эрх, хугацаа, эсрэг санал, рейтинггүй өрөг. Бүх өөрчлөлт буцна.
begin;
insert into auth.users(id,raw_user_meta_data) values
 ('f2000000-0000-4000-a000-000000000001','{"username":"Нэг"}'),
 ('f2000000-0000-4000-a000-000000000002','{"username":"Хоёр"}'),
 ('f2000000-0000-4000-a000-000000000003','{"username":"Гурав"}');
create temp table codes as select right(id::text,1)::int n,id,player_code c from public.profiles where id::text like 'f2000000%';
grant select on codes to authenticated;
create function pg_temp.code(i int) returns text language sql as 'select c from codes where n=i';
create function pg_temp.login(i int) returns void language sql as
 $$ select set_config('request.jwt.claim.sub',(select id::text from codes where n=i),true) $$;
create function pg_temp.fails(q text,why text) returns void language plpgsql as $$
begin execute q; raise exception 'allowed: %',q;
exception when raise_exception then assert sqlerrm=why, sqlerrm; end $$;

set local role authenticated;
do $$
declare gid uuid; s jsonb;
begin
 -- Найз биш хүнийг урихгүй.
 perform pg_temp.login(1);
 perform pg_temp.fails($q$select public.friend_challenge(pg_temp.code(2),10)$q$,'not_friends');
 perform public.friend_request(pg_temp.code(2));
 perform pg_temp.fails($q$select public.friend_challenge(pg_temp.code(2),10)$q$,'not_friends');
 perform pg_temp.login(2); perform public.friend_respond(pg_temp.code(1),true);

 -- Зөвхөн 3, 5, 10, 15, 30 минут.
 perform pg_temp.login(1);
 perform pg_temp.fails($q$select public.friend_challenge(pg_temp.code(2),0)$q$,'invalid_minutes');
 perform pg_temp.fails($q$select public.friend_challenge(pg_temp.code(2),7)$q$,'invalid_minutes');
 assert public.friend_challenge(pg_temp.code(2),10) is null;
 assert public.challenge_state(pg_temp.code(2))->>'status'='waiting';
 assert not exists(select 1 from public.challenge_inbox());
 -- Илгээгч өөрийнхөө урилгыг зөвшөөрч чадахгүй.
 perform pg_temp.fails($q$select public.challenge_accept(pg_temp.code(2),10)$q$,'challenge_missing');
 begin perform 1 from public.challenges; raise exception 'read'; exception when insufficient_privilege then null; end;

 -- Гуравдагч хүн харахгүй, зөвшөөрөхгүй.
 perform pg_temp.login(3);
 assert not exists(select 1 from public.challenge_inbox());
 perform pg_temp.fails($q$select public.challenge_accept(pg_temp.code(1),10)$q$,'challenge_missing');

 -- Татгалзах.
 perform pg_temp.login(2);
 assert (select minutes=10 and username='Нэг' from public.challenge_inbox());
 assert public.challenge_close(pg_temp.code(1)) is null;
 perform pg_temp.login(1);
 assert public.challenge_state(pg_temp.code(2))->>'status'='gone';

 -- Эсрэг санал, дараа нь зөвшөөрөл.
 perform public.friend_challenge(pg_temp.code(2),10);
 perform pg_temp.login(2);
 perform pg_temp.fails($q$select public.challenge_accept(pg_temp.code(1),5)$q$,'challenge_missing');
 assert public.friend_challenge(pg_temp.code(1),15) is null;
 perform pg_temp.login(1);
 s:=public.challenge_state(pg_temp.code(2));
 assert s->>'status'='counter' and (s->>'minutes')::int=15;
 gid:=public.challenge_accept(pg_temp.code(2),15);
 assert gid is not null and public.challenge_accept(pg_temp.code(2),15)=gid;
 assert (select control=900 and white_ms=900000 and black_ms=900000 and not rated from public.games where id=gid);
 perform pg_temp.login(2);
 assert public.challenge_state(pg_temp.code(1))->>'game'=gid::text;
 assert public.challenge_close(pg_temp.code(1))=gid;
 perform pg_temp.fails($q$select public.friend_challenge(pg_temp.code(1),5)$q$,'in_game');

 -- Рейтинг өөрчлөгдөхгүй.
 perform public.game_action(gid,'resign');
 assert (select finished_at is not null and reason='resign' and rating_delta is null from public.games where id=gid);
 assert (select rating from public.profiles where id=auth.uid())=1200;

 -- Хоёулаа ижил хугацаагаар урьвал шууд эхэлнэ.
 assert public.friend_challenge(pg_temp.code(1),3) is null;
 perform pg_temp.login(1);
 assert public.friend_challenge(pg_temp.code(2),3) is not null;
end $$;
reset role;
-- Өөр хүнтэй тоглож буй найз, хугацаа нь дууссан урилга, найзаас хасах.
update public.games set finished_at=now(),reason='agreement' where white_id in (select id from codes) and finished_at is null;
set local role authenticated;
do $$ begin perform pg_temp.login(1); assert public.friend_challenge(pg_temp.code(2),5) is null; end $$;
reset role;
update public.challenges set heartbeat=now()-interval '36 seconds';
set local role authenticated;
do $$ begin
 perform pg_temp.login(2);
 assert not exists(select 1 from public.challenge_inbox());
 perform pg_temp.fails($q$select public.challenge_accept(pg_temp.code(1),5)$q$,'challenge_missing');
 perform public.friend_remove(pg_temp.code(1));
end $$;
reset role;
do $$ begin
 assert not exists(select 1 from public.challenges c join codes k on k.id=c.low);
 assert not has_function_privilege('anon','public.friend_challenge(text,integer)','execute');
 assert not has_function_privilege('authenticated','shatar_billing.start_challenge(public.challenges)','execute');
end $$;
rollback;
