// #202 (RN-357): avisa o time por e-mail quando entra um caso em dúvida
// (Painel do time → Revisão). Quem chama é o próprio banco (gatilho em
// `verificacoes`, pg_net), sem login (verify_jwt = false), com o cabeçalho
// x-tatu-segredo (o mesmo dos avisos; fica no Vault). Envio pelo Resend
// (RESEND_API_KEY, EMAIL_REMETENTE). O e-mail não leva CPF nem foto: só o
// nome e o link do painel. #206: também o alerta de custo do mês.
// #225: e o caso novo de suporte.
// #231: e a sugestão "Algo não funciona".
// #296: e o retorno que espera a decisão do Tatu ou uma revisão.
// #333: e o alerta silencioso (RN-52). O e-mail não leva o endereço nem a
// posição: ficam no Painel.
// #334: e quem usou "Sair agora" (RN-55), pelo mesmo caminho.

import { createClient } from "npm:@supabase/supabase-js@2";

const banco = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);
const PAINEL = "https://painel.apptatu.com.br";
let segredo: string | null = null;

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

function escapar(t: string) {
  return t.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

Deno.serve(async (req) => {
  const recebido = req.headers.get("x-tatu-segredo") ?? "";
  if (recebido.length < 32 || !(await segredoCerto(recebido))) {
    return new Response("não autorizado", { status: 401 });
  }
  const pedido = await req.json().catch(() => ({}));
  // #206: alerta de custo do mês (sem pessoa).
  const custo = typeof pedido.alerta_custo === "number";
  // #225: caso novo de suporte.
  const suporte = typeof pedido.suporte_caso === "string";
  // #231: sugestão "Algo não funciona".
  const sugestao = typeof pedido.sugestao === "string";
  // #296: retorno para decidir (RN-191) ou revisar (RN-198).
  const retorno = typeof pedido.retorno === "string";
  const revisao = pedido.tipo === "revisao";
  // #333: alerta silencioso.
  const alerta = typeof pedido.alerta === "string";
  const saida = alerta && pedido.saida === true;
  if (!custo && typeof pedido.pessoa_id !== "string") {
    return new Response("sem pessoa", { status: 400 });
  }
  const { data, error } = await banco.rpc("dados_aviso_time", {
    p_pessoa: custo ? null : pedido.pessoa_id,
  });
  if (error) return new Response("banco", { status: 500 });
  const emails = (data?.emails ?? []) as string[];
  if (emails.length === 0) return new Response("sem time", { status: 200 });
  const dolar = (c: number) => `US$ ${(c / 100).toFixed(2).replace(".", ",")}`;
  const nome = escapar(String(data?.nome ?? "Um profissional"));
  const urgente = suporte && Number(pedido.prioridade ?? 2) <= 1;
  const assunto = saida
    ? "Tatu · EMERGÊNCIA · saiu por segurança"
    : alerta
    ? "Tatu · EMERGÊNCIA · alerta silencioso"
    : sugestao
    ? "Tatu · sugestão: algo não funciona"
    : custo
    ? "Tatu · custo da verificação passou do limite do mês"
    : suporte
    ? `Tatu · ${urgente ? "URGENTE · " : ""}suporte: ${String(pedido.assunto ?? "caso novo").slice(0, 60)}`
    : retorno
    ? `Tatu · retorno para ${revisao ? "revisar" : "decidir"}`
    : "Tatu · caso novo para revisar";
  const html = saida
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Saiu por segurança</b></p>
<p>${nome} usou "Sair agora" durante um atendimento, que já foi encerrado. Fale com essa pessoa agora: os celulares e o endereço estão no topo da aba Suporte.</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`
    : alerta
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Alerta silencioso</b></p>
<p>${nome} pediu ajuda durante um atendimento. Abra agora: a posição, o endereço e os celulares estão no topo da aba Suporte.</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`
    : sugestao
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Algo não funciona</b> (sugestão de ${nome})</p>
<p style="white-space:pre-wrap">${escapar(String(pedido.texto ?? ""))}</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`
    : suporte
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>${urgente ? "Caso urgente" : "Caso novo"} no Suporte</b></p>
<p>${nome} quer falar com uma pessoa do Tatu (${escapar(String(pedido.assunto ?? ""))}). ${urgente ? "Responder em até 15 minutos." : "Responder em até 2 horas."}</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`
    : custo
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Custo da verificação no mês: ${dolar(pedido.alerta_custo)}</b></p>
<p>Passou do limite de ${dolar(Number(pedido.limite ?? 0))}. As consultas continuam; o limite fica em
<code>configuracoes.verif_alerta_mes</code> e os detalhes em supabase/consultas/custos_verificacao.sql.</p></div>`
    : retorno
    ? `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Caso novo em Retornos</b></p>
<p>${revisao ? "Alguém pediu revisão de um retorno" : "Um retorno espera a decisão do Tatu"}. Responder em até 3 dias úteis.</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`
    : `<div style="font-family:Inter,Arial,sans-serif;font-size:15px;color:#000">
<p><b>Caso novo na Revisão</b></p>
<p>${nome} precisa de uma conferência de identidade. Responder em até 1 dia útil.</p>
<p><a href="${PAINEL}" style="color:#007AFF">Abrir o Painel do time</a></p></div>`;
  const r = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${Deno.env.get("RESEND_API_KEY")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: Deno.env.get("EMAIL_REMETENTE"),
      to: emails,
      subject: assunto,
      html,
    }),
  });
  if (!r.ok) {
    console.error("resend", r.status, await r.text());
    return new Response("falha", { status: 502 });
  }
  return new Response("ok");
});
