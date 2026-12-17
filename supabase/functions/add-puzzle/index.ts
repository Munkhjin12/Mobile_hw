import { createClient } from "npm:@supabase/supabase-js@2.119.2";
import { validatePuzzle } from "./validate.ts";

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

// Дараалал: нэвтрэлт → админ эрх → өгөгдөл ба шатрын дүрэм → хадгалах.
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
  const { data: { user }, error: authError } = await client.auth.getUser(token);
  if (authError || !user) return reply(401, { error: "unauthorized" });
  const { data: profile } = await client.from("profiles").select("is_admin")
    .eq("id", user.id).maybeSingle();
  if (profile?.is_admin !== true) return reply(403, { error: "forbidden" });

  let puzzle;
  try {
    puzzle = validatePuzzle(await req.json());
  } catch (e) {
    const code = (e as Error).message;
    return reply(422, {
      error: /^invalid_\w+$/.test(code) ? code : "invalid_request",
    });
  }
  const writer = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await writer.rpc("commit_valid_puzzle", {
    actor: user.id,
    ...puzzle,
  });
  return error ? reply(500, { error: "save_failed" }) : reply(200, data);
});
