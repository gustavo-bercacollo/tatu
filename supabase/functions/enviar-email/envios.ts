// O que mandar em cada pedido do gancho (sem rede, para dar para testar:
// envios.test.ts).
//
// #337 (RN-373): na troca de e-mail, com "Secure email change" ligado, vêm
// dois códigos de uma vez. O do e-mail ATUAL sai na hora; o do NOVO só depois
// que o atual foi confirmado (migração 20261224000001). Os nomes do Supabase
// enganam, então quem diz de quem é cada código é a conta que ele mesmo faz:
// sha224(e-mail + código). Com a opção desligada (ou conta sem e-mail) vem um
// código só, para o novo.

import { createHash } from "node:crypto";

export type Gancho = {
  user: { id?: string; email?: string; new_email?: string };
  email_data: {
    token: string;
    token_new?: string;
    token_hash?: string;
    token_hash_new?: string;
    email_action_type: string;
  };
};

export type Envio = {
  para: string;
  codigo: string;
  motivo: "entrar" | "trocar_atual" | "trocar_novo";
};

/** `agora` sai já; `depois` espera o e-mail atual confirmar. */
export type Envios = { agora: Envio; depois?: Envio };

/** Troca de verdade: pôr o primeiro e-mail da conta não conta (#368). */
export function trocaDeEmail({ user, email_data: d }: Gancho): boolean {
  return d.email_action_type === "email_change" && !!user.email;
}

export function enviosDoGancho({ user, email_data: d }: Gancho): Envios {
  if (d.email_action_type !== "email_change" || !user.new_email) {
    return { agora: { para: user.email!, codigo: d.token, motivo: "entrar" } };
  }
  if (user.email && d.token && d.token_new) {
    const contas = [d.token_hash, d.token_hash_new]
      .map((h) => h?.replace(/^pkce_/, ""));
    const doAtual = (codigo: string) =>
      contas.includes(
        createHash("sha224").update(user.email + codigo).digest("hex"),
      );
    const trocados = !doAtual(d.token) && doAtual(d.token_new);
    const [atual, novo] = trocados
      ? [d.token_new, d.token]
      : [d.token, d.token_new];
    return {
      agora: { para: user.email, codigo: atual, motivo: "trocar_atual" },
      depois: { para: user.new_email, codigo: novo, motivo: "trocar_novo" },
    };
  }
  return {
    agora: {
      para: user.new_email,
      codigo: d.token || d.token_new!,
      motivo: "trocar_novo",
    },
  };
}

// Frases do modelo (docs/email/codigo-de-acesso.html) que mudam na troca.
export const fraseEntrar = "Digite no app para entrar no Tatu.";
export const fraseIgnorar = "Pode ignorar este e-mail.";

export function textoDoMotivo(html: string, motivo: Envio["motivo"]) {
  if (motivo === "entrar") return html;
  if (motivo === "trocar_novo") {
    return html.replaceAll(
      fraseEntrar,
      "Digite no app para usar este e-mail na sua conta.",
    );
  }
  return html
    .replaceAll(fraseEntrar, "Digite no app para trocar o e-mail da sua conta.")
    .replaceAll(
      fraseIgnorar,
      "Não passe este código a ninguém: sem ele, o e-mail da sua conta não muda.",
    );
}
