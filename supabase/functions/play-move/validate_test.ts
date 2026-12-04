import { Chess } from "npm:chess.js@1.4.0";
import { validate } from "./validate.ts";
function assert(condition: boolean) {
  if (!condition) throw Error("assertion failed");
}
function invalid(f: () => unknown) {
  try {
    f();
  } catch {
    return;
  }
  throw Error("expected rejection");
}
Deno.test("reject illegal and malformed UCI; derive mate and repeated positions from server history", () => {
  const start = new Chess().fen();
  invalid(() => validate([], "e2e5", start));
  invalid(() => validate([], "e2e4q", start));
  invalid(() => validate([], "e2e4", "stale"));
  const line: string[] = [];
  let fen = start;
  for (const u of ["f2f3", "e7e5", "g2g4", "d8h4"]) {
    const r = validate(line, u, fen);
    fen = r.next_fen;
    line.push(u);
    if (u === "d8h4") assert(r.ending === "mate" && r.victor === "b");
  }
  line.length = 0;
  fen = start;
  for (
    const u of ["g1f3", "g8f6", "f3g1", "f6g8", "g1f3", "g8f6", "f3g1", "f6g8"]
  ) {
    const r = validate(line, u, fen);
    fen = r.next_fen;
    line.push(u);
    if (line.length === 8) {
      assert(r.ending === "repetition" && r.victor === null);
    }
  }
});
