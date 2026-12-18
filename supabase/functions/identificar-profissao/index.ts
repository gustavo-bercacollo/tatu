// #235: quando a IA do celular não sabe a profissão, pergunta ao Claude
// Haiku 5.5. Só responde uma profissão da lista que o app manda (o
// catálogo), nunca inventa. Desligada até ia_haiku_ligada = 1 e a chave
// ANTHROPIC_API_KEY existir. Limites e memória ficam no banco
// (ia_preparar / ia_guardar).

import Anthropic from "npm:@anthropic-ai/sdk";
import { createClient } from "npm:@supabase/supabase-js@2";

const servidor = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

// O app no navegador (link) pergunta antes de cada chamada (CORS); sem
// estas respostas, o navegador bloqueia e o app mostra "Sem conexão".
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function responder(corpo: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

// Texto sem sentido não vai à IA (o app também confere).
function semSentido(texto: string) {
  const palavras = texto.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    .split(/[^a-z]+/).filter((w) => w.length > 0);
  if (palavras.length < 3) return true;
  const boas = palavras.filter((w) =>
    /[aeiou]/.test(w) && !/(.)\1\1/.test(w) && !/[^aeiou]{4,}/.test(w) &&
    !/^(.{2,3})\1+$/.test(w) &&
    !/qwe|wer|asd|sdf|dfg|fgh|ghj|hjk|jkl|zxc|xcv|cvb|vbn/.test(w)
  ).length;
  return boas < Math.max(2, Math.ceil(palavras.length * 0.6));
}

async function md5(t: string) {
  const b = await crypto.subtle.digest("MD5", new TextEncoder().encode(t));
  return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
}

const INSTRUCOES =
  "Você ajuda o app Tatu a descobrir qual profissional resolve o pedido de um " +
  "cliente brasileiro. Leia a descrição e escolha, da lista de profissões, a " +
  "que resolve. Se duas ou três podem resolver, devolva até 3, da mais " +
  "provável para a menos. Se a descrição não diz o que é, ou nenhuma da " +
  "lista resolve, devolva a lista vazia. Nunca devolva profissão fora da lista.";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return responder({ erro: "metodo" }, 405);
  const daPessoa = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
  );
  const { data: login } = await daPessoa.auth.getUser();
  if (!login?.user) return responder({ erro: "sem_login" }, 401);

  const p = await req.json().catch(() => ({}));
  const texto = String(p.texto ?? "").trim().slice(0, 600);
  const distancia = p.distancia === true;
  const opcoes = Array.isArray(p.opcoes)
    ? [...new Set((p.opcoes as unknown[]).map(String).filter((o) => o.length > 0 && o.length <= 60))]
      .slice(0, 200)
    : [];
  if (opcoes.length === 0 || semSentido(texto)) return responder({ profissoes: [] });

  const normal = texto.toLowerCase().replace(/\s+/g, " ");
  const chave = await md5(`${distancia ? "d" : "l"}|${normal}`);
  const { data: prep, error } = await daPessoa.rpc("ia_preparar", { p_chave: chave });
  if (error) {
    // Limite atingido: o app segue sem a IA do servidor.
    return responder({ profissoes: [], limite: true });
  }
  if (!prep?.ligada) return responder({ profissoes: [], desligada: true });
  if (Array.isArray(prep.guardada)) {
    return responder({ profissoes: (prep.guardada as string[]).filter((x) => opcoes.includes(x)) });
  }
  if (!Deno.env.get("ANTHROPIC_API_KEY")) return responder({ profissoes: [], desligada: true });

  try {
    const claude = new Anthropic();
    const r = await claude.messages.create({
      model: "claude-haiku-5-5",
      max_tokens: 1024,
      system: INSTRUCOES,
      output_config: {
        effort: "low",
        format: {
          type: "json_schema",
          schema: {
            type: "object",
            properties: {
              profissoes: {
                type: "array",
                items: { type: "string", enum: opcoes },
                maxItems: 3,
              },
            },
            required: ["profissoes"],
            additionalProperties: false,
          },
        },
      },
      messages: [{
        role: "user",
        content: `Atendimento ${distancia ? "à distância" : "no local"}.\n` +
          `Profissões: ${opcoes.join("; ")}\n\nDescrição do cliente:\n${texto}`,
      }],
    });
    if (r.stop_reason === "refusal") return responder({ profissoes: [] });
    const bloco = r.content.find((b) => b.type === "text");
    const lidas = bloco && bloco.type === "text"
      ? (JSON.parse(bloco.text).profissoes as unknown[] ?? []).map(String)
      : [];
    const profissoes = lidas.filter((x) => opcoes.includes(x)).slice(0, 3);
    await servidor.rpc("ia_guardar", { p_chave: chave, p_profissoes: profissoes });
    return responder({ profissoes });
  } catch (e) {
    console.error("haiku", e instanceof Error ? e.message : e);
    return responder({ profissoes: [] });
  }
});
