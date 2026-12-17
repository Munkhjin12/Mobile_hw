import { Chess } from "npm:chess.js@1.4.0";

export type Puzzle = {
  position_fen: string;
  line: string[];
  difficulty: number;
  tags: string[];
};

// Админы илгээсэн бодлогыг хадгалахаас өмнө бүтэц, байрлал, нүүдэл бүрээр шалгана.
// Нүүдлийн дараалал өрсөлдөгчийн бэлтгэх нүүдлээр эхэлж, бодогчийн нүүдлээр дуусна.
export function validatePuzzle(body: unknown): Puzzle {
  const b = (body ?? {}) as Record<string, unknown>;
  const { fen, line, rating, themes } = b;
  if (typeof fen !== "string" || fen.length > 100) throw Error("invalid_position");
  if (
    !Array.isArray(line) || line.length < 2 || line.length > 60 ||
    line.length % 2 !== 0 ||
    !line.every((m) =>
      typeof m === "string" && /^[a-h][1-8][a-h][1-8][qrbn]?$/.test(m)
    )
  ) throw Error("invalid_line");
  if (
    typeof rating !== "number" || !Number.isInteger(rating) || rating < 100 ||
    rating > 4000
  ) throw Error("invalid_rating");
  if (
    !Array.isArray(themes) || themes.length > 12 ||
    !themes.every((t) => typeof t === "string" && /^[\p{L}\p{N}-]{1,40}$/u.test(t))
  ) throw Error("invalid_themes");

  const board = new Chess();
  try {
    board.load(fen);
    // Нүүх ээлжгүй талын ноён шагтай байрлал дүрмийн дагуу үүсэхгүй.
    const other = board.turn() === "w" ? "b" : "w";
    const king = board.findPiece({ type: "k", color: other })[0];
    if (!king || board.isAttacked(king, board.turn())) throw Error();
  } catch {
    throw Error("invalid_position");
  }
  const position_fen = board.fen();
  for (const uci of line as string[]) {
    const move = board.moves({ verbose: true }).find((m) => m.lan === uci);
    if (!move) throw Error("invalid_line");
    board.move(move);
  }
  return {
    position_fen,
    line: line as string[],
    difficulty: rating,
    tags: [...new Set(themes as string[])],
  };
}
