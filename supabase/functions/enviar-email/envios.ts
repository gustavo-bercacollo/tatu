// O que mandar em cada pedido do gancho (sem rede, para dar para testar:
// envios.test.ts).
//
// #337 (RN-373): na troca de e-mail, com "Secure email change" ligado, vêm
// dois códigos, e o Tatu manda dois e-mails. Os nomes do Supabase enganam:
// `token` é do e-mail ATUAL e `token_new` é do NOVO. Com a opção desligada
// (ou conta sem e-mail) vem um só, para o novo.

export type Gancho = {
  user: { email?: string; new_email?: string };
  email_data: {
    token: string;
    token_new?: string;
    email_action_type: string;
  };
};

export type Envio = {
  para: string;
  codigo: string;
  motivo: "entrar" | "trocar_atual" | "trocar_novo";
};

export function enviosDoGancho({ user, email_data: d }: Gancho): Envio[] {
  if (d.email_action_type !== "email_change" || !user.new_email) {
    return [{ para: user.email!, codigo: d.token, motivo: "entrar" }];
  }
  if (user.email && d.token && d.token_new) {
    return [
      { para: user.email, codigo: d.token, motivo: "trocar_atual" },
      { para: user.new_email, codigo: d.token_new, motivo: "trocar_novo" },
    ];
  }
  return [{
    para: user.new_email,
    codigo: d.token || d.token_new!,
    motivo: "trocar_novo",
  }];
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
