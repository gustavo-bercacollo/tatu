// Issue #87: manda os avisos da fila (`avisos_push`) a cada aparelho da
// pessoa, com o app fechado: Android (Play Store) pelo Firebase Cloud
// Messaging; navegador (link de teste) pelo Web Push. Quem chama é o
// próprio banco (pg_net, `20261209000001_avisos_push.sql`), logo depois de
// cada evento, e o pg_cron a cada minuto. Sem login (verify_jwt = false),
// mas com o cabeçalho x-tatu-segredo (RN-352, limites de uso): o segredo fica
// no Vault do banco e só o banco o manda. Sem ele: 401 na hora, sem tocar
// no banco.
//
// Firebase: o segredo FCM_CONTA_SERVICO (Edge Functions → Secrets) tem o
// JSON da conta de serviço do projeto do Firebase. Sem ele, os aparelhos
// Android ficam sem aviso (o resto segue).
// Web Push: as chaves VAPID nascem aqui na primeira vez e ficam no banco;
// a privada nunca sai do servidor.

import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const banco = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Chaves = { publica: string; privada: string };
type Aparelho = {
  tipo: "fcm" | "web";
  endpoint: string;
  p256dh: string | null;
  auth: string | null;
};
type Aviso = {
  id: number;
  titulo: string;
  corpo: string;
  dados: Record<string, unknown>;
  vale_segundos: number;
  aparelhos: Aparelho[];
};

let chaves: Chaves | null = null;

async function pegarChaves(): Promise<Chaves> {
  if (chaves) return chaves;
  const { data, error } = await banco.rpc("chaves_push_servidor");
  if (error) throw error;
  if (data) return (chaves = data as Chaves);
  const novas = webpush.generateVAPIDKeys();
  const r = await banco.rpc("guardar_chaves_push", {
    p_publica: novas.publicKey,
    p_privada: novas.privateKey,
  });
  if (r.error) throw r.error;
  return (chaves = r.data as Chaves);
}

// ---------- Firebase (FCM HTTP v1) ----------

type ContaServico = {
  project_id: string;
  client_email: string;
  private_key: string;
};

let fcmToken: { valor: string; vence: number } | null = null;

function contaServico(): ContaServico | null {
  const j = Deno.env.get("FCM_CONTA_SERVICO");
  return j ? JSON.parse(j) as ContaServico : null;
}

const b64url = (b: Uint8Array | string) =>
  btoa(typeof b === "string" ? b : String.fromCharCode(...b))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

// Token de acesso do Google (vale 1 hora), assinado com a chave da conta.
async function tokenFcm(c: ContaServico): Promise<string> {
  const agora = Math.floor(Date.now() / 1000);
  if (fcmToken && fcmToken.vence > agora + 60) return fcmToken.valor;
  const corpo = `${b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${
    b64url(JSON.stringify({
      iss: c.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: agora,
      exp: agora + 3600,
    }))
  }`;
  const pem = c.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const chave = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (ch) => ch.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const assinatura = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      chave,
      new TextEncoder().encode(corpo),
    ),
  );
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${corpo}.${b64url(assinatura)}`,
    }),
  });
  const j = await r.json();
  if (!r.ok) throw new Error(`token do Google: ${JSON.stringify(j)}`);
  fcmToken = { valor: j.access_token, vence: agora + j.expires_in };
  return fcmToken.valor;
}

async function enviarFcm(a: Aviso, p: Aparelho, tag: string): Promise<void> {
  const c = contaServico();
  if (!c) return;
  const dados: Record<string, string> = {};
  for (const [k, v] of Object.entries(a.dados ?? {})) dados[k] = String(v);
  // RN-339/RN-340: o chamado vai só com dados; o app monta o aviso no tipo
  // "Chamados" (som repetindo, botões, some em 45 s) ou tira o que estava
  // na tela ('chamado_fim').
  const soDados = a.dados?.tela === "chamado" || a.dados?.tela === "chamado_fim";
  if (soDados) {
    dados.titulo = a.titulo;
    dados.corpo = a.corpo;
    dados.vale_segundos = String(a.vale_segundos);
  }
  const r = await fetch(
    `https://fcm.googleapis.com/v1/projects/${c.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await tokenFcm(c)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: p.endpoint,
          ...(soDados ? {} : { notification: { title: a.titulo, body: a.corpo } }),
          data: dados,
          android: {
            priority: "HIGH",
            ttl: `${Math.max(a.vale_segundos, 1)}s`,
            ...(soDados ? {} : { notification: { tag, sound: "default" } }),
          },
        },
      }),
    },
  );
  if (r.ok) return;
  const erro = await r.text();
  // O app foi desinstalado ou o token mudou.
  if (r.status === 404 || erro.includes("UNREGISTERED")) {
    await banco.rpc("aparelho_push_invalido", { p_endpoint: p.endpoint });
  } else {
    console.error("aviso fcm", a.id, r.status, erro);
  }
}

// ---------- Envio ----------

async function enviar(a: Aviso, p: Aparelho): Promise<void> {
  const tela = a.dados?.tela;
  const pedido = a.dados?.pedido;
  // Um aviso por pedido e tela: o novo substitui o anterior. O fim do
  // chamado usa a mesma etiqueta do chamado, para tirá-lo (RN-340).
  const tag = !pedido
    ? `aviso-${a.id}`
    : tela === "chamado_fim"
    ? `chamado-${pedido}`
    : `${tela}-${pedido}`;
  try {
    if (p.tipo === "fcm") return await enviarFcm(a, p, tag);
    await webpush.sendNotification(
      { endpoint: p.endpoint, keys: { p256dh: p.p256dh!, auth: p.auth! } },
      JSON.stringify({
        titulo: a.titulo,
        corpo: a.corpo,
        dados: a.dados,
        tag,
      }),
      { TTL: Math.max(a.vale_segundos, 1), urgency: "high" },
    );
  } catch (e) {
    const status = (e as { statusCode?: number }).statusCode;
    // O navegador cancelou os avisos ou a inscrição venceu.
    if (status === 404 || status === 410) {
      await banco.rpc("aparelho_push_invalido", { p_endpoint: p.endpoint });
    } else {
      console.error("aviso", a.id, status ?? e);
    }
  }
}

// Segredo do cabeçalho: o do ambiente (AVISOS_SEGREDO), se houver, ou o
// do Vault (lido uma vez com a chave de serviço).
let segredo: string | null = Deno.env.get("AVISOS_SEGREDO") ?? null;

async function segredoCerto(recebido: string): Promise<boolean> {
  if (!segredo) {
    const { data, error } = await banco.rpc("segredo_avisos");
    if (error || !data) return false;
    segredo = data as string;
  }
  if (recebido.length !== segredo.length) return false;
  let dif = 0;
  for (let i = 0; i < recebido.length; i++) {
    dif |= recebido.charCodeAt(i) ^ segredo.charCodeAt(i);
  }
  return dif === 0;
}

Deno.serve(async (req) => {
  const recebido = req.headers.get("x-tatu-segredo") ?? "";
  if (recebido.length < 32 || !(await segredoCerto(recebido))) {
    return new Response("não autorizado", { status: 401 });
  }
  try {
    const k = await pegarChaves();
    webpush.setVapidDetails(
      "https://gustavo-bercacollo.github.io/tatu/",
      k.publica,
      k.privada,
    );
    const { data, error } = await banco.rpc("pegar_avisos_push");
    if (error) throw error;
    const avisos = (data ?? []) as Aviso[];
    await Promise.all(
      avisos.flatMap((a) => a.aparelhos.map((p) => enviar(a, p))),
    );
    return Response.json({ enviados: avisos.length });
  } catch (e) {
    console.error(e);
    return Response.json({ erro: String(e) }, { status: 500 });
  }
});
