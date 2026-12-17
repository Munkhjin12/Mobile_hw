import { validatePuzzle } from "./validate.ts";

const good = {
  fen: "6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 0 1",
  line: ["a2a8", "b1a1"],
  rating: 900,
  themes: ["endgame", "endgame", "мад-1"],
};
function fails(change: Record<string, unknown>, code: string) {
  try {
    validatePuzzle({ ...good, ...change });
  } catch (e) {
    if ((e as Error).message === code) return;
    throw Error(`expected ${code}, got ${(e as Error).message}`);
  }
  throw Error(`expected ${code}`);
}
Deno.test("accepts a legal line and removes duplicate themes", () => {
  const p = validatePuzzle(good);
  if (p.tags.length !== 2 || p.line.length !== 2) throw Error("unexpected");
});
Deno.test("rejects illegal positions, moves and malformed data", () => {
  fails({ fen: "not a fen" }, "invalid_position");
  fails({ fen: "8/8/8/8/8/8/8/K7 w - - 0 1" }, "invalid_position");
  // Харын ноён шагтай атал цагааны ээлж.
  fails({ fen: "4k3/8/8/8/8/8/8/4RK2 w - - 0 1" }, "invalid_position");
  fails({ line: ["a2a8", "b1h7"] }, "invalid_line");
  fails({ line: ["a2a8"] }, "invalid_line");
  fails({ line: "a2a8 b1a1" }, "invalid_line");
  fails({ rating: "900" }, "invalid_rating");
  fails({ rating: 5 }, "invalid_rating");
  fails({ themes: ["<b>"] }, "invalid_themes");
});
