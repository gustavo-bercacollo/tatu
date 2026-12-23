// Rodar: node --test supabase/functions/enviar-email/envios.test.ts
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  enviosDoGancho,
  fraseEntrar,
  fraseIgnorar,
  textoDoMotivo,
} from "./envios.ts";
import { modeloCodigo } from "./modelo.ts";

test("entrar: um código, para o e-mail da conta", () => {
  assert.deepEqual(
    enviosDoGancho({
      user: { email: "a@t.invalid" },
      email_data: { token: "111111", token_new: "", email_action_type: "magiclink" },
    }),
    [{ para: "a@t.invalid", codigo: "111111", motivo: "entrar" }],
  );
});

test("trocar: token vai para o atual e token_new para o novo", () => {
  assert.deepEqual(
    enviosDoGancho({
      user: { email: "a@t.invalid", new_email: "b@t.invalid" },
      email_data: { token: "111111", token_new: "222222", email_action_type: "email_change" },
    }),
    [
      { para: "a@t.invalid", codigo: "111111", motivo: "trocar_atual" },
      { para: "b@t.invalid", codigo: "222222", motivo: "trocar_novo" },
    ],
  );
});

test("um código só: vai para o novo, nunca para o atual", () => {
  for (const d of [{ token: "111111", token_new: "" }, { token: "", token_new: "111111" }]) {
    assert.deepEqual(
      enviosDoGancho({
        user: { email: "a@t.invalid", new_email: "b@t.invalid" },
        email_data: { ...d, email_action_type: "email_change" },
      }),
      [{ para: "b@t.invalid", codigo: "111111", motivo: "trocar_novo" }],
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
