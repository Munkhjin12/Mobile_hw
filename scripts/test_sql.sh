#!/bin/bash
# test/sql доторх бүх тестийг ЛОКАЛ Supabase сан дээр ажиллуулна. Өөрчлөлт бүр буцна.
set -u
cd "$(dirname "$0")/.."
run() { docker exec -i supabase_db_shatarplus psql -U postgres -X -q -v ON_ERROR_STOP=1 -o /dev/null; }
failed=0
for f in test/sql/*.sql; do
  if run < "$f"; then echo "OK    $f"; else echo "FAIL  $f"; failed=1; fi
done
# Хоосон санд seed ороход дугаар рейтингийн дарааллаар оноогдоно.
if (
  echo "begin; truncate public.puzzles cascade;"
  cat supabase/seed.sql
  echo 'do $$ begin
    assert (select count(*)=500 and max(number)=500 from public.puzzles);
    assert not exists(select 1 from (select number,row_number() over(order by rating,id collate "C") r from public.puzzles) t where number<>r);
  end $$; rollback;'
) | run; then echo "OK    seed numbering"; else echo "FAIL  seed numbering"; failed=1; fi
exit $failed
