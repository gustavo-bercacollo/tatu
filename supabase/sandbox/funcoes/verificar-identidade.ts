// SÓ PARA A SANDBOX (#399): no lugar da função de verdade, sem Didit e sem
// chave nenhuma. Só diz se o banco já tem a aprovação da conta inventada
// (private.sandbox_zerar). Publicada à mão no painel da sandbox.
Deno.serve(async (req) => {
  const r = await fetch(Deno.env.get("SUPABASE_URL") + "/rest/v1/rpc/verificacao_preparar", {
    method: "POST",
    headers: {
      apikey: Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      Authorization: req.headers.get("Authorization") ?? "",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ p_tipo: "cpf_receita" }),
  });
  const p = await r.json().catch(() => ({}));
  const ok = r.ok && p.ja_aprovado === true;
  return Response.json({ situacao: ok ? "aprovado" : "erro" });
});
