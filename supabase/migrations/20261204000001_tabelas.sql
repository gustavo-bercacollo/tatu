-- Tatu: tabelas (regras de negócio v59).
-- Dinheiro sempre em centavos. O RLS já nasce ligado: sem as políticas do
-- arquivo seguinte, o app não lê nem grava nada.

-- Uma conta por pessoa (RN-01). CPF, nome e nascimento vêm da Receita no
-- primeiro "Chamar" (RN-111); até lá ficam vazios.
create table public.pessoas (
  id uuid primary key default gen_random_uuid(),
  cpf text unique check (cpf ~ '^[0-9]{11}$'),
  nome text,
  nascimento date,
  celular text,
  email text,
  foto_url text,
  avatar text,                                       -- RN-05
  genero text check (genero in ('mulher','homem','nao_binaria','nao_dizer')), -- RN-58
  situacao text not null default 'ativa'
    check (situacao in ('ativa','pausada','suspensa','banida')),
  criada_em timestamptz not null default now()
);

-- Camada de login, separada de `pessoas`: trocar e-mail por celular não mexe
-- no resto do banco.
create table public.acessos (
  auth_id uuid primary key references auth.users (id) on delete cascade,
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  criado_em timestamptz not null default now()
);
create index on public.acessos (pessoa_id);

create table public.profissionais (
  pessoa_id uuid primary key references public.pessoas (id) on delete cascade,
  verificacao text not null default 'em_analise'     -- RN-06
    check (verificacao in ('em_analise','aprovada','recusada_corrigivel','recusada_definitiva')),
  sobre text check (char_length(sobre) <= 300),      -- RN-12
  chave_pix text,                                    -- RN-08
  online boolean not null default false,             -- RN-10
  atende_so_mulheres boolean not null default false, -- RN-57
  criado_em timestamptz not null default now(),
  check (not online or verificacao = 'aprovada')
);

create table public.profissoes_do_profissional (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.profissionais (pessoa_id) on delete cascade,
  profissao text not null,
  especialidades text[] not null default '{}'
    check (cardinality(especialidades) <= 3),        -- RN-07
  modo text not null default 'local' check (modo in ('local','distancia','ambos')), -- RN-97
  ativa boolean not null default true,               -- RN-11
  registro_conselho text,                            -- RN-156
  registro_uf text,
  registro_numero text,
  situacao text not null default 'em_analise'        -- RN-157
    check (situacao in ('em_analise','liberada','nao_encontrada','pausada')),
  unique (profissional_id, profissao)
);

create table public.pedidos (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references public.pessoas (id),
  profissional_id uuid references public.profissionais (pessoa_id), -- quem aceitou
  descricao text not null,
  profissao text not null,
  modo text not null default 'local' check (modo in ('local','distancia')), -- RN-92
  bairro text,                                       -- o que se vê antes do valor (RN-28)
  situacao text not null default 'buscando' check (situacao in (
    'buscando','aguardando_cliente','negociando','valor_confirmado','a_caminho',
    'chegou','em_servico','aguardando_confirmacao','concluido','cancelado','sem_acordo')),
  criado_em timestamptz not null default now(),
  concluido_em timestamptz,
  check (profissional_id is distinct from cliente_id)
);
create index on public.pedidos (cliente_id);
create index on public.pedidos (profissional_id);

-- Separado de `pedidos` porque o RLS protege linhas, não colunas (RN-28).
create table public.enderecos_do_pedido (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  rua text not null,
  numero text,
  complemento text,
  cidade text,
  latitude double precision,
  longitude double precision
);

-- Quem recebeu cada pedido (RN-18).
create table public.chamados (
  pedido_id uuid not null references public.pedidos (id) on delete cascade,
  profissional_id uuid not null references public.profissionais (pessoa_id),
  situacao text not null default 'enviado'
    check (situacao in ('enviado','aceito','recusado','expirado','liberado')),
  distancia_km numeric(6,1),
  enviado_em timestamptz not null default now(),
  primary key (pedido_id, profissional_id)
);
create index on public.chamados (profissional_id);

-- Uma por dupla; continua entre pedidos (RN-42, RN-179).
create table public.conversas (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references public.pessoas (id),
  profissional_id uuid not null references public.profissionais (pessoa_id),
  criada_em timestamptz not null default now(),
  unique (cliente_id, profissional_id),
  check (cliente_id <> profissional_id)
);
create index on public.conversas (profissional_id);

create table public.propostas (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos (id),
  conversa_id uuid not null references public.conversas (id),
  autor_id uuid not null references public.pessoas (id),
  tipo text not null default 'valor'
    check (tipo in ('valor','contraproposta','novo_valor')), -- RN-26, RN-32
  rodada smallint not null default 1 check (rodada between 1 and 3), -- RN-27
  visita_centavos integer not null default 0 check (visita_centavos >= 0),
  servico_centavos integer not null check (servico_centavos >= 0),
  situacao text not null default 'pendente'
    check (situacao in ('pendente','confirmada','recusada','substituida','expirada')),
  vale_ate timestamptz not null,                     -- RN-229
  criada_em timestamptz not null default now()
);
create index on public.propostas (conversa_id);
create unique index propostas_uma_pendente on public.propostas (pedido_id)
  where situacao = 'pendente';                       -- RN-240

create table public.mensagens (
  id uuid primary key default gen_random_uuid(),
  conversa_id uuid not null references public.conversas (id),
  autor_id uuid references public.pessoas (id),      -- vazio = aviso do Tatu
  pedido_id uuid references public.pedidos (id),
  texto text not null check (char_length(texto) between 1 and 4000),
  criada_em timestamptz not null default now(),
  constraint mensagem_sem_link check (texto !~* '(https?://|www\.)') -- RN-124
);
create index on public.mensagens (conversa_id, criada_em);

-- Cada valor combinado é um pagamento (RN-87). Número do cartão nunca vem aqui.
create table public.pagamentos (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos (id),
  proposta_id uuid references public.propostas (id),
  cliente_id uuid not null references public.pessoas (id),
  profissional_id uuid not null references public.profissionais (pessoa_id),
  metodo text not null check (metodo in ('cartao','pix')), -- RN-29
  cartao_final text check (cartao_final ~ '^[0-9]{4}$'),
  parcelas smallint not null default 1 check (parcelas between 1 and 6), -- RN-91
  total_centavos integer not null check (total_centavos > 0),
  comissao_centavos integer not null default 0 check (comissao_centavos >= 0), -- RN-34
  situacao text not null check (situacao in (
    'aguardando','recusado','reservado','cobrado','pendente','liberado',
    'preso','repassado','estornado')),
  criado_em timestamptz not null default now(),
  cobrado_em timestamptz,
  repassado_em timestamptz,                          -- RN-35
  check (comissao_centavos <= total_centavos)
);
create index on public.pagamentos (cliente_id);
create index on public.pagamentos (profissional_id);
create index on public.pagamentos (pedido_id);

create table public.avaliacoes (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos (id),
  autor_id uuid not null references public.pessoas (id),
  avaliado_id uuid not null references public.pessoas (id),
  nota smallint not null check (nota between 1 and 5),
  comentario text check (char_length(comentario) <= 1000),
  elogios text[] not null default '{}',
  conta_na_nota boolean not null default true,       -- RN-249
  criada_em timestamptz not null default now(),
  unique (pedido_id, autor_id),                      -- RN-236
  check (autor_id <> avaliado_id)
);
create index on public.avaliacoes (avaliado_id);

-- "Algo errado" (RN-262 a RN-269): um por serviço (RN-184).
create table public.algo_errado (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null unique references public.pedidos (id),
  motivo text not null check (motivo in (
    'mal_feito','nao_terminou','cobrou_diferente','outro')),
  descricao text,
  situacao text not null default 'aguardando_profissional' check (situacao in (
    'aguardando_profissional','aguardando_horarios','volta_marcada',
    'aguardando_resolveu','em_decisao','encerrado')),
  resposta text check (resposta in ('volto','devolvo','nao_concordo')), -- RN-263
  explicacao_profissional text,                      -- RN-267
  responder_ate timestamptz not null,
  horarios jsonb not null default '[]'
    check (jsonb_typeof(horarios) = 'array' and jsonb_array_length(horarios) <= 3), -- RN-264
  volta_em timestamptz,
  resolveu boolean,                                  -- RN-265
  decisao text check (decisao in ('tem_defeito','sem_defeito','nao_da_para_saber')), -- RN-266
  aberto_em timestamptz not null default now(),
  encerrado_em timestamptz
);

alter table public.pessoas enable row level security;
alter table public.acessos enable row level security;
alter table public.profissionais enable row level security;
alter table public.profissoes_do_profissional enable row level security;
alter table public.pedidos enable row level security;
alter table public.enderecos_do_pedido enable row level security;
alter table public.chamados enable row level security;
alter table public.conversas enable row level security;
alter table public.propostas enable row level security;
alter table public.mensagens enable row level security;
alter table public.pagamentos enable row level security;
alter table public.avaliacoes enable row level security;
alter table public.algo_errado enable row level security;
