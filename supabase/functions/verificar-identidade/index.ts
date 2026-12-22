// Issue #198 (RN-357): a única função que fala com o fornecedor de
// verificação (Didit). A chave fica só aqui, no segredo DIDIT_API_KEY
// (Edge Functions → Secrets); nunca no app nem no repositório.
//
// Exige login (verify_jwt = true): quem chama é o app, com o token da pessoa.
// O banco diz quem ela é, se já foi aprovada nesse tipo (cada pessoa é
// conferida uma vez) e se passou do limite do dia (RN-350); só então a
// função consulta o Didit e grava o resumo em `verificacoes`.
//
// Tipos: `cpf_receita` (CPF + nascimento na Receita, RN-111) e `cpf_selfie`
// (#200: selfie ao vivo comparada com a foto oficial ligada ao CPF, com o
// CPF e a data já guardados), `documento_selfie` (#201, plano B) e os
// antecedentes na aprovação (#204, desligados até o advogado).
// Falha do fornecedor nunca aprova (RN-357).

import { createClient } from "npm:@supabase/supabase-js@2";

const DIDIT = "https://verification.didit.me/v3/database-validation/";
const DIDIT_VIDA = "https://verification.didit.me/v3/passive-liveness/";
const DIDIT_DOC = "https://verification.didit.me/v3/id-verification/";
const DIDIT_ROSTO = "https://verification.didit.me/v3/face-match/";
// RN-357: depois de 3 selfies ruins, uma pessoa do Tatu revisa.
const TENTATIVAS_SELFIE = 3;
const MSG_ERRO = "Não deu para conferir agora. Tente em instantes.";

const servidor = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Situacao = "aprovado" | "recusado_corrigivel" | "duvida" | "recusado" | "erro";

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

// Prova de vida passiva: a selfie é de uma pessoa ao vivo (não foto de foto).
async function provaDeVida(chave: string, selfie: Blob, pessoa: string) {
  const form = new FormData();
  form.append("user_image", selfie, "selfie.jpg");
  form.append("vendor_data", pessoa);
  form.append("save_api_request", "false");
  const r = await fetch(DIDIT_VIDA, {
    method: "POST",
    headers: { "x-api-key": chave },
    body: form,
    signal: AbortSignal.timeout(20000),
  });
  const corpo = await r.json().catch(() => ({}));
  return { http: r.status, corpo };
}

// Rosto da selfie × foto oficial ligada ao CPF (Unico, pelo Didit).
async function rostoComGoverno(
  chave: string, cpf: string, nascimento: string, selfie: Blob, pessoa: string,
) {
  const form = new FormData();
  form.append("issuing_state", "BRA");
  form.append("services", JSON.stringify(["bra_unico_idcloud"]));
  form.append("tax_number", cpf);
  form.append("date_of_birth", nascimento);
  form.append("selfie", selfie, "selfie.jpg");
  form.append("consent", "true");
  form.append("vendor_data", pessoa);
  form.append("save_api_request", "false");
  const r = await fetch(DIDIT, {
    method: "POST",
    headers: { "x-api-key": chave },
    body: form,
    signal: AbortSignal.timeout(30000),
  });
  const corpo = await r.json().catch(() => ({}));
  return { http: r.status, corpo };
}

// Por que a selfie não serviu (o app mostra a dica certa na V6).
function motivoDaSelfie(avisos: { feature?: string; short_description?: string; log_type?: string }[]) {
  const t = JSON.stringify(avisos ?? []);
  if (t.includes("NO_FACE_DETECTED")) return "sem_rosto";
  if (t.includes("MULTIPLE_FACES")) return "varios_rostos";
  return "pouca_luz";
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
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

  let pedido: {
    tipo?: string; cpf?: string; nascimento?: string; guardado?: boolean;
    selfie?: string; frente?: string; verso?: string;
  };
  try {
    pedido = await req.json();
  } catch {
    return responder({ erro: "pedido_invalido" }, 400);
  }
  const tipo = pedido.tipo ?? "";
  if (tipo === "cpf_selfie") return await selfie(daPessoa, pedido.selfie ?? "");
  if (tipo === "documento_selfie") {
    return await documento(daPessoa, pedido.frente ?? "", pedido.verso ?? "", pedido.selfie ?? "");
  }
  if (tipo !== "cpf_receita") return responder({ erro: "tipo_ainda_nao" }, 400);

  // `guardado`: conta antiga que já tem CPF e data no servidor, guardados
  // antes da consulta existir; confere com eles (#199).
  let cpf = (pedido.cpf ?? "").replace(/\D/g, "");
  let nascimento = pedido.nascimento ?? "";
  if (!pedido.guardado &&
      (!/^\d{11}$/.test(cpf) || !/^\d{4}-\d{2}-\d{2}$/.test(nascimento))) {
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
  if (pedido.guardado) {
    const { data: eu, error: semLer } = await servidor.from("pessoas")
      .select("cpf, nascimento").eq("id", p.pessoa_id).single();
    // Não conseguiu ler: é falha nossa, nunca "não bate".
    if (semLer) {
      console.error("pessoas:", semLer.message);
      return responder({ situacao: "erro", mensagem: MSG_ERRO }, 503);
    }
    cpf = eu?.cpf ?? "";
    nascimento = eu?.nascimento ?? "";
    // Sem a data guardada não dá para conferir: o app pede no "Quase lá".
    if (!/^\d{11}$/.test(cpf) || !/^\d{4}-\d{2}-\d{2}$/.test(nascimento)) {
      return responder({ situacao: "recusado_corrigivel", sem_dados: true });
    }
  }
  // RN-01: um CPF, uma conta. Confere antes de pagar a consulta.
  const { data: outro, error: semConferir } = await servidor.from("pessoas")
    .select("id").eq("cpf", cpf).neq("id", p.pessoa_id).limit(1);
  if (semConferir) {
    console.error("pessoas:", semConferir.message);
    return responder({ situacao: "erro", mensagem: MSG_ERRO }, 503);
  }
  if (outro && outro.length > 0) return responder({ erro: "cpf_em_uso" }, 409);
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
          // Chave de teste devolve um nome inventado: não usar.
          nome: teste
            ? null
            : [fonte.first_name, fonte.last_name].filter(Boolean).join(" ") || null,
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

  // Aprovado: o servidor guarda CPF, data e nome da Receita na conta (o app
  // não escolhe outro CPF depois; RN-09).
  // Menor de 18 (RN-110): o app mostra o aviso, nada é guardado na conta e a
  // consulta não vale como CPF conferido.
  const menor = situacao === "aprovado" && paraApp.menor_18 === true;
  if (situacao === "aprovado" && !menor) {
    const nome = (paraApp.nome as string | null) ?? null;
    const salvou = await servidor.from("pessoas").update({
      cpf,
      nascimento,
      ...(nome ? { nome } : {}),
    }).eq("id", p.pessoa_id);
    // Sem guardar, não vale: aprovar aqui travaria a conta com o CPF antigo.
    if (salvou.error) {
      console.error("pessoas:", salvou.error.message);
      situacao = "erro";
      resultado = { ...resultado, falha: "nao_guardou" };
    }
  }

  const gravou = await servidor.from("verificacoes").insert({
    pessoa_id: p.pessoa_id,
    tipo,
    situacao: menor ? "recusado" : situacao,
    resultado,
    sessao_didit: sessao,
    custo_centavos_usd: custo,
  });
  if (gravou.error) console.error("verificacoes:", gravou.error.message);

  if (situacao === "erro") return responder({ situacao, mensagem: MSG_ERRO }, 503);
  return responder({ situacao, ...paraApp });
});

// #200 (RN-357): selfie do profissional. CPF e data vêm da conta (RN-09);
// a selfie chega em base64 (JPEG, até 2 MB). Ordem: prova de vida e depois
// o rosto com a foto oficial. Resultados:
// - aprovado: segue (e o CPF fica conferido também);
// - recusado_corrigivel: selfie ruim, tira de novo (até 3 vezes);
// - duvida: uma pessoa do Tatu revisa (RN-357); `plano_b` quando a base não
//   tem foto da pessoa ou não deu para concluir (documento, #201);
// - erro: falha do fornecedor, nunca aprova.
// deno-lint-ignore no-explicit-any
async function selfie(daPessoa: any, base64: string): Promise<Response> {
  let bytes: Uint8Array;
  try {
    bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
  } catch {
    return responder({ erro: "dados_invalidos" }, 400);
  }
  if (bytes.length < 1000 || bytes.length > 2_000_000) {
    return responder({ erro: "selfie_tamanho" }, 400);
  }
  const prep = await daPessoa.rpc("verificacao_preparar", { p_tipo: "cpf_selfie" });
  if (prep.error) {
    const sem = prep.error.message.includes("sem_conta");
    return responder({ erro: sem ? "sem_conta" : "servidor" }, sem ? 401 : 500);
  }
  const p = prep.data as {
    pessoa_id: string; ja_aprovado: boolean; limite_atingido: boolean; preco: number;
  };
  if (p.ja_aprovado) return responder({ situacao: "aprovado", ja_conferido: true });
  if (p.limite_atingido) {
    return responder({ erro: "limite", mensagem: "Muitas tentativas hoje. Tente amanhã." }, 429);
  }
  const { data: eu, error: semLer } = await servidor.from("pessoas")
    .select("cpf, nascimento").eq("id", p.pessoa_id).single();
  if (semLer) {
    console.error("pessoas:", semLer.message);
    return responder({ situacao: "erro", mensagem: MSG_ERRO }, 503);
  }
  const cpf = eu?.cpf ?? "";
  const nascimento = eu?.nascimento ?? "";
  if (!/^\d{11}$/.test(cpf) || !/^\d{4}-\d{2}-\d{2}$/.test(nascimento)) {
    return responder({ erro: "sem_cpf" }, 400);
  }
  // #202: "Pedir selfie de novo" no Painel do time zera as tentativas.
  const { data: liberou } = await servidor.from("decisoes_revisao")
    .select("decidido_em").eq("pessoa_id", p.pessoa_id).eq("decisao", "pedir_selfie")
    .order("decidido_em", { ascending: false }).limit(1).maybeSingle();
  const { count: ruins } = await servidor.from("verificacoes")
    .select("id", { count: "exact", head: true })
    .eq("pessoa_id", p.pessoa_id).eq("tipo", "cpf_selfie")
    .eq("situacao", "recusado_corrigivel")
    .gt("criada_em", liberou?.decidido_em ?? "1970-01-01");
  const tentativa = (ruins ?? 0) + 1;

  const chave = Deno.env.get("DIDIT_API_KEY") ?? "";
  const teste = chave.startsWith("sk_test_");
  const foto = new Blob([bytes], { type: "image/jpeg" });
  const { data: precoVida } = await servidor.from("configuracoes")
    .select("valor").eq("chave", "verif_preco_vida").maybeSingle();

  let situacao: Situacao = "erro";
  let resultado: Record<string, unknown> = {};
  let sessao: string | null = null;
  let custo = 0;
  let motivo: string | null = null;
  let planoB = false;
  try {
    if (!chave) throw new Error("sem DIDIT_API_KEY");
    const vida = await provaDeVida(chave, foto, p.pessoa_id);
    if (vida.http !== 200) {
      resultado = { etapa: "vida", http: vida.http, codigo: vida.corpo?.code ?? null };
    } else {
      if (!teste) custo += precoVida?.valor ?? 10;
      const l = vida.corpo?.liveness ?? {};
      resultado = { vida: l.status ?? null, vida_nota: l.score ?? null };
      if (l.status !== "Approved") {
        const t = JSON.stringify(l.warnings ?? []);
        if (t.includes("FACE_ATTACK") || t.includes("BLOCKLIST")) {
          // Suspeita de fraude: nunca recusa sozinho; uma pessoa revisa.
          situacao = "duvida";
          motivo = "revisao";
        } else {
          situacao = "recusado_corrigivel";
          motivo = motivoDaSelfie(l.warnings);
        }
      } else {
        const rosto = await rostoComGoverno(chave, cpf, nascimento, foto, p.pessoa_id);
        sessao = rosto.corpo?.request_id ?? null;
        if (rosto.http !== 200) {
          resultado = { ...resultado, etapa: "rosto", http: rosto.http, codigo: rosto.corpo?.code ?? null };
        } else {
          if (!teste) custo += p.preco;
          const dv = rosto.corpo?.database_validation ?? {};
          const v = (dv.validations ?? [])[0] ?? {};
          const codigo = v.outcome_code ?? (dv.status === "Approved" ? "MATCH" : null);
          resultado = { ...resultado, outcome_code: codigo, status: dv.status ?? null };
          if (dv.status === "Approved" || codigo === "MATCH") {
            situacao = "aprovado";
          } else if (codigo === "BIOMETRIC_IMAGE_UNUSABLE") {
            situacao = "recusado_corrigivel";
            motivo = "pouca_luz";
          } else if (codigo === "DOCUMENT_NOT_FOUND" || codigo === "INCONCLUSIVE") {
            situacao = "duvida";
            planoB = true;
            motivo = "plano_b";
          } else if (codigo === "REGISTRY_UNAVAILABLE" || codigo === "REGISTRY_ERROR") {
            situacao = "erro";
          } else {
            // Rosto não confere, dados não batem, menor…: uma pessoa revisa.
            situacao = "duvida";
            motivo = "revisao";
          }
        }
      }
    }
  } catch (e) {
    resultado = { falha: String(e).slice(0, 120) };
  }
  // Depois da 3ª selfie ruim, vai para a revisão (RN-357).
  if (situacao === "recusado_corrigivel" && tentativa >= TENTATIVAS_SELFIE) {
    situacao = "duvida";
    motivo = "revisao";
  }
  resultado = { ...resultado, motivo, tentativa };

  const gravou = await servidor.from("verificacoes").insert({
    pessoa_id: p.pessoa_id,
    tipo: "cpf_selfie",
    situacao,
    resultado,
    sessao_didit: sessao,
    custo_centavos_usd: custo,
  });
  if (gravou.error) console.error("verificacoes:", gravou.error.message);
  // #200: a selfie decide a situação do profissional (sem aprovação
  // automática). Aprovado libera os chamados; dúvida fica em análise.
  // #204 (RN-358): antecedentes na aprovação, só se ligados.
  if (situacao === "aprovado" && !(await antecedentesOk(p.pessoa_id, cpf, nascimento))) {
    situacao = "duvida";
    motivo = "revisao";
  }
  if (situacao === "aprovado" || situacao === "duvida") {
    const muda = await servidor.from("profissionais")
      .update({ verificacao: situacao === "aprovado" ? "aprovada" : "em_analise" })
      .eq("pessoa_id", p.pessoa_id).neq("verificacao", "recusada_definitiva");
    if (muda.error) console.error("profissionais:", muda.error.message);
  }
  // A selfie confere com a foto ligada ao CPF: o CPF fica conferido também.
  if (situacao === "aprovado") {
    await servidor.from("verificacoes").insert({
      pessoa_id: p.pessoa_id,
      tipo: "cpf_receita",
      situacao: "aprovado",
      resultado: { pela: "cpf_selfie" },
      custo_centavos_usd: 0,
    });
  }

  if (situacao === "erro") return responder({ situacao, mensagem: MSG_ERRO }, 503);
  return responder({ situacao, motivo, tentativa, plano_b: planoB });
}

// #201 (RN-357): plano B. A base oficial não tem foto da pessoa: frente e
// verso do documento + selfie. Ordem: prova de vida da selfie; o documento
// (leitura e sinais de fraude); o CPF do documento é o da conta (RN-328);
// o rosto da selfie com a foto do documento. Nunca recusa de vez: fraude
// ou rosto diferente vão para uma pessoa do Tatu (duvida).
function deBase64(b: string): Uint8Array | null {
  try {
    return Uint8Array.from(atob(b), (c) => c.charCodeAt(0));
  } catch {
    return null;
  }
}

async function multipart(url: string, chave: string, form: FormData, ms = 30000) {
  const r = await fetch(url, {
    method: "POST",
    headers: { "x-api-key": chave },
    body: form,
    signal: AbortSignal.timeout(ms),
  });
  const corpo = await r.json().catch(() => ({}));
  return { http: r.status, corpo };
}

// deno-lint-ignore no-explicit-any
async function documento(daPessoa: any, frente64: string, verso64: string, selfie64: string): Promise<Response> {
  const frente = deBase64(frente64);
  const verso = verso64 ? deBase64(verso64) : null;
  const rosto = deBase64(selfie64);
  if (!frente || !rosto || (verso64 && !verso)) return responder({ erro: "dados_invalidos" }, 400);
  for (const b of [frente, verso, rosto]) {
    if (b && (b.length < 1000 || b.length > 4_000_000)) {
      return responder({ erro: "foto_tamanho" }, 400);
    }
  }
  const prep = await daPessoa.rpc("verificacao_preparar", { p_tipo: "documento_selfie" });
  if (prep.error) {
    const sem = prep.error.message.includes("sem_conta");
    return responder({ erro: sem ? "sem_conta" : "servidor" }, sem ? 401 : 500);
  }
  const p = prep.data as {
    pessoa_id: string; ja_aprovado: boolean; limite_atingido: boolean; preco: number;
  };
  if (p.ja_aprovado) return responder({ situacao: "aprovado", ja_conferido: true });
  if (p.limite_atingido) {
    return responder({ erro: "limite", mensagem: "Muitas tentativas hoje. Tente amanhã." }, 429);
  }
  const { data: eu, error: semLer } = await servidor.from("pessoas")
    .select("cpf, nascimento").eq("id", p.pessoa_id).single();
  if (semLer) {
    console.error("pessoas:", semLer.message);
    return responder({ situacao: "erro", mensagem: MSG_ERRO }, 503);
  }
  const cpf = eu?.cpf ?? "";
  const nascimento = eu?.nascimento ?? "";

  const chave = Deno.env.get("DIDIT_API_KEY") ?? "";
  const teste = chave.startsWith("sk_test_");
  const jpg = (b: Uint8Array) => new Blob([b], { type: "image/jpeg" });

  let situacao: Situacao = "erro";
  let resultado: Record<string, unknown> = {};
  let custo = 0;
  let motivo: string | null = null;
  let sessao: string | null = null;
  try {
    if (!chave) throw new Error("sem DIDIT_API_KEY");
    // 1. Selfie ao vivo.
    const vida = await provaDeVida(chave, jpg(rosto), p.pessoa_id);
    const l = vida.corpo?.liveness ?? {};
    if (vida.http !== 200) {
      resultado = { etapa: "vida", http: vida.http };
      throw new Error("vida");
    }
    resultado = { vida: l.status ?? null };
    if (l.status !== "Approved") {
      const t = JSON.stringify(l.warnings ?? []);
      if (t.includes("FACE_ATTACK") || t.includes("BLOCKLIST")) {
        situacao = "duvida"; motivo = "revisao";
      } else {
        situacao = "recusado_corrigivel"; motivo = motivoDaSelfie(l.warnings);
      }
    } else {
      // 2. Documento.
      const fd = new FormData();
      fd.append("front_image", jpg(frente), "frente.jpg");
      if (verso) fd.append("back_image", jpg(verso), "verso.jpg");
      fd.append("minimum_age", "18");
      fd.append("vendor_data", p.pessoa_id);
      fd.append("save_api_request", "false");
      const doc = await multipart(DIDIT_DOC, chave, fd);
      sessao = doc.corpo?.request_id ?? null;
      const iv = doc.corpo?.id_verification ?? {};
      const avisos = JSON.stringify(iv.warnings ?? []);
      if (doc.http === 400) {
        situacao = "recusado_corrigivel"; motivo = "documento_ilegivel";
        resultado = { ...resultado, documento: "ilegivel" };
      } else if (doc.http !== 200) {
        resultado = { ...resultado, etapa: "documento", http: doc.http };
        throw new Error("documento");
      } else {
        resultado = { ...resultado, documento: iv.status ?? null, tipo_doc: iv.document_type ?? null };
        const numDoc = String(iv.personal_number ?? "").replace(/\D/g, "");
        const fraude = ["SCREEN_CAPTURE", "PRINTED_COPY", "PORTRAIT_MANIPULATION", "SPECIMEN"]
          .some((w) => avisos.includes(w));
        if (fraude || iv.status === "In Review") {
          situacao = "duvida"; motivo = "revisao";
        } else if (avisos.includes("MINIMUM_AGE_NOT_MET")) {
          situacao = "duvida"; motivo = "revisao";
        } else if (avisos.includes("DOCUMENT_EXPIRED")) {
          situacao = "recusado_corrigivel"; motivo = "documento_vencido";
        } else if (iv.status === "Declined") {
          situacao = "recusado_corrigivel"; motivo = "documento_ilegivel";
        } else if (!teste && numDoc.length === 11 && numDoc !== cpf) {
          // RN-328: o documento precisa ser da pessoa da conta.
          situacao = "recusado_corrigivel"; motivo = "outra_pessoa";
        } else if (!teste && iv.date_of_birth && nascimento && iv.date_of_birth !== nascimento) {
          situacao = "duvida"; motivo = "revisao";
        } else {
          // 3. Rosto da selfie × foto do documento.
          const retrato = typeof iv.portrait_image === "string" && !iv.portrait_image.startsWith("http")
            ? deBase64(iv.portrait_image.replace(/^data:[^,]*,/, ""))
            : null;
          if (!retrato) {
            situacao = teste ? "aprovado" : "duvida";
            motivo = teste ? null : "revisao";
          } else {
            const fm = new FormData();
            fm.append("user_image", jpg(rosto), "selfie.jpg");
            fm.append("ref_image", jpg(retrato), "documento.jpg");
            fm.append("vendor_data", p.pessoa_id);
            fm.append("save_api_request", "false");
            const m = await multipart(DIDIT_ROSTO, chave, fm);
            if (m.http !== 200) {
              resultado = { ...resultado, etapa: "rosto", http: m.http };
              throw new Error("rosto");
            }
            const st = m.corpo?.face_match?.status;
            resultado = { ...resultado, rosto: st ?? null, rosto_nota: m.corpo?.face_match?.score ?? null };
            if (st === "Approved") situacao = "aprovado";
            else { situacao = "duvida"; motivo = "revisao"; }
          }
        }
      }
    }
    if (!teste && situacao !== "erro") custo = p.preco;
  } catch (e) {
    if (!resultado.etapa) resultado = { ...resultado, falha: String(e).slice(0, 120) };
    situacao = "erro";
  }
  resultado = { ...resultado, motivo };

  const gravou = await servidor.from("verificacoes").insert({
    pessoa_id: p.pessoa_id,
    tipo: "documento_selfie",
    situacao,
    resultado,
    sessao_didit: sessao,
    custo_centavos_usd: custo,
  });
  if (gravou.error) console.error("verificacoes:", gravou.error.message);
  // #204 (RN-358): antecedentes na aprovação, só se ligados.
  if (situacao === "aprovado" && !(await antecedentesOk(p.pessoa_id, cpf, nascimento))) {
    situacao = "duvida";
    motivo = "revisao";
  }
  if (situacao === "aprovado" || situacao === "duvida") {
    const muda = await servidor.from("profissionais")
      .update({ verificacao: situacao === "aprovado" ? "aprovada" : "em_analise" })
      .eq("pessoa_id", p.pessoa_id).neq("verificacao", "recusada_definitiva");
    if (muda.error) console.error("profissionais:", muda.error.message);
  }
  if (situacao === "erro") return responder({ situacao, mensagem: MSG_ERRO }, 503);
  return responder({ situacao, motivo, tentativa: 1, plano_b: false });
}

// #204 (RN-358): certidão de antecedentes da Polícia Federal, pelo Didit.
// Desligada até o advogado responder (configuracoes.verif_antecedentes_ligado
// = 0). "Nada consta": segue. "Consta", inconclusiva ou falha: uma pessoa do
// Tatu revisa (nunca recusa sozinho). Guarda só o resultado e a validade; a
// RLS nunca mostra antecedentes no app. A mesma consulta está em
// renovar-antecedentes (renovação a cada 12 meses).
async function antecedentesOk(pessoa: string, cpf: string, nascimento: string): Promise<boolean> {
  const { data: ligado } = await servidor.from("configuracoes")
    .select("valor").eq("chave", "verif_antecedentes_ligado").maybeSingle();
  if ((ligado?.valor ?? 0) !== 1) return true;
  // #203: a cliente verificada (só mulheres) não passa por antecedentes.
  const { count: prof } = await servidor.from("profissionais")
    .select("pessoa_id", { count: "exact", head: true }).eq("pessoa_id", pessoa);
  if (!prof) return true;
  const chave = Deno.env.get("DIDIT_API_KEY") ?? "";
  const teste = chave.startsWith("sk_test_");
  const { data: eu } = await servidor.from("pessoas").select("nome").eq("id", pessoa).single();
  const partes = String(eu?.nome ?? "").trim().split(/\s+/);
  let situacao: Situacao = "erro";
  let resultado: Record<string, unknown> = {};
  let sessao: string | null = null;
  let custo = 0;
  try {
    const r = await fetch(DIDIT, {
      method: "POST",
      headers: { "x-api-key": chave, "Content-Type": "application/json" },
      body: JSON.stringify({
        issuing_state: "BRA",
        services: ["bra_antecedentes_criminais_pf"],
        consent: true,
        tax_number: cpf,
        first_name: partes[0] ?? "",
        last_name: partes.slice(1).join(" "),
        date_of_birth: nascimento || undefined,
        vendor_data: pessoa,
        save_api_request: false,
      }),
      signal: AbortSignal.timeout(30000),
    });
    const corpo = await r.json().catch(() => ({}));
    sessao = corpo?.request_id ?? null;
    if (r.status === 200) {
      const dv = corpo?.database_validation ?? {};
      const fonte = ((dv.validations ?? [])[0] ?? {}).source_data ?? {};
      const consta = fonte.criminal_record_found === true;
      const nada = String(fonte.certificate_status ?? "").toUpperCase().includes("NADA CONSTA");
      resultado = {
        certidao: fonte.certificate_status ?? null,
        validade: fonte.certificate_valid_until ?? fonte.expiration_date ?? null,
      };
      // Cobrado também quando inconclusivo.
      if (!teste) {
        const { data: preco } = await servidor.from("configuracoes")
          .select("valor").eq("chave", "verif_preco_antecedentes").maybeSingle();
        custo = preco?.valor ?? 20;
      }
      if (dv.status === "Approved" && !consta && (nada || teste)) situacao = "aprovado";
      else {
        situacao = "duvida";
        resultado = { ...resultado, motivo: consta ? "antecedentes_consta" : "antecedentes_inconclusivo" };
      }
    } else {
      resultado = { http: r.status, codigo: corpo?.code ?? null };
    }
  } catch (e) {
    resultado = { falha: String(e).slice(0, 120) };
  }
  if (situacao === "erro") {
    situacao = "duvida";
    resultado = { ...resultado, motivo: "antecedentes_falha" };
  }
  const gravou = await servidor.from("verificacoes").insert({
    pessoa_id: pessoa, tipo: "antecedentes", situacao, resultado,
    sessao_didit: sessao, custo_centavos_usd: custo,
  });
  if (gravou.error) console.error("antecedentes:", gravou.error.message);
  return situacao === "aprovado";
}
