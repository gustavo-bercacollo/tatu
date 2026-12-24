// RN-345 (limites de uso, D-L1): o código de acesso sai por um serviço de
// e-mail do Tatu (Resend), não mais pelo SMTP do Gmail. O Supabase chama
// esta função pelo gancho de envio de e-mail (Authentication → Hooks →
// Send Email Hook) toda vez que precisa mandar um código.
//
// 1. Confere a assinatura do gancho (segredo SEND_EMAIL_HOOK_SECRET).
// 2. Conta os envios por e-mail no banco (`contar_codigo_email`: 3 a cada
//    15 min e 10 por dia). Passou: 429 com a hora de liberar; o app mostra
//    "Muitos códigos pedidos · Peça outro às [hora]". Troca de e-mail:
//    antes, `pode_trocar_email` (3 por conta a cada 30 dias, #368).
// 3. Manda o e-mail com o modelo docs/email/codigo-de-acesso.html. Na troca
//    de e-mail (#337) vai só o do e-mail atual; o do novo fica guardado no
//    banco. Quando o atual confirma, o banco chama esta função de novo (com
//    `x-tatu-segredo`, o mesmo de `enviar-avisos`) e aí sai o do novo.
//
// Segredos (Edge Functions → Secrets): SEND_EMAIL_HOOK_SECRET (o painel
// mostra ao ligar o gancho), RESEND_API_KEY, EMAIL_REMETENTE
// (ex.: "Tatu <codigo@seu-dominio>"). Nenhum deles vai para o app.

import { timingSafeEqual } from "node:crypto";
import { Webhook } from "npm:standardwebhooks@1.0.0";
import { createClient } from "npm:@supabase/supabase-js@2";
import {
  type Envio,
  enviosDoGancho,
  type Gancho,
  textoDoMotivo,
  trocaDeEmail,
} from "./envios.ts";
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

async function mandar(e: Envio): Promise<Response> {
  const r = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${Deno.env.get("RESEND_API_KEY")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: Deno.env.get("EMAIL_REMETENTE"),
      to: [e.para],
      subject: `Seu código do Tatu: ${e.codigo}`,
      html: textoDoMotivo(modeloCodigo, e.motivo)
        .replaceAll("{{ .Token }}", escapar(e.codigo))
        .replaceAll("{{ .Email }}", escapar(e.para)),
    }),
  });
  if (!r.ok) {
    console.error("resend", r.status, await r.text());
    return erro(502, "falha_no_envio");
  }
  return Response.json({});
}

/** O 2º passo da troca, pedido pelo banco. O limite já foi contado lá. */
async function mandarDoNovo(req: Request, corpo: string): Promise<Response> {
  const { data: segredo } = await banco.rpc("segredo_avisos");
  const recebido = new TextEncoder().encode(req.headers.get("x-tatu-segredo")!);
  const certo = new TextEncoder().encode(segredo ?? "");
  if (!certo.length || recebido.length !== certo.length ||
    !timingSafeEqual(recebido, certo)) {
    return erro(401, "não autorizado");
  }
  const { data, error } = await banco.rpc("codigo_da_troca", {
    p_auth: JSON.parse(corpo).troca,
  });
  if (error) return erro(500, "erro_troca");
  if (!data) return Response.json({}); // já trocou, ou pediu outro e-mail
  return await mandar({ ...data, motivo: "trocar_novo" });
}

Deno.serve(async (req) => {
  const corpo = await req.text();
  if (req.headers.has("x-tatu-segredo")) return await mandarDoNovo(req, corpo);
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

  const { agora, depois } = enviosDoGancho(dados);

  // #368: até 3 trocas por conta a cada 30 dias. Só a troca; entrar, não.
  if (trocaDeEmail(dados)) {
    const { data: troca, error } = await banco.rpc("pode_trocar_email", {
      p_auth: dados.user.id,
    });
    if (error) return erro(500, "erro_limite");
    if (!troca.ok) return erro(429, `muitas_trocas_email ${troca.libera_em}`);
  }

  // RN-345: o limite vale aqui, antes de mandar.
  const { data: conta, error: erroConta } = await banco.rpc(
    "contar_codigo_email",
    { p_email: agora.para },
  );
  if (erroConta) return erro(500, "erro_limite");
  if (!conta.ok) {
    return erro(429, `muitos_codigos ${conta.libera_em ?? ""}`.trim());
  }

  if (depois) {
    const { error } = await banco.rpc("guardar_codigo_troca", {
      p_auth: dados.user.id,
      p_novo: depois.para,
      p_codigo: depois.codigo,
    });
    if (error) return erro(500, "erro_troca");
  }
  return await mandar(agora);
});
