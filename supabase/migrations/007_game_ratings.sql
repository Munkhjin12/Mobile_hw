-- Онлайн өргийн дэлгэцэд chess.com шиг "Саруул (1216)" рейтинг болон дүнгийн "+16 / −16"-г харуулна.
-- profiles хүснэгтийг RLS-ээр зөвхөн эзэн нь хардаг тул өрсөлдөгчийн рейтингийг games мөрөнд хадгална.
alter table public.games
  add column white_rating integer,
  add column black_rating integer,
  add column rating_delta integer; -- цагаан талын өөрчлөлт, хар талынх нь эсрэг тэмдэгтэй

create function public.stamp_game_ratings() returns trigger language plpgsql security definer set search_path='' as $$
begin
  select rating into new.white_rating from public.profiles where id=new.white_id;
  select rating into new.black_rating from public.profiles where id=new.black_id;
  return new;
end $$;
create trigger games_stamp_ratings before insert on public.games
  for each row execute function public.stamp_game_ratings();
revoke all on function public.stamp_game_ratings() from public,anon,authenticated;

-- Хуучин өргүүдэд одоогийн рейтингийг нөхөж тавина.
update public.games g set white_rating=w.rating, black_rating=b.rating
  from public.profiles w, public.profiles b
  where w.id=g.white_id and b.id=g.black_id and g.white_rating is null;

-- 003-ын finish_game-тэй ижил, зөвхөн rating_delta-г нэмж хадгална.
create or replace function public.finish_game(gid uuid,why text,victor text,at_time timestamptz) returns void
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
 update public.games set rating_delta=delta where id=gid;
end $$;
