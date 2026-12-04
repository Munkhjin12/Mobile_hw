"""Generate an idempotent Supabase seed from the official Lichess CC0 CSV."""
import argparse
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def quoted(value):
    return "'" + value.replace("'", "''") + "'"

def array(items):
    return 'ARRAY[' + ','.join(map(quoted, items)) + ']::text[]'

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('csv', type=Path)
    parser.add_argument('--limit', type=int, default=500)
    parser.add_argument('--out', type=Path, default=ROOT / 'supabase/seed.sql')
    args = parser.parse_args()
    rows = []
    with args.csv.open(encoding='utf-8', newline='') as source:
        for puzzle in csv.DictReader(source):
            moves = puzzle['Moves'].split()
            if len(moves) < 2 or len(moves) % 2 or not all(re.fullmatch(r'[a-h][1-8][a-h][1-8][qrbn]?', m) for m in moves):
                raise ValueError('Invalid sequence: ' + puzzle['PuzzleId'])
            rows.append('(' + ','.join([quoted(puzzle['PuzzleId']), quoted(puzzle['FEN']), array(moves),
                        str(int(puzzle['Rating'])), array(puzzle['Themes'].split())]) + ')')
            if len(rows) == args.limit:
                break
    if len(rows) != args.limit or args.limit < 1:
        raise ValueError('Insufficient puzzle rows')
    args.out.write_text('-- Lichess open puzzle database, CC0. https://database.lichess.org/#puzzles\n'
                        'insert into public.puzzles(id,fen,moves,rating,themes) values\n' + ',\n'.join(rows) +
                        '\non conflict (id) do update set fen=excluded.fen,moves=excluded.moves,'
                        'rating=excluded.rating,themes=excluded.themes;\n', encoding='utf-8')

if __name__ == '__main__':
    main()
