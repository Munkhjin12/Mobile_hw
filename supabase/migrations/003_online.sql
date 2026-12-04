-- All game transitions lock one games row. Only the move validator can commit a ply.
create function public.join_queue(seconds integer) returns uuid language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); me public.profiles; rival public.profiles; gid uuid; w public.profiles; b public.profiles;
begin
 if uid is null or seconds is null or seconds not in (180,300,600) then raise exception 'invalid_request'; end if;
 perform pg_advisory_xact_lock(73624190);
 select id into gid from public.games where finished_at is null and uid in (white_id,black_id) limit 1;
 if gid is not null then return gid; end if;
 select * into strict me from public.profiles where id=uid;
 delete from public.queue where heartbeat<clock_timestamp()-interval '35 seconds';
 select p.* into rival from public.queue q join public.profiles p on p.id=q.user_id
 where q.control=seconds and q.user_id<>uid order by abs(p.rating-me.rating),q.joined_at,q.user_id limit 1;
 if not found then
  insert into public.queue(user_id,control) values(uid,seconds) on conflict(user_id) do update
   set control=excluded.control,heartbeat=clock_timestamp(),
   joined_at=case when public.queue.control=excluded.control then public.queue.joined_at else clock_timestamp() end;
  return null;
 end if;
 delete from public.queue where user_id in (uid,rival.id);
 if random()<0.5 then w:=me;b:=rival;else w:=rival;b:=me;end if;
 insert into public.games(white_id,black_id,white_name,black_name,control,white_ms,black_ms,turn_started_at)
 values(w.id,b.id,w.username,b.username,seconds,seconds*1000,seconds*1000,clock_timestamp()) returning id into gid;
 return gid;
end $$;
create function public.leave_queue() returns uuid language plpgsql security definer set search_path='' as $$
declare gid uuid;
begin
 perform pg_advisory_xact_lock(73624190);
 delete from public.queue where user_id=auth.uid();
 select id into gid from public.games where finished_at is null and auth.uid() in (white_id,black_id) limit 1;
 return gid;
end $$;
create function public.clock_left(g public.games, at_time timestamptz) returns bigint language sql immutable set search_path='' as $$
 select greatest(0,(case when g.turn='w' then g.white_ms else g.black_ms end)
 -greatest(0,floor(extract(epoch from (at_time-g.turn_started_at))*1000)::bigint));
$$;

-- The caller holds the game lock and has already frozen the active clock.
create function public.finish_game(gid uuid,why text,victor text,at_time timestamptz) returns void
language plpgsql security definer set search_path='' as $$
declare g public.games; wr integer; br integer; delta integer; actual numeric;
begin
 update public.games set reason=why,winner=victor,finished_at=at_time,draw_from=null
 where id=gid and finished_at is null returning * into g;
 if not found then return; end if;
 perform id from public.profiles where id in (g.white_id,g.black_id) order by id for update;
 select rating into wr from public.profiles where id=g.white_id;
 select rating into br from public.profiles where id=g.black_id;
 actual:=case victor when 'w' then 1 when 'b' then 0 else 0.5 end;
 delta:=round(32*(actual-1/(1+power(10::numeric,(br-wr)/400.0))))::integer;
 update public.profiles set rating=rating+case when id=g.white_id then delta else -delta end where id in(g.white_id,g.black_id);
end $$;
create function public.flag_if_due(g public.games,at_time timestamptz) returns boolean language plpgsql security definer set search_path='' as $$
begin
 if g.finished_at is not null or public.clock_left(g,at_time)>0 then return false; end if;
 update public.games set white_ms=case when g.turn='w' then 0 else white_ms end,
 black_ms=case when g.turn='b' then 0 else black_ms end where id=g.id;
 perform public.finish_game(g.id,'timeout',case when g.turn='w' then 'b' else 'w' end,at_time);return true;
end $$;

create function public.game_snapshot(gid uuid) returns jsonb language sql security invoker stable set search_path='' as $$
 select jsonb_build_object('game',to_jsonb(g),'line',coalesce((select jsonb_agg(m.uci order by m.ply)
 from public.moves m where m.game_id=g.id),'[]'::jsonb),'now',clock_timestamp())
 from public.games g where g.id=gid;
$$;
create function public.game_action(gid uuid,action text) returns void language plpgsql security definer set search_path='' as $$
declare g public.games; uid uuid:=auth.uid(); other text;stamp timestamptz;left_ms bigint;
begin
 select * into strict g from public.games where id=gid and uid in(white_id,black_id) for update;
 stamp:=clock_timestamp();
 if g.finished_at is not null or public.flag_if_due(g,stamp) then return;end if;
 if action='timeout' then return;end if;
 if action='offer' then
  if g.draw_from is null then update public.games set draw_from=uid where id=gid; end if;
  return;
 end if;
 if action='decline' and g.draw_from is not null and g.draw_from<>uid then update public.games set draw_from=null where id=gid;return;end if;
 if action='resign' or (action='accept' and g.draw_from is not null and g.draw_from<>uid) then
  left_ms:=public.clock_left(g,stamp);
  update public.games set white_ms=case when g.turn='w' then left_ms else white_ms end,black_ms=case when g.turn='b' then left_ms else black_ms end where id=gid;
  other:=case when g.white_id=uid then 'b' else 'w' end;
  perform public.finish_game(gid,case when action='resign' then 'resign' else 'agreement' end,case when action='resign' then other end,stamp);
 else raise exception 'invalid_action';end if;
end $$;

create function public.commit_valid_move(gid uuid,actor uuid,expected_ply integer,move_uci text,notation text,next_fen text,ending text,victor text)
returns void language plpgsql security definer set search_path='' as $$
declare g public.games;stamp timestamptz;left_ms bigint;
begin
 select * into strict g from public.games where id=gid for update;
 stamp:=clock_timestamp();
 if g.finished_at is not null then raise exception 'game_over';end if;
 if actor is distinct from (case when g.turn='w' then g.white_id else g.black_id end) then raise exception 'out_of_turn';end if;
 if public.flag_if_due(g,stamp) then return;end if;
 if g.ply is distinct from expected_ply then raise exception 'stale_move';end if;
 left_ms:=public.clock_left(g,stamp);
 insert into public.moves(game_id,ply,uci,san) values(gid,g.ply+1,move_uci,notation);
 update public.games set ply=g.ply+1,fen=next_fen,turn=case g.turn when 'w' then 'b' else 'w' end,
 white_ms=case when g.turn='w' then left_ms else white_ms end, black_ms=case when g.turn='b' then left_ms else black_ms end,
 turn_started_at=stamp,draw_from=case when g.draw_from<>actor then null else g.draw_from end where id=gid;
 if ending is not null then perform public.finish_game(gid,ending,victor,stamp);end if;
end $$;

create function public.expire_clocks() returns void language plpgsql security definer set search_path='' as $$
declare g public.games;
begin
 for g in select * from public.games s where finished_at is null and public.clock_left(s,clock_timestamp())=0 for update skip locked loop
  perform public.flag_if_due(g,clock_timestamp());
 end loop;
end $$;
revoke execute on function public.join_queue(integer),public.leave_queue(),public.clock_left(public.games,timestamptz),public.finish_game(uuid,text,text,timestamptz),public.flag_if_due(public.games,timestamptz),public.game_snapshot(uuid),public.game_action(uuid,text),public.commit_valid_move(uuid,uuid,integer,text,text,text,text,text),public.expire_clocks() from public,anon,authenticated;
grant execute on function public.join_queue(integer),public.leave_queue(),public.game_snapshot(uuid),public.game_action(uuid,text) to authenticated;
grant execute on function public.commit_valid_move(uuid,uuid,integer,text,text,text,text,text) to service_role;
-- Supabase Cron also adjudicates abandoned games. Clients request immediate adjudication at zero.
do $$
begin
 if exists(select 1 from pg_available_extensions where name='pg_cron') then
  create extension if not exists pg_cron;
  perform cron.schedule('shatarplus-expire-clocks','* * * * *','select public.expire_clocks()');
 end if;
end $$;
