// #204 (RN-358): renova a certidão de antecedentes a cada 12 meses (e confere
// quem foi aprovado antes de ela ser ligada). Quem chama é o banco (pg_cron
// → pg_net, uma vez por dia), sem login (verify_jwt = false), com o
// cabeçalho x-tatu-segredo. Só faz algo com verif_antecedentes_ligado = 1.
// "Nada consta": segue. "Consta", inconclusiva ou falha: o cadastro volta
// para "em análise" (sai do ar) e uma pessoa do Tatu revisa; nunca recusa
// sozinho. A consulta é a mesma de verificar-identidade (antecedentesOk).

import { createClient } from "npm:@supabase/supabase-js@2";

const DIDIT = "https://verification.didit.me/v3/database-validation/";
const servidor = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);
let segredo: string | null = null;

async function segredoCerto(recebido: string): Promise<boolean> {
  if (!segredo) {
    const { data, error } = await servidor.rpc("segredo_avisos");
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

async function conferir(pessoa: string, cpf: string, nascimento: string, nome: string) {
  const chave = Deno.env.get("DIDIT_API_KEY") ?? "";
  const teste = chave.startsWith("sk_test_");
  const partes = nome.trim().split(/\s+/);
  let situacao = "duvida";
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
        renovacao: true,
      };
      if (!teste) {
        const { data: preco } = await servidor.from("configuracoes")
          .select("valor").eq("chave", "verif_preco_antecedentes").maybeSingle();
        custo = preco?.valor ?? 20;
      }
      if (dv.status === "Approved" && !consta && (nada || teste)) situacao = "aprovado";
      else resultado = { ...resultado, motivo: consta ? "antecedentes_consta" : "antecedentes_inconclusivo" };
    } else {
      resultado = { http: r.status, motivo: "antecedentes_falha", renovacao: true };
    }
  } catch (e) {
    resultado = { falha: String(e).slice(0, 120), motivo: "antecedentes_falha", renovacao: true };
  }
  await servidor.from("verificacoes").insert({
    pessoa_id: pessoa, tipo: "antecedentes", situacao, resultado,
    sessao_didit: sessao, custo_centavos_usd: custo,
  });
  if (situacao !== "aprovado") {
    await servidor.from("profissionais")
      .update({ verificacao: "em_analise", online: false })
      .eq("pessoa_id", pessoa).eq("verificacao", "aprovada");
  }
  return situacao;
}

Deno.serve(async (req) => {
  const recebido = req.headers.get("x-tatu-segredo") ?? "";
  if (recebido.length < 32 || !(await segredoCerto(recebido))) {
    return new Response("não autorizado", { status: 401 });
  }
  const { data: lista, error } = await servidor.rpc("antecedentes_a_renovar");
  if (error) return new Response("banco", { status: 500 });
  const feitos: string[] = [];
  for (const p of (lista ?? []) as { pessoa_id: string; cpf: string; nascimento: string; nome: string }[]) {
    feitos.push(await conferir(p.pessoa_id, p.cpf, p.nascimento ?? "", p.nome ?? ""));
  }
  return new Response(JSON.stringify({ conferidos: feitos.length }), {
    headers: { "Content-Type": "application/json" },
  });
});
