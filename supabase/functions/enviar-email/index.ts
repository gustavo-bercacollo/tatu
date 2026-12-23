// RN-345 (limites de uso, D-L1): o código de acesso sai por um serviço de
// e-mail do Tatu (Resend), não mais pelo SMTP do Gmail. O Supabase chama
// esta função pelo gancho de envio de e-mail (Authentication → Hooks →
// Send Email Hook) toda vez que precisa mandar um código.
//
// 1. Confere a assinatura do gancho (segredo SEND_EMAIL_HOOK_SECRET).
// 2. Conta os envios por e-mail no banco (`contar_codigo_email`: 3 a cada
//    15 min e 10 por dia). Passou: 429 com a hora de liberar; o app mostra
//    "Muitos códigos pedidos · Peça outro às [hora]".
// 3. Manda o e-mail com o modelo docs/email/codigo-de-acesso.html. Na troca
//    de e-mail (#337) são dois: o atual e o novo, cada um com o seu código.
//
// Segredos (Edge Functions → Secrets): SEND_EMAIL_HOOK_SECRET (o painel
// mostra ao ligar o gancho), RESEND_API_KEY, EMAIL_REMETENTE
// (ex.: "Tatu <codigo@seu-dominio>"). Nenhum deles vai para o app.

import { Webhook } from "npm:standardwebhooks@1.0.0";
import { createClient } from "npm:@supabase/supabase-js@2";
import { enviosDoGancho, type Gancho, textoDoMotivo } from "./envios.ts";
import { modeloCodigo } from "./modelo.ts";

const banco = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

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

  const envios = enviosDoGancho(dados);

  // RN-345: o limite vale aqui, antes de mandar, para cada endereço.
  for (const e of envios) {
    const { data: conta, error: erroConta } = await banco.rpc(
      "contar_codigo_email",
      { p_email: e.para },
    );
    if (erroConta) return erro(500, "erro_limite");
    if (!conta.ok) {
      return erro(429, `muitos_codigos ${conta.libera_em ?? ""}`.trim());
    }
  }

  const mensagens = envios.map((e) => ({
    from: Deno.env.get("EMAIL_REMETENTE"),
    to: [e.para],
    subject: `Seu código do Tatu: ${e.codigo}`,
    html: textoDoMotivo(modeloCodigo, e.motivo)
      .replaceAll("{{ .Token }}", escapar(e.codigo))
      .replaceAll("{{ .Email }}", escapar(e.para)),
  }));

  // Dois e-mails vão num pedido só: ou saem os dois, ou nenhum.
  const varios = mensagens.length > 1;
  const r = await fetch(
    `https://api.resend.com/emails${varios ? "/batch" : ""}`,
    {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${Deno.env.get("RESEND_API_KEY")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(varios ? mensagens : mensagens[0]),
    },
  );
  if (!r.ok) {
    console.error("resend", r.status, await r.text());
    return erro(502, "falha_no_envio");
  }
  return Response.json({});
});
