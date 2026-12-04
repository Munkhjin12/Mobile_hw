create function public.consume_quota(kind text) returns table(allowed boolean, remaining integer, ticket uuid)
language plpgsql security definer set search_path='' as $$
declare
 uid uuid := auth.uid(); today date; paid boolean;
 used integer; cap integer; puzzle_key text;
begin
 if uid is null then raise exception 'unauthorized'; end if;
 if kind is null or kind not in ('puzzle','analysis') then raise exception 'invalid_kind'; end if;
 select is_plus into strict paid from public.profiles where id=uid for update;
 today := (clock_timestamp() at time zone 'Asia/Ulaanbaatar')::date;
 cap := case when kind='puzzle' then 3 else 1 end;
 insert into public.usage_daily(user_id,day) values(uid,today) on conflict do nothing;
 select case when kind='puzzle' then u.puzzle else u.analysis end into used from public.usage_daily u where u.user_id=uid and day=today;
 if not paid and used>=cap then return query select false,0,null::uuid; return; end if;
 if kind='puzzle' then
  select p.id into puzzle_key from public.puzzles p
  order by exists(select 1 from public.puzzle_attempts a where a.user_id=uid and a.puzzle_id=p.id),random() limit 1;
  if puzzle_key is null then raise exception 'no_puzzles'; end if;
  insert into public.puzzle_attempts(user_id,puzzle_id) values(uid,puzzle_key) returning id into ticket;
 else
  insert into public.analyses(user_id) values(uid) returning id into ticket;
 end if;
 update public.usage_daily u set puzzle=u.puzzle+(kind='puzzle')::int,analysis=u.analysis+(kind='analysis')::int where u.user_id=uid and day=today;
 allowed:=true; remaining:=case when paid then null else cap-used-1 end; return next;
end $$;

create function public.puzzle_state(attempt uuid, show_hint boolean default false) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',a.id,'fen',p.fen,'played',p.moves[1:a.cursor],'rating',p.rating,'status',a.status,
 'hint',case when show_hint and a.status='active' then left(p.moves[a.cursor+1],2) end)
 from public.puzzle_attempts a join public.puzzles p on p.id=a.puzzle_id where a.id=attempt and a.user_id=auth.uid();
$$;
create function public.puzzle_move(attempt uuid,expected_cursor integer,move_uci text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a public.puzzle_attempts; line text[]; n integer;
begin
 select * into strict a from public.puzzle_attempts where id=attempt and user_id=auth.uid() for update;
 if a.status='active' and a.cursor=expected_cursor then
  select moves into line from public.puzzles where id=a.puzzle_id;
  if line[a.cursor+1]<>move_uci or move_uci is null then
   update public.puzzle_attempts set status='failed' where id=attempt;
  else
   n:=least(a.cursor+2,cardinality(line));
   update public.puzzle_attempts set cursor=n,status=case when n=cardinality(line) then 'solved' else 'active' end where id=attempt;
  end if;
 end if;
 return public.puzzle_state(attempt,false);
end $$;
create function public.admin_add_puzzle(position_fen text,line text[],difficulty integer,tags text[]) returns text
language plpgsql security definer set search_path='' as $$
declare pid text:=gen_random_uuid()::text;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and is_admin) then raise exception 'forbidden'; end if;
 if cardinality(line)<2 or cardinality(line)%2<>0 or exists(select 1 from unnest(line) m where m !~ '^[a-h][1-8][a-h][1-8][qrbn]?$') then raise exception 'invalid_line'; end if;
 insert into public.puzzles(id,fen,moves,rating,themes) values(pid,position_fen,line,difficulty,tags);return pid;
end $$;
revoke execute on function public.consume_quota(text),public.puzzle_state(uuid,boolean),public.puzzle_move(uuid,integer,text),public.admin_add_puzzle(text,text[],integer,text[]) from public,anon,authenticated;
grant execute on function public.consume_quota(text),public.puzzle_state(uuid,boolean),public.puzzle_move(uuid,integer,text),public.admin_add_puzzle(text,text[],integer,text[]) to authenticated;
