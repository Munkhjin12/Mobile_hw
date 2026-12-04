import { Chess } from "npm:chess.js@1.4.0";

// Replay the full server-owned line to retain threefold-repetition history.
export function validate(line: string[], input: string, expectedFen: string) {
  const board = new Chess();
  for (const uci of line) {
    board.move({
      from: uci.slice(0, 2),
      to: uci.slice(2, 4),
      promotion: uci[4],
    });
  }
  if (board.fen() !== expectedFen) throw Error("stale_position");
  if (!/^[a-h][1-8][a-h][1-8][qrbn]?$/.test(input)) throw Error("invalid_move");
  const move = board.moves({ verbose: true }).find((m) => m.lan === input);
  if (!move) throw Error("invalid_move");
  board.move(move);
  const ending = board.isCheckmate()
    ? "mate"
    : board.isStalemate()
    ? "stalemate"
    : board.isInsufficientMaterial()
    ? "material"
    : board.isThreefoldRepetition()
    ? "repetition"
    : board.isDrawByFiftyMoves()
    ? "fifty"
    : null;
  return {
    notation: move.san,
    next_fen: board.fen(),
    ending,
    victor: ending === "mate" ? move.color : null,
  };
}
