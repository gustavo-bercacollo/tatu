// Rodar: node --test supabase/functions/enviar-email/envios.test.ts
import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import {
  enviosDoGancho,
  fraseEntrar,
  fraseIgnorar,
  textoDoMotivo,
  trocaDeEmail,
} from "./envios.ts";
import { modeloCodigo } from "./modelo.ts";

const conta = (email: string, codigo: string) =>
  createHash("sha224").update(email + codigo).digest("hex");

test("entrar: um código, para o e-mail da conta", () => {
  assert.deepEqual(
    enviosDoGancho({
      user: { email: "a@t.invalid" },
      email_data: { token: "111111", token_new: "", email_action_type: "magiclink" },
    }),
    { agora: { para: "a@t.invalid", codigo: "111111", motivo: "entrar" } },
  );
});

// O do atual é sempre 111111; o do novo, 222222.
const certo = {
  agora: { para: "a@t.invalid", codigo: "111111", motivo: "trocar_atual" },
  depois: { para: "b@t.invalid", codigo: "222222", motivo: "trocar_novo" },
};
const contaAtual = conta("a@t.invalid", "111111");
const contaNovo = conta("b@t.invalid", "222222");

test("trocar: o do atual sai agora e o do novo espera", () => {
  for (
    const d of [
      { token: "111111", token_new: "222222", token_hash: contaNovo, token_hash_new: contaAtual },
      { token: "111111", token_new: "222222", token_hash: "pkce_" + contaNovo, token_hash_new: "pkce_" + contaAtual },
      // Sem as contas, vale a documentação.
      { token: "111111", token_new: "222222" },
      // Vieram invertidos: a conta corrige.
      { token: "222222", token_new: "111111", token_hash: contaAtual, token_hash_new: contaNovo },
      { token: "222222", token_new: "111111", token_hash: contaNovo, token_hash_new: contaAtual },
    ]
  ) {
    assert.deepEqual(
      enviosDoGancho({
        user: { email: "a@t.invalid", new_email: "b@t.invalid" },
        email_data: { ...d, email_action_type: "email_change" },
      }),
      certo,
    );
  }
});

test("um código só: vai para o novo, nunca para o atual", () => {
  for (const d of [{ token: "111111", token_new: "" }, { token: "", token_new: "111111" }]) {
    assert.deepEqual(
      enviosDoGancho({
        user: { email: "a@t.invalid", new_email: "b@t.invalid" },
        email_data: { ...d, email_action_type: "email_change" },
      }),
      { agora: { para: "b@t.invalid", codigo: "111111", motivo: "trocar_novo" } },
    );
  }
});

test("o modelo tem as frases que mudam, e elas mudam", () => {
  assert.ok(modeloCodigo.includes(fraseEntrar));
  assert.ok(modeloCodigo.includes(fraseIgnorar));
  assert.equal(textoDoMotivo(modeloCodigo, "entrar"), modeloCodigo);
  const atual = textoDoMotivo(modeloCodigo, "trocar_atual");
  assert.ok(atual.includes("trocar o e-mail da sua conta"));
  assert.ok(!atual.includes(fraseIgnorar));
  assert.ok(!textoDoMotivo(modeloCodigo, "trocar_novo").includes(fraseEntrar));
});

test("#368: só trocar um e-mail que já existe passa pelo limite de trocas", () => {
  const gancho = (tipo: string, email?: string) => ({
    user: { email, new_email: "b@t.invalid" },
    email_data: { token: "111111", email_action_type: tipo },
  });
  assert.equal(trocaDeEmail(gancho("email_change", "a@t.invalid")), true);
  assert.equal(trocaDeEmail(gancho("email_change")), false);
  assert.equal(trocaDeEmail(gancho("email_change", "")), false);
  assert.equal(trocaDeEmail(gancho("magiclink", "a@t.invalid")), false);
});
