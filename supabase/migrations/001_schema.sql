create table public.profiles (
 id uuid primary key references auth.users on delete cascade,
 username text not null check (length(username) between 2 and 24),
 rating integer not null default 1200,
 is_plus boolean not null default false,
 is_admin boolean not null default false
);
create function public.make_profile() returns trigger language plpgsql security definer set search_path = '' as $$
declare n text := trim(new.raw_user_meta_data->>'username');
begin
 insert into public.profiles(id,username) values(new.id,case when length(n) between 2 and 24 then n else 'Шатарчин' end);
 return new;
end $$;
create trigger create_profile after insert on auth.users for each row execute function public.make_profile();

create table public.games (
 id uuid primary key default gen_random_uuid(),
 white_id uuid not null references public.profiles, black_id uuid not null references public.profiles,
 white_name text not null, black_name text not null, control integer not null check(control in (180,300,600)),
 white_ms bigint not null check(white_ms>=0), black_ms bigint not null check(black_ms>=0),
 turn text not null default 'w' check(turn in ('w','b')), turn_started_at timestamptz not null default now(),
 fen text not null default 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
 ply integer not null default 0, draw_from uuid references public.profiles,
 reason text check(reason in ('mate','stalemate','repetition','fifty','material','resign','agreement','timeout')),
 winner text check(winner in ('w','b')), finished_at timestamptz, created_at timestamptz not null default now(),
 check(white_id <> black_id)
);
create index games_white on public.games(white_id,created_at desc);
create index games_black on public.games(black_id,created_at desc);
create table public.moves (
 game_id uuid not null references public.games on delete cascade, ply integer not null, uci text not null, san text not null,
 primary key(game_id,ply)
);
create table public.queue (
 user_id uuid primary key references public.profiles on delete cascade, control integer not null check(control in (180,300,600)),
 joined_at timestamptz not null default now(), heartbeat timestamptz not null default now()
);
create index queue_control on public.queue(control,heartbeat);
create table public.puzzles (
 id text primary key, fen text not null, moves text[] not null check(cardinality(moves)>=2),
 rating integer not null check(rating>=0), themes text[] not null default '{}'
);
create table public.puzzle_attempts (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles on delete cascade,
 puzzle_id text not null references public.puzzles, cursor integer not null default 1,
 status text not null default 'active' check(status in ('active','solved','failed')), created_at timestamptz not null default now()
);
create index attempts_owner on public.puzzle_attempts(user_id,puzzle_id);
create table public.usage_daily (
 user_id uuid not null references public.profiles on delete cascade, day date not null,
 puzzle integer not null default 0 check(puzzle>=0), analysis integer not null default 0 check(analysis>=0), primary key(user_id,day)
);
create table public.analyses (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles on delete cascade,
 report jsonb, created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
alter table public.games enable row level security;
alter table public.moves enable row level security;
alter table public.queue enable row level security;
alter table public.puzzles enable row level security;
alter table public.puzzle_attempts enable row level security;
alter table public.usage_daily enable row level security;
alter table public.analyses enable row level security;
revoke all on public.profiles,public.games,public.moves,public.queue,public.puzzles,public.puzzle_attempts,public.usage_daily,public.analyses from public,anon,authenticated;
grant select on public.profiles,public.games,public.moves,public.queue,public.puzzle_attempts,public.usage_daily,public.analyses to authenticated;
grant update(report) on public.analyses to authenticated;
grant select on public.games,public.moves to service_role;
create policy profile_owner on public.profiles for select to authenticated using(id=(select auth.uid()));
create policy game_players on public.games for select to authenticated using((select auth.uid()) in (white_id,black_id));
create policy move_players on public.moves for select to authenticated using(exists(select 1 from public.games g where g.id=game_id));
create policy queue_owner on public.queue for select to authenticated using(user_id=(select auth.uid()));
create policy attempt_owner on public.puzzle_attempts for select to authenticated using(user_id=(select auth.uid()));
create policy usage_owner on public.usage_daily for select to authenticated using(user_id=(select auth.uid()));
create policy analysis_owner on public.analyses for select to authenticated using(user_id=(select auth.uid()));
create policy analysis_save on public.analyses for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));

create function public.activate_plus() returns void language sql security definer set search_path='' as $$
 update public.profiles set is_plus=true where id=auth.uid();
$$;
create function public.admin_users(page_offset integer default 0) returns table(id uuid,username text,rating integer,is_plus boolean)
 language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin) then raise exception 'forbidden'; end if;
 return query select p.id,p.username,p.rating,p.is_plus from public.profiles p order by p.username,p.id limit 50 offset greatest(0,page_offset);
end $$;
revoke execute on function public.make_profile(), public.activate_plus(),public.admin_users(integer) from public,anon,authenticated;
grant execute on function public.activate_plus(),public.admin_users(integer) to authenticated;
alter publication supabase_realtime add table public.games;
