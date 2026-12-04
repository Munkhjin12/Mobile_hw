-- Run on local Supabase as postgres. All changes roll back.
begin;
insert into auth.users(id, raw_user_meta_data) values
 ('45051f77-a98d-4dba-a110-93cb9f902d17','{"username":"Квотын тест"}'),
 ('aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099','{"username":"Нөгөө тоглогч"}');
set local role authenticated;
select set_config('request.jwt.claim.sub','45051f77-a98d-4dba-a110-93cb9f902d17',true);
do $$
declare t record; n integer; ub_date date := (now() at time zone 'Asia/Ulaanbaatar')::date;
begin
 for n in reverse 2..0 loop
  select * into strict t from public.consume_quota('puzzle');
  if t.allowed is distinct from true or t.remaining is distinct from n or t.ticket is null then
   raise exception 'unexpected puzzle allocation';
  end if;
 end loop;
 select * into strict t from public.consume_quota('puzzle');
 if t.allowed or t.remaining<>0 or t.ticket is not null then raise exception 'puzzle cap'; end if;
 select * into strict t from public.consume_quota('analysis');
 if not t.allowed or t.remaining<>0 or t.ticket is null then raise exception 'first analysis'; end if;
 select * into strict t from public.consume_quota('analysis');
 if t.allowed then raise exception 'analysis cap'; end if;
 if not exists(select 1 from public.usage_daily where day=ub_date and puzzle=3 and analysis=1) then raise exception 'daily usage'; end if;
 perform public.activate_plus();
 select * into strict t from public.consume_quota('puzzle');
 if not t.allowed or t.remaining is not null then raise exception 'Plus quota'; end if;
end $$;
select set_config('request.jwt.claim.sub','aeabf5ce-6607-4cc6-a5e0-3b2fe9fe0099',true);
do $$
begin
 if exists(select 1 from public.usage_daily) then raise exception 'cross-user usage'; end if;
 if not (select allowed from public.consume_quota('analysis')) then raise exception 'independent quota'; end if;
end $$;
rollback;
