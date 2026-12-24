// Lê na sandbox o código de entrada, com a senha que só vale nesta rodada.
// SANDBOX_URL, SANDBOX_CHAVE e SANDBOX_TOKEN vêm do celulares.yml.
var codigo = null;
for (var i = 0; i < 40 && !codigo; i++) {
  var r = http.post(SANDBOX_URL + '/rest/v1/rpc/sandbox_codigo', {
    headers: { apikey: SANDBOX_CHAVE, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_email: EMAIL, p_token: SANDBOX_TOKEN }),
  });
  if (!r.ok) throw new Error('sandbox_codigo respondeu ' + r.status);
  codigo = json(r.body);
}
if (!codigo) throw new Error('O código não chegou na sandbox.');
output.codigo = codigo;
