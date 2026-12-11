// RN-345 (limites de uso, D-L1): o código de acesso sai por um serviço de
// e-mail do Tatu (Resend), não mais pelo SMTP do Gmail. O Supabase chama
// esta função pelo gancho de envio de e-mail (Authentication → Hooks →
// Send Email Hook) toda vez que precisa mandar um código.
//
// 1. Confere a assinatura do gancho (segredo SEND_EMAIL_HOOK_SECRET).
// 2. Conta os envios por e-mail no banco (`contar_codigo_email`: 3 a cada
//    15 min e 10 por dia). Passou: 429 com a hora de liberar; o app mostra
//    "Muitos códigos pedidos · Peça outro às [hora]".
// 3. Manda o e-mail com o modelo docs/email/codigo-de-acesso.html.
//
// Segredos (Edge Functions → Secrets): SEND_EMAIL_HOOK_SECRET (o painel
// mostra ao ligar o gancho), RESEND_API_KEY, EMAIL_REMETENTE
// (ex.: "Tatu <codigo@seu-dominio>"). Nenhum deles vai para o app.

import { Webhook } from "npm:standardwebhooks@1.0.0";
import { createClient } from "npm:@supabase/supabase-js@2";
import { modeloCodigo } from "./modelo.ts";

const banco = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Gancho = {
  user: { email: string };
  email_data: {
    token: string;
    email_action_type: string;
    token_new?: string;
  };
};

function erro(status: number, mensagem: string) {
  return Response.json(
    { error: { http_code: status, message: mensagem } },
    { status },
  );
}

function escapar(t: string) {
  return t.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
      c
    ]!
  );
}

Deno.serve(async (req) => {
  const corpo = await req.text();
  let dados: Gancho;
  try {
    const segredo = (Deno.env.get("SEND_EMAIL_HOOK_SECRET") ?? "")
      .replace("v1,whsec_", "");
    dados = new Webhook(segredo).verify(
      corpo,
      Object.fromEntries(req.headers),
    ) as Gancho;
  } catch {
    return erro(401, "não autorizado");
  }

  const email = dados.user.email;
  const codigo = dados.email_data.token;

  // RN-345: o limite vale aqui, antes de mandar.
  const { data: conta, error: erroConta } = await banco.rpc(
    "contar_codigo_email",
    { p_email: email },
  );
  if (erroConta) return erro(500, "erro_limite");
  if (!conta.ok) {
    return erro(429, `muitos_codigos ${conta.libera_em ?? ""}`.trim());
  }

  const html = modeloCodigo
    .replaceAll("{{ .Token }}", escapar(codigo))
    .replaceAll("{{ .Email }}", escapar(email));

  const r = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${Deno.env.get("RESEND_API_KEY")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: Deno.env.get("EMAIL_REMETENTE"),
      to: [email],
      subject: `Seu código do Tatu: ${codigo}`,
      html,
    }),
  });
  if (!r.ok) {
    console.error("resend", r.status, await r.text());
    return erro(502, "falha_no_envio");
  }
  return Response.json({});
});
