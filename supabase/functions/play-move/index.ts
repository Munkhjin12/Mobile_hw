import { createClient } from "npm:@supabase/supabase-js@2.119.2";
import { validate } from "./validate.ts";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (status: number, payload: unknown) =>
  new Response(JSON.stringify(payload), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "invalid_method" });
  const token = req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) return reply(401, { error: "unauthorized" });
  const url = Deno.env.get("SUPABASE_URL")!;
  const client = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: "Bearer " + token } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  let body;
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "invalid_request" });
  }
  if (
    !body || typeof body.gid !== "string" || typeof body.uci !== "string" ||
    !Number.isInteger(body.ply)
  ) return reply(400, { error: "invalid_request" });
  // Хэрэглэгч ба өргийг зэрэг уншиж хугацаа хэмнэнэ.
  const [{ data: { user }, error: authError }, { data: s, error }] =
    await Promise.all([
      client.auth.getUser(token),
      client.rpc("game_snapshot", { gid: body.gid }),
    ]);
  if (authError || !user) return reply(401, { error: "unauthorized" });
  if (error || !s) return reply(404, { error: "game_missing" });
  const g = s.game;
  if (g.finished_at || g.ply !== body.ply) {
    return reply(409, { error: "stale_move" });
  }
  if ((g.turn === "w" ? g.white_id : g.black_id) !== user.id) {
    return reply(403, { error: "out_of_turn" });
  }
  let move;
  try {
    move = validate(s.line, body.uci, g.fen);
  } catch {
    return reply(422, { error: "invalid_move" });
  }
  const writer = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { error: commit } = await writer.rpc("commit_valid_move", {
    gid: g.id,
    actor: user.id,
    expected_ply: g.ply,
    move_uci: body.uci,
    ...move,
  });
  return commit
    ? reply(409, { error: "position_changed" })
    : reply(200, { ok: true });
});
