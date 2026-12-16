// Issue #198 (RN-357): a única função que fala com o fornecedor de
// verificação (Didit). A chave fica só aqui, no segredo DIDIT_API_KEY
// (Edge Functions → Secrets); nunca no app nem no repositório.
//
// Exige login (verify_jwt = true): quem chama é o app, com o token da pessoa.
// O banco diz quem ela é, se já foi aprovada nesse tipo (cada pessoa é
// conferida uma vez) e se passou do limite do dia (RN-350); só então a
// função consulta o Didit e grava o resumo em `verificacoes`.
//
// Hoje: `cpf_receita` (CPF + nascimento na Receita, RN-111). Os outros tipos
// entram nas próximas issues (#200 selfie, #201 plano B, #204 antecedentes).
// Falha do fornecedor nunca aprova (RN-357).

import { createClient } from "npm:@supabase/supabase-js@2";

const DIDIT = "https://verification.didit.me/v3/database-validation/";
const MSG_ERRO = "Não deu para conferir agora. Tente em instantes.";

const servidor = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Situacao = "aprovado" | "recusado_corrigivel" | "duvida" | "recusado" | "erro";

function responder(corpo: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// Resposta do Didit → situação do Tatu. "Declined" no CPF quer dizer que
// CPF e nascimento não batem: a pessoa pode digitar de novo (corrigível).
// Recusa definitiva só depois de uma pessoa revisar (RN-357), nunca aqui.
function situacaoDoDidit(status: string | undefined): Situacao {
  if (status === "Approved") return "aprovado";
  if (status === "In Review") return "duvida";
  if (status === "Declined") return "recusado_corrigivel";
  return "erro";
}

async function consultarCpf(cpf: string, nascimento: string, pessoa: string) {
  const chave = Deno.env.get("DIDIT_API_KEY");
  if (!chave) throw new Error("sem DIDIT_API_KEY");
  const r = await fetch(DIDIT, {
    method: "POST",
    headers: { "x-api-key": chave, "Content-Type": "application/json" },
    body: JSON.stringify({
      issuing_state: "BRA",
      services: ["bra_cpf"],
      tax_number: cpf,
      date_of_birth: nascimento,
      vendor_data: pessoa,
      // Não guardar a consulta no Didit além do necessário (RN-73).
      save_api_request: false,
    }),
    signal: AbortSignal.timeout(20000),
  });
  const corpo = await r.json().catch(() => ({}));
  return { http: r.status, corpo };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return responder({ erro: "metodo" }, 405);

  // O login da pessoa vem no cabeçalho; o banco descobre quem é.
  const daPessoa = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
  );

  // Sem login de uma pessoa (só a chave pública do app): nada a fazer.
  const { data: login } = await daPessoa.auth.getUser();
  if (!login?.user) return responder({ erro: "sem_login" }, 401);

  let pedido: { tipo?: string; cpf?: string; nascimento?: string };
  try {
    pedido = await req.json();
  } catch {
    return responder({ erro: "pedido_invalido" }, 400);
  }
  const tipo = pedido.tipo ?? "";
  if (tipo !== "cpf_receita") return responder({ erro: "tipo_ainda_nao" }, 400);

  const cpf = (pedido.cpf ?? "").replace(/\D/g, "");
  const nascimento = pedido.nascimento ?? "";
  if (!/^\d{11}$/.test(cpf) || !/^\d{4}-\d{2}-\d{2}$/.test(nascimento)) {
    return responder({ erro: "dados_invalidos" }, 400);
  }

  const prep = await daPessoa.rpc("verificacao_preparar", { p_tipo: tipo });
  if (prep.error) {
    const sem = prep.error.message.includes("sem_conta");
    return responder({ erro: sem ? "sem_conta" : "servidor" }, sem ? 401 : 500);
  }
  const p = prep.data as {
    pessoa_id: string;
    ja_aprovado: boolean;
    limite_atingido: boolean;
    preco: number;
  };
  if (p.ja_aprovado) return responder({ situacao: "aprovado", ja_conferido: true });
  if (p.limite_atingido) {
    return responder({ erro: "limite", mensagem: "Muitas consultas de CPF hoje. Tente amanhã." }, 429);
  }

  let situacao: Situacao = "erro";
  let resultado: Record<string, unknown> = {};
  let sessao: string | null = null;
  let custo = 0;
  let paraApp: Record<string, unknown> = {};
  try {
    const { http, corpo } = await consultarCpf(cpf, nascimento, p.pessoa_id);
    const dv = corpo?.database_validation ?? {};
    const v = (dv.validations ?? [])[0] ?? {};
    sessao = corpo?.request_id ?? null;
    if (http === 200) {
      situacao = situacaoDoDidit(dv.status);
      const fonte = v.source_data ?? {};
      resultado = {
        outcome_code: v.outcome_code ?? null,
        match_type: dv.match_type ?? null,
        menor_18: fonte.minor_under_18 ?? null,
      };
      // Cobrado quando a fonte respondeu (aprovado, dúvida ou não bate);
      // a chave de teste (sk_test_, sandbox) nunca cobra.
      const teste = (Deno.env.get("DIDIT_API_KEY") ?? "").startsWith("sk_test_");
      if (situacao !== "erro" && !teste) custo = p.preco;
      if (situacao === "aprovado") {
        paraApp = {
          nome: [fonte.first_name, fonte.last_name].filter(Boolean).join(" ") || null,
          menor_18: fonte.minor_under_18 === true,
        };
      }
    } else {
      // 400/401/403/429/502: nada cobrado; guarda só o código.
      resultado = { http, codigo: corpo?.code ?? null };
    }
  } catch (e) {
    resultado = { falha: String(e).slice(0, 120) };
  }

  const gravou = await servidor.from("verificacoes").insert({
    pessoa_id: p.pessoa_id,
    tipo,
    situacao,
    resultado,
    sessao_didit: sessao,
    custo_centavos_usd: custo,
  });
  if (gravou.error) console.error("verificacoes:", gravou.error.message);

  if (situacao === "erro") return responder({ situacao, mensagem: MSG_ERRO }, 503);
  return responder({ situacao, ...paraApp });
});
