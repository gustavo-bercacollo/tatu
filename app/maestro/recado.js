// Recado entre os dois robôs, pela sandbox (#399). Com DIZER, deixa o recado
// CHAVE; sem ele, espera o recado até 5 minutos e põe em output.recado.
function chamar(funcao, dados) {
  dados.p_chave = CHAVE;
  dados.p_token = SANDBOX_TOKEN;
  var r = http.post(SANDBOX_URL + '/rest/v1/rpc/' + funcao, {
    headers: { apikey: SANDBOX_CHAVE, 'Content-Type': 'application/json' },
    body: JSON.stringify(dados),
  });
  if (!r.ok) throw new Error(funcao + ' respondeu ' + r.status);
  return r.body ? json(r.body) : null;
}
if (typeof DIZER !== 'undefined') {
  chamar('sandbox_dizer', { p_valor: DIZER });
} else {
  var recado = null;
  var fim = Date.now() + 300000;
  while (!recado && Date.now() < fim) {
    recado = chamar('sandbox_ouvir', {});
    var espera = Date.now() + 2000;
    while (!recado && Date.now() < espera) {}
  }
  if (!recado) throw new Error('O outro robô não mandou o recado "' + CHAVE + '".');
  output.recado = recado;
}
