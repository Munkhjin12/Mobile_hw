-- Тоглогчийн ID, хайлт, найзын хүсэлт ба эрх. Бүх өөрчлөлт буцна.
begin;
insert into auth.users(id,raw_user_meta_data) values
 ('f1000000-0000-4000-a000-000000000001','{"username":"Өлзий-Орших"}'),
 ('f1000000-0000-4000-a000-000000000002','{"username":"ӨЛЗИЙ"}'),
 ('f1000000-0000-4000-a000-000000000003','{"username":"өлзий"}'),
 ('f1000000-0000-4000-a000-000000000004','{"username":"Өлзий админ"}');
update public.profiles set is_admin=true where id='f1000000-0000-4000-a000-000000000004';
create temp table codes as select right(id::text,1)::int n,player_code c from public.profiles where id::text like 'f1000000%';
grant select on codes to authenticated;
create function pg_temp.code(i int) returns text language sql as 'select c from codes where n=i';

set local role authenticated;
select set_config('request.jwt.claim.sub','f1000000-0000-4000-a000-000000000001',true);
do $$
declare r record;
begin
 assert (select count(distinct c) from codes)=4 and (select bool_and(c ~ '^[2-9A-HJKMNP-Z]{8}$') from codes);
 begin update public.profiles set player_code='AAAAAAAA'; raise exception 'code changed'; exception when insufficient_privilege then null; end;
 -- Яг ID-аар, жижиг үсэг, зайтай бичсэн ч олно. Хэсэгчилсэн ID олохгүй.
 assert (select count(*) from public.find_players(lower(pg_temp.code(2)),true))=1;
 assert (select count(*) from public.find_players(' '||left(pg_temp.code(2),4)||' '||right(pg_temp.code(2),4),true))=1;
 begin perform public.find_players(left(pg_temp.code(2),5),true); raise exception 'found'; exception when raise_exception then assert sqlerrm='invalid_search'; end;
 -- Кирилл нэр том, жижиг үсэг ялгахгүй. Өөрийгөө, админыг харуулахгүй.
 assert (select array_agg(player_code order by player_code) from public.find_players('лЗИй',false) where player_code in (select c from codes))
   =(select array_agg(c order by c) from codes where n in (2,3));
 assert not exists(select 1 from public.find_players('%%',false)) and not exists(select 1 from public.find_players('__',false));
 begin perform public.find_players('ө',false); raise exception 'found'; exception when raise_exception then assert sqlerrm='invalid_search'; end;

 -- Өөртөө, байхгүй хүнд, админд, давхар хүсэлт.
 begin perform public.friend_request(pg_temp.code(1)); raise exception 'sent'; exception when raise_exception then assert sqlerrm='self_request'; end;
 begin perform public.friend_request('22222222'); raise exception 'sent'; exception when raise_exception then assert sqlerrm='player_missing'; end;
 begin perform public.friend_request(pg_temp.code(4)); raise exception 'sent'; exception when raise_exception then assert sqlerrm='player_missing'; end;
 assert public.friend_request(pg_temp.code(2))='pending';
 begin perform public.friend_request(pg_temp.code(2)); raise exception 'sent'; exception when raise_exception then assert sqlerrm='already_requested'; end;
 -- Илгээгч өөрөө зөвшөөрч чадахгүй.
 begin perform public.friend_respond(pg_temp.code(2),true); raise exception 'accepted'; exception when raise_exception then assert sqlerrm='request_missing'; end;
 assert (select relation from public.friend_list())='outgoing';
 begin insert into public.friendships values('f1000000-0000-4000-a000-000000000001','f1000000-0000-4000-a000-000000000003','f1000000-0000-4000-a000-000000000003','accepted',now(),now());
  raise exception 'direct insert'; exception when insufficient_privilege then null; end;
end $$;
-- Гуравдагч хүн хүсэлтийг харахгүй, өөрчлөхгүй.
select set_config('request.jwt.claim.sub','f1000000-0000-4000-a000-000000000003',true);
do $$ begin
 assert not exists(select 1 from public.friend_list()) and not exists(select 1 from public.friendships);
 begin perform public.friend_respond(pg_temp.code(1),true); raise exception 'accepted'; exception when raise_exception then assert sqlerrm='request_missing'; end;
end $$;
-- Хүлээн авагч татгалзана, дараа нь эсрэг талаас илгээхэд нэг мөр үүснэ.
select set_config('request.jwt.claim.sub','f1000000-0000-4000-a000-000000000002',true);
do $$ begin
 assert (select relation from public.friend_list())='incoming';
 perform public.friend_respond(pg_temp.code(1),false);
 assert not exists(select 1 from public.friend_list());
 assert public.friend_request(pg_temp.code(1))='pending';
 perform public.friend_cancel(pg_temp.code(1));
 assert not exists(select 1 from public.friend_list());
 assert public.friend_request(pg_temp.code(1))='pending';
end $$;
-- Хоёр талаас хүсэлт илгээвэл шууд найз болно.
select set_config('request.jwt.claim.sub','f1000000-0000-4000-a000-000000000001',true);
do $$ begin
 assert public.friend_request(pg_temp.code(2))='accepted';
 assert (select relation from public.friend_list())='friend' and (select count(*) from public.friendships)=1;
 begin perform public.friend_request(pg_temp.code(2)); raise exception 'sent'; exception when raise_exception then assert sqlerrm='already_friends'; end;
end $$;
select set_config('request.jwt.claim.sub','f1000000-0000-4000-a000-000000000002',true);
do $$ begin
 assert (select relation='friend' and player_code=pg_temp.code(1) from public.friend_list());
 perform public.friend_remove(pg_temp.code(1));
 assert not exists(select 1 from public.friend_list());
end $$;
-- Минутад 30 хайлт.
do $$ declare i int; begin
 for i in 1..30 loop perform public.find_players('өлзий',false); end loop;
 begin perform public.find_players('өлзий',false); raise exception 'unlimited'; exception when raise_exception then assert sqlerrm='search_limit'; end;
end $$;
do $$ begin
 assert not has_function_privilege('anon','public.find_players(text,boolean)','execute');
 assert not has_function_privilege('anon','public.friend_list()','execute');
end $$;
select set_config('request.jwt.claim.sub','',true);
do $$ begin perform public.friend_list(); raise exception 'listed'; exception when raise_exception then assert sqlerrm='unauthorized'; end $$;
rollback;
