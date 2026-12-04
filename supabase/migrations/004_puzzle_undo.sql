-- A revision distinguishes even two visits to the same board position.
alter table public.puzzle_attempts add column revision bigint not null default 0;

create function public.bump_puzzle_revision() returns trigger
language plpgsql set search_path='' as $$
begin
 new.revision := old.revision + 1;
 return new;
end $$;
create trigger puzzle_revision before update of cursor, status on public.puzzle_attempts
for each row when (old.cursor is distinct from new.cursor or old.status is distinct from new.status)
execute function public.bump_puzzle_revision();

create or replace function public.puzzle_state(attempt uuid, show_hint boolean default false) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
   'id',a.id,'fen',p.fen,'played',p.moves[1:a.cursor],'rating',p.rating,
   'status',a.status,'revision',a.revision,
   'hint',case when show_hint and a.status='active' then left(p.moves[a.cursor+1],2) end)
 from public.puzzle_attempts a join public.puzzles p on p.id=a.puzzle_id
 where a.id=attempt and a.user_id=auth.uid();
$$;

-- Supplying a move plays it. Omitting it takes back one solver decision.
create function public.puzzle_turn(attempt uuid, expected_revision bigint, move_uci text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare a public.puzzle_attempts; previous_cursor integer;
begin
 select * into strict a from public.puzzle_attempts
 where id=attempt and user_id=auth.uid() for update;
 if expected_revision is distinct from a.revision then
   return public.puzzle_state(attempt,false);
 end if;
 if move_uci is not null then
   return public.puzzle_move(attempt,a.cursor,move_uci);
 end if;
 -- Wrong moves change only the status. The final correct move has no auto-reply.
 previous_cursor := case a.status
   when 'failed' then a.cursor
   when 'solved' then greatest(1,a.cursor-1)
   else greatest(1,a.cursor-2) end;
 if a.status <> 'active' or previous_cursor <> a.cursor then
   update public.puzzle_attempts set status='active',cursor=previous_cursor where id=a.id;
 end if;
 return public.puzzle_state(attempt,false);
end $$;

revoke all on function public.bump_puzzle_revision(),public.puzzle_turn(uuid,bigint,text) from public,anon,authenticated;
grant execute on function public.puzzle_turn(uuid,bigint,text) to authenticated;
