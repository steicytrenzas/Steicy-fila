// Primera contraseña del panel de Steicy.
// - { accion: "estado" }            → { configurada: true|false }
// - { accion: "crear", password }   → crea la cuenta del panel UNA sola vez.
// Usa la service_role que Supabase pone sola en el servidor (nunca va en el código del sitio).
// El correo está fijo aquí: el sitio no puede pedir crear otras cuentas.
import { createClient } from "npm:@supabase/supabase-js@2";

const PANEL_EMAIL = "panel@steicytrenzas.com";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "metodo" }, 405);

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
  if (error) return json({ error: "servidor" }, 500);
  const users = data.users;
  const panel = users.find((u) => (u.email || "").toLowerCase() === PANEL_EMAIL);
  // Una cuenta del panel sin confirmar (alguien que se registró con el correo sin poder confirmarlo) no cuenta.
  const panelExiste = !!(panel && panel.email_confirmed_at);
  const otras = users.filter((u) => u !== panel);

  let body: { accion?: string; password?: string } = {};
  try { body = await req.json(); } catch (_) { /* cuerpo vacío */ }

  if (body.accion === "estado") return json({ configurada: panelExiste });

  if (body.accion === "crear") {
    if (panelExiste) return json({ error: "ya_configurada" }, 409);
    // Si ya hay otras cuentas, no se crea nada (evita usar esto como puerta trasera).
    if (otras.length > 0) return json({ error: "hay_otras_cuentas" }, 409);
    const pw = String(body.password || "");
    if (pw.length < 8) return json({ error: "corta" }, 400);
    if (panel) await admin.auth.admin.deleteUser(panel.id);
    const { error: e2 } = await admin.auth.admin.createUser({ email: PANEL_EMAIL, password: pw, email_confirm: true });
    if (e2) return json({ error: "no_creada" }, 500);
    return json({ ok: true });
  }
  return json({ error: "accion" }, 400);
});
