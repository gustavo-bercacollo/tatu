# Catálogo de serviços do Tatu

**Versão 1.3 · 08/12/2026**

Fonte única das profissões e especialidades do app. Alimenta o cadastro do profissional, a busca com sinônimos e a sugestão de serviço por IA no pedido do cliente. Regras ligadas: RN-07, RN-161 e RN-162 em `regras-de-negocio.md`.

## Como ler

- **Profissão** é o que aparece no cadastro e no pedido. **Especialidades** são o que o profissional faz dentro dela (ele escolhe até 3). Cada profissão tem até 15, das mais pedidas para as menos pedidas, e nenhuma é trabalho de outra profissão do catálogo (o Faz-tudo é a exceção: junta os pequenos reparos). As 3 primeiras aparecem como resumo na lista de profissões.
- **Também chamado de** são sinônimos usados na busca do "Outros" e na leitura da descrição do cliente.
- As seções abaixo são os **segmentos** que aparecem no "Outros" (do pedido do cliente e do cadastro do profissional).
- **Atende:** L = no local · D = à distância · L/D = os dois.
- **Retorno** = prazo para o cliente pedir retorno depois do serviço (RN-183): **90 dias** para serviço durável (o resultado fica: conserto, instalação, obra, arquivo entregue) e **30 dias** para serviço não durável (o resultado se consome: limpeza, aula, cuidado, evento). Na dúvida, 90 dias. Classificação a validar com o advogado.
- **Fixo** = profissão que costuma virar plano fixo. Quando é **Sim**, o card do serviço em Atividade → Concluídos mostra o botão "Tornar fixa/fixo" (RN-209). O plano continua possível em qualquer profissão pelo perfil, pelo menu do chat e segurando a conversa.
- **Reg.** = profissão regulada (exige registro, ver `profissoes-reguladas.md`).
- Novas profissões e especialidades sugeridas pelos profissionais entram aqui depois de aprovadas, com nova versão.

---

## 1. Casa e reformas

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Encanador | L | 90 dias | Não | bombeiro hidráulico, hidráulica, encanamento | Vazamentos · Desentupimento · Caça-vazamento · Troca de registro · Torneiras e misturadores · Instalação de chuveiro · Descarga e caixa acoplada · Vaso sanitário · Pia e cuba · Caixa d'água · Esgoto e caixa de gordura · Ralos · Bomba d'água · Filtro e purificador · Tubulação nova |
| Eletricista | L | 90 dias | Não | eletricidade, instalação elétrica | Tomadas e interruptores · Chuveiro elétrico · Disjuntor caindo · Quadro de luz · Curto-circuito · Fiação nova · Iluminação e lustres · Spots e fita de LED · Ventilador de teto · Aterramento · Padrão de energia · Ponto de 220V · Ponto para ar-condicionado · Sensor de presença · Campainha |
| Pedreiro | L | 90 dias | Não | obra, reforma, construção | Reforma em geral · Pequenos reparos · Assentamento de piso · Porcelanato · Azulejo e revestimento · Reboco · Contrapiso · Alvenaria · Muro · Calçada · Rejunte · Reforma de banheiro · Reforma de cozinha · Churrasqueira · Demolição |
| Pintor | L | 90 dias | Não | pintura | Pintura interna · Pintura externa · Pintura de apartamento · Massa corrida · Textura e grafiato · Pintura de fachada · Portão e grade · Portas e janelas · Verniz em madeira · Efeito decorativo · Cimento queimado · Pintura de piso · Correção de trincas · Tinta antimofo · Pintura de teto |
| Montador de móveis | L | 90 dias | Não | montagem de móveis, montador | Guarda-roupa · Cama e beliche · Cômoda e criado-mudo · Cozinha planejada · Armário de cozinha · Rack e painel de TV · Suporte de TV · Escritório · Estante e prateleiras · Mesa e cadeiras · Quarto de bebê · Desmontagem para mudança · Ajuste de portas e gavetas · Cortinas e persianas · Nichos |
| Marceneiro | L | 90 dias | Não | marcenaria, carpinteiro | Móveis sob medida · Armários planejados · Cozinha sob medida · Guarda-roupa sob medida · Reparo de móveis · Restauração de móveis · Portas e batentes · Rodapé · Deck de madeira · Pergolado · Painel de TV · Bancada de madeira · Escada de madeira · Dobradiças e corrediças · Envernizamento |
| Gesseiro | L | 90 dias | Não | gesso, drywall | Forro de gesso · Drywall · Sanca · Molduras e roda-teto · Rebaixamento de teto · Gesso liso na parede · Forro de PVC · Nichos · Cortineiro · Divisória de drywall · Reparo de gesso · Isolamento acústico |
| Vidraceiro | L | 90 dias | Não | vidros, box | Box de banheiro · Troca de vidro · Espelhos · Janelas de vidro · Porta de vidro · Tampo de vidro · Película · Guarda-corpo de vidro · Fechamento de sacada · Vidro temperado · Reparo de box · Cobertura de vidro · Divisória de vidro · Vitrine |
| Serralheiro | L | 90 dias | Não | serralheria, solda | Portão · Reparo de portão · Motor de portão · Grade de proteção · Corrimão · Guarda-corpo · Solda · Estrutura metálica · Cobertura e toldo · Escada metálica · Mezanino · Esquadrias de alumínio · Fechadura de portão |
| Chaveiro | L | 90 dias | Não | chave, fechadura | Abertura de porta · Abertura de carro · Cópia de chave · Chave codificada de carro · Troca de fechadura · Troca de segredo · Instalação de fechadura · Fechadura digital · Tetra chave · Trinco e tranca · Abertura de cofre · Cópia de controle de portão |
| Telhadista | L | 90 dias | Não | telhado, calhas | Troca de telhas · Goteira · Telhado novo · Reforma de telhado · Estrutura de madeira · Calhas e rufos · Limpeza de calha · Limpeza de telhado · Manta térmica · Telha de fibrocimento · Telha cerâmica · Telha metálica · Cumeeira · Impermeabilização de telhado |
| Impermeabilizador | L | 90 dias | Não | impermeabilização, infiltração | Infiltração · Laje · Parede com mofo · Banheiro e box · Caixa d'água · Terraço e sacada · Piscina · Floreira · Baldrame · Calha de concreto · Manta asfáltica · Manta líquida |
| Instalador de ar-condicionado | L | 90 dias | Não | ar-condicionado, climatização, refrigeração | Instalação · Limpeza e higienização · Manutenção preventiva · Conserto · Recarga de gás · Não está gelando · Vazando água · Desinstalação · Mudança de lugar · Infraestrutura (tubulação) · Split · Ar de janela · Piso-teto e cassete |
| Instalador de gás | L | 90 dias | Não | gás, aquecedor | Instalação de fogão · Instalação de cooktop · Aquecedor a gás · Vazamento de gás · Teste de estanqueidade · Conversão GLP/GN · Ponto de gás novo · Tubulação de gás · Mangueira e regulador · Central de gás · Churrasqueira e forno a gás |
| Técnico de eletrodomésticos | L | 90 dias | Não | conserto de eletrodoméstico, assistência técnica | Geladeira · Freezer · Máquina de lavar · Lava e seca · Secadora · Lava-louças · Micro-ondas · Fogão · Cooktop · Forno elétrico · Coifa e depurador · Adega · Bebedouro · Purificador de água · Tanquinho |
| Instalador de antenas e câmeras | L | 90 dias | Não | antenista, CFTV, segurança eletrônica | Antena digital · Antena parabólica · Câmeras de segurança · Câmera Wi-Fi · Câmeras no celular · Alarme · Cerca elétrica · Concertina · Interfone · Vídeo porteiro · Controle de acesso · Manutenção de câmeras |
| Instalador de painel solar | L | 90 dias | Não | energia solar, fotovoltaico | Instalação de placas · Limpeza de placas · Manutenção · Troca de inversor · Ampliação do sistema · Retirar e recolocar placas · Homologação na distribuidora · Monitoramento · Bateria · Aquecedor solar de água |
| Faz-tudo | L | 90 dias | Não | marido de aluguel, pequenos reparos, quebra-galho | Pequenos reparos · Pendurar quadros e espelhos · Cortinas e persianas · Suporte de TV · Prateleiras e nichos · Instalar varal · Ajustar portas e gavetas · Trocar lâmpada · Resistência do chuveiro · Trocar torneira · Vedação com silicone · Tela mosquiteira · Montagem simples · Retoque de pintura |
| Engenheiro(a) | L/D | 90 dias | Não | engenheiro civil, engenheiro eletricista (Reg. CREA) | Laudo técnico · Vistoria de imóvel · Vistoria de entrega de apartamento · ART · Laudo de reforma (NBR 16280) · Projeto estrutural · Projeto elétrico · Projeto hidráulico · Acompanhamento de obra · Regularização de imóvel · Avaliação de imóvel · Inspeção predial · Orçamento de obra · Projeto de incêndio (AVCB) · Trincas e rachaduras |
| Arquiteto(a) | L/D | 90 dias | Não | arquitetura, projeto (Reg. CAU) | Projeto de reforma · Projeto de interiores · Projeto residencial · Projeto comercial · Cozinha e banheiro · Planta de layout · Imagens 3D · Regularização de imóvel · Aprovação na prefeitura · RRT · Levantamento do imóvel · Acompanhamento de obra · Consultoria · Retrofit · Projeto de iluminação |
| Designer de interiores | L/D | 90 dias | Não | decoração, decorador | Projeto de ambiente · Consultoria de decoração · Decoração online · Escolha de móveis · Cores e revestimentos · Imagens 3D · Lista de compras · Sala · Quarto · Quarto infantil · Cozinha · Home office · Varanda · Iluminação decorativa |

## 2. Limpeza e cuidados com a casa

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Diarista | L | 30 dias | Sim | faxineira, faxina, limpeza | Limpeza padrão · Limpeza pesada · Pós-obra · Pós-mudança · Pré-mudança · Janelas e vidros · Banheiros · Cozinha · Geladeira e forno · Lavar roupa · Organização · Escritório · Área externa e quintal · Troca de roupa de cama |
| Passadeira | L | 30 dias | Sim | passar roupa | Passar roupa · Lavar e passar · Roupa de cama e banho · Camisas sociais · Roupa de bebê · Toalhas de mesa · Cortinas · Peças delicadas · Uniformes · Dobrar e organizar |
| Cozinheira | L | 30 dias | Sim | cozinheiro(a), chef em casa | Marmitas da semana · Refeição do dia · Comida caseira · Comida fitness · Low carb · Vegetariana e vegana · Sem glúten e sem lactose · Comida de bebê e criança · Congelados · Almoço de família · Jantar especial · Comida para eventos pequenos · Lanches · Pães e massas caseiras · Cardápio do nutricionista |
| Organizador(a) | L/D | 30 dias | Não | personal organizer, organização | Armários e closet · Cozinha e despensa · Quarto infantil · Banheiro · Lavanderia · Escritório e home office · Documentos e papéis · Organização de mudança · Desapego e descarte · Garagem e depósito · Malas de viagem · Consultoria online |
| Limpeza de estofados | L | 30 dias | Não | higienização de sofá, lavagem a seco | Sofá · Colchão · Tapete · Carpete · Cadeiras · Poltronas · Cabeceira · Cortinas · Banco de carro · Carrinho e bebê conforto · Impermeabilização de sofá · Manchas · Mau cheiro · Ácaros e alergias |
| Jardineiro(a) | L | 30 dias | Sim | jardinagem, paisagismo | Corte de grama · Poda de plantas · Poda de árvores · Manutenção mensal · Limpeza de terreno · Plantio · Plantio de grama · Adubação · Paisagismo · Jardim vertical · Horta · Vasos e floreiras · Irrigação · Retirada de folhas e galhos |
| Piscineiro(a) | L | 30 dias | Sim | limpeza de piscina | Limpeza · Manutenção semanal · Tratamento da água · Água verde · Aspiração · Análise da água · Filtro e bomba · Troca de areia do filtro · Aquecimento · Hidromassagem e spa · Borda e azulejo |
| Lavador de carros a domicílio | L | 30 dias | Sim | lavagem automotiva | Lavagem simples · Lavagem completa · Lavagem a seco · Higienização interna · Bancos e carpete · Hidratação de couro · Enceramento · Polimento · Cristalização · Vitrificação · Limpeza de motor · Lavagem de moto · Sanitização com ozônio · Polimento de faróis |

## 3. Mudanças e transporte

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Frete e mudança | L | 30 dias | Não | carreto, mudança, fretista (Reg. CNH/RNTRC) | Mudança residencial · Mudança comercial · Pequeno frete · Transporte de móveis · Geladeira e eletrodomésticos · Buscar compra na loja · Mudança de kitnet · Mudança para outra cidade · Embalagem · Desmontar e montar móveis · Ajudantes para carregar · Descarte de móveis velhos · Içamento por corda |
| Motorista particular | L | 30 dias | Não | motorista, chofer (Reg. CNH com EAR) | Dirigir o carro do cliente · Levar e buscar · Aeroporto e rodoviária · Consultas e exames · Escola das crianças · Acompanhar idosos · Festas e eventos · Viagem · Motorista do dia · Motorista mensal · Levar o carro à oficina |
| Instrutor(a) de direção | L | 30 dias | Não | aula de direção, autoescola (Reg. Detran) | Aulas práticas · Medo de dirigir · Habilitados sem prática · Treino para a prova · Baliza · Rampa e ladeira · Trânsito da cidade · Estrada · Direção à noite · Carro automático · Aula no carro do aluno · Direção defensiva · Moto |

## 4. Beleza e bem-estar

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Cabeleireiro(a) | L | 30 dias | Não | cabelo, hair stylist | Corte feminino · Corte masculino · Corte infantil · Escova · Coloração · Luzes e mechas · Morena iluminada · Progressiva · Botox capilar · Hidratação e reconstrução · Cachos · Penteado · Noiva · Tranças · Mega hair |
| Barbeiro | L | 30 dias | Não | barba | Corte masculino · Degradê · Corte infantil · Barba · Corte e barba · Barba com toalha quente · Pezinho · Navalhado · Desenho no cabelo · Pigmentação · Platinado · Luzes · Progressiva masculina · Relaxamento · Sobrancelha |
| Manicure e pedicure | L | 30 dias | Não | unha, nail designer | Mão e pé · Só mão · Só pé · Esmaltação em gel · Alongamento em gel · Fibra de vidro · Acrigel · Banho de gel · Unha postiça · Blindagem · Nail art · Francesinha · Spa dos pés · Plástica dos pés · Remoção de alongamento |
| Maquiador(a) | L | 30 dias | Não | maquiagem, make | Maquiagem social · Noiva · Madrinha e mãe da noiva · Formatura · Debutante · Maquiagem natural · Pele madura · Ensaio fotográfico · Vídeo e TV · Artística e fantasia · Teste de noiva · Automaquiagem (aula) · Curso para grupos · Cílios postiços |
| Designer de sobrancelhas | L | 30 dias | Não | sobrancelha | Design · Design com henna · Design com tintura · Brow lamination · Micropigmentação · Fio a fio · Shadow · Extensão de cílios · Lifting de cílios · Tintura de cílios · Manutenção de cílios · Retoque de micropigmentação · Buço com linha |
| Esteticista | L | 30 dias | Não | estética | Limpeza de pele · Drenagem linfática · Massagem modeladora · Depilação com cera · Depilação a laser · Peeling · Microagulhamento · Tratamento de acne · Manchas · Hidratação facial · Radiofrequência · Gordura localizada · Celulite · Estrias · Pós-operatório |
| Massoterapeuta | L | 30 dias | Sim | massagista, massagem | Relaxante · Terapêutica · Dor nas costas e pescoço · Desportiva · Liberação miofascial · Quick massage · Pedras quentes · Shiatsu · Reflexologia · Ventosaterapia · Bambuterapia · Ayurvédica · Gestantes · Auriculoterapia · Em empresas |
| Personal trainer | L/D | 30 dias | Sim | personal, educador físico (Reg. CREF) | Musculação · Funcional · Emagrecimento · Hipertrofia · Condicionamento físico · Treino em casa · Ao ar livre · Online · Corrida · HIIT · Mobilidade · Idosos · Gestantes · Teste físico (TAF) · Adolescentes |
| Professor(a) de yoga e pilates | L/D | 30 dias | Sim | yoga, pilates | Yoga · Hatha yoga · Vinyasa · Yoga para iniciantes · Yoga para gestantes · Pilates de solo · Pilates com acessórios · Pilates para idosos · Postura e dor nas costas · Meditação · Respiração · Alongamento · Aulas online · Aulas em grupo · Yoga infantil |
| Nutricionista | L/D | 30 dias | Não | nutri (Reg. CRN) | Reeducação alimentar · Emagrecimento · Esportiva · Hipertrofia · Infantil · Gestantes · Vegetariana e vegana · Diabetes · Colesterol e pressão · Intolerâncias alimentares · Saúde intestinal · Comportamental · Idosos · Pós-bariátrica · Online |
| Psicólogo(a) | D | 30 dias | Não | psicoterapia, terapia (Reg. CRP) | Terapia individual · Ansiedade · Depressão · Estresse e burnout · Luto · Autoestima · Relacionamentos · Casal · Família · Adolescentes · Idosos · TDAH · Orientação profissional · Terapia cognitivo-comportamental · Psicanálise |
| Fisioterapeuta | L/D | 30 dias | Sim | fisio (Reg. CREFITO) | Ortopédica · Coluna e postura · RPG · Pós-cirúrgica · Esportiva · Dor crônica · Respiratória · Neurológica · Idosos em casa · Pélvica · Pilates clínico · Infantil · Ergonomia · Acupuntura |

## 5. Cuidados com pessoas e pets

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Babá | L | 30 dias | Sim | baby-sitter | Por hora · Diurna · Noturna · Folguista · Recém-nascido · Bebês · Crianças pequenas · Buscar na escola · Ajuda com a lição · Gêmeos · Crianças com deficiência ou TEA · Fins de semana · Festas e eventos · Viagens · Babá bilíngue |
| Cuidador(a) de idosos | L | 30 dias | Sim | cuidadora, acompanhante de idoso | Acompanhamento diurno · Noturno · Plantão de 24 horas · Folguista · Acompanhar em consultas · Pós-cirúrgico · Alzheimer e demência · Parkinson · Acamados · Higiene e banho · Remédios na hora · Alimentação · Ajuda para andar · Passeios e companhia · Acompanhante hospitalar |
| Técnico(a) de enfermagem | L | 30 dias | Não | enfermeira, auxiliar de enfermagem (Reg. COREN) | Curativos · Aplicação de injeção · Medicação na veia · Sonda · Retirada de pontos · Pressão e glicemia · Pós-operatório · Acamados · Feridas e escaras · Colostomia · Traqueostomia · Coleta de exames · Banho no leito · Acompanhamento hospitalar · Plantão domiciliar |
| Passeador(a) de cães | L | 30 dias | Sim | dog walker | Passeio · Passeio individual · Passeio em grupo · Pet sitter · Hospedagem · Visita para alimentar · Gatos · Cães grandes · Cães idosos · Filhotes · Corrida com o cão · Levar ao veterinário · Dar remédio |
| Banho e tosa | L | 30 dias | Não | tosador, pet groomer | Banho · Tosa higiênica · Tosa na máquina · Tosa na tesoura · Tosa da raça · Tosa bebê · Corte de unha · Hidratação · Escovação de dentes · Limpeza de ouvido · Desembolo de pelos · Banho antipulgas · Banho em gatos · Banho a domicílio |
| Adestrador(a) | L/D | 30 dias | Não | adestramento | Obediência básica · Filhotes · Comportamento · Xixi e cocô no lugar · Puxar a guia · Latido excessivo · Agressividade · Ansiedade de separação · Socialização · Truques · Obediência avançada · Guarda e proteção · Adestramento online |
| Médico(a) veterinário(a) | L/D | 30 dias | Não | veterinário, vet (Reg. CRMV) | Consulta domiciliar · Vacina · Vermífugo · Check-up · Coleta de exames · Gatos · Animais idosos · Pele e alergias · Curativo e pós-cirúrgico · Microchip · Nutrição animal · Animais exóticos · Orientação online |

## 6. Aulas

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Professor(a) particular | L/D | 30 dias | Sim | aula particular, reforço escolar | Matemática · Português · Física · Química · Biologia · História · Geografia · Redação · Alfabetização · Reforço infantil · Ensino fundamental · Ensino médio · Vestibular e Enem · Concursos · Cálculo (faculdade) |
| Professor(a) de idiomas | L/D | 30 dias | Sim | inglês, espanhol | Inglês · Espanhol · Francês · Italiano · Alemão · Japonês · Mandarim · Libras · Conversação · Inglês para negócios · Inglês infantil · Inglês para viagem · Provas de proficiência · Português para estrangeiros |
| Professor(a) de música | L/D | 30 dias | Sim | aula de violão, aula de piano | Violão · Guitarra · Contrabaixo · Ukulele · Piano · Teclado · Canto · Bateria · Violino · Cavaquinho · Saxofone · Flauta · Teoria musical · Musicalização infantil · Produção musical |
| Professor(a) de informática | L/D | 30 dias | Sim | aula de computador | Informática básica · Computador para idosos · Celular para idosos · Internet e e-mail · Segurança e golpes · Digitação · Word · Excel · Excel avançado · PowerPoint · Planilhas e documentos do Google · Canva · Power BI · Ferramentas de IA · Redes sociais |

## 7. Tecnologia e criação

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Técnico(a) de informática | L/D | 90 dias | Não | conserto de computador, TI | Formatação · Computador lento · Vírus · Rede e Wi-Fi · Impressora · Backup · Recuperar arquivos · Montagem de PC · Upgrade de memória e SSD · Tela de notebook · Limpeza interna · Instalação de programas · Configurar computador novo · Suporte para empresas · Acesso remoto |
| Técnico(a) de celular | L | 90 dias | Não | conserto de celular | Troca de tela · Troca de bateria · Conector de carga · Não liga · Caiu na água · Câmera · Alto-falante e microfone · Tampa traseira · Botões · Backup e transferência · Configurar celular novo · Atualização de sistema · Tablet |
| Programador(a) | D | 90 dias | Não | desenvolvedor, dev | Site · Loja virtual · Landing page · App · Sistema sob medida · Automação · Planilhas e macros · Integração de sistemas · Banco de dados · Correção de bugs · Manutenção de site · WordPress · Chatbot · Inteligência artificial · Hospedagem e domínio |
| Designer gráfico | D | 90 dias | Não | designer, arte | Logo · Identidade visual · Posts para redes sociais · Cardápio · Convite · Cartão de visita · Apresentação · Panfleto e folder · Banner e fachada · Embalagem · Rótulo · Catálogo · Capa de livro · Ilustração · Edição de fotos |
| Social media | D | 30 dias | Não | redes sociais, marketing digital | Gestão de Instagram · Criação de conteúdo · Calendário de posts · Anúncios pagos · Reels e stories · TikTok · Facebook · LinkedIn · Google Meu Negócio · Textos para posts · Atendimento de mensagens · Relatórios · Estratégia de marketing · Consultoria de perfil · Crescimento de seguidores |
| Editor(a) de vídeo | D | 90 dias | Não | edição de vídeo | Vídeos curtos para redes · YouTube · Cortes de live e podcast · Vídeo de evento · Casamento · Aniversário e homenagem · Institucional · Anúncio · Legendas · Motion · Vinheta e abertura · Animação 2D · Correção de cor · Áudio e trilha |
| Fotógrafo(a) | L | 90 dias | Não | fotografia | Eventos · Aniversário · Casamento · Ensaio · Gestante · Newborn · Família · Formatura · Retrato profissional · Produtos · Gastronomia · Imóveis · Moda · Eventos corporativos · Fotos com drone |
| Tradutor(a) | D | 90 dias | Não | tradução | Tradução simples · Tradução juramentada (Reg. Junta Comercial) · Revisão de tradução · Inglês · Espanhol · Francês · Italiano · Alemão · Documentos pessoais · Histórico e diploma · Artigos acadêmicos · Contratos · Tradução técnica · Sites e apps · Legendas |
| Redator(a) e revisor(a) | D | 90 dias | Não | revisão de texto, copywriter | Revisão de texto · Textos para site · Blog e SEO · TCC · Formatação ABNT · Artigo científico · Currículo · Carta de apresentação · E-book · Copywriting · Descrição de produtos · Roteiro · Discursos · Release · Revisão de livro |

## 8. Eventos

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Garçom / garçonete | L | 30 dias | Não | garçom de festa | Festa em casa · Churrasco · Aniversário · Casamento · Evento corporativo · Coquetel · Coffee break · Jantar à francesa · Serviço volante · Recepção · Copa e louça · Montar e desmontar mesas |
| Churrasqueiro | L | 30 dias | Não | assador | Churrasco completo · Só assar · Churrasco gaúcho · Costela no fogo de chão · Pernil e porco · Espetinhos · Peixes e frutos do mar · Hambúrguer artesanal · Pão de alho e queijo coalho · Acompanhamentos · Compra das carnes · Aniversário · Casamento · Evento corporativo · Opções vegetarianas |
| Confeiteiro(a) | L | 30 dias | Não | bolo, doces | Bolo de festa · Bolo de aniversário · Bolo infantil · Bolo de casamento · Naked cake · Bolo de pote · Bolo caseiro · Doces de festa · Doces finos · Brigadeiro gourmet · Bem-casados · Cupcakes · Tortas doces · Ovos de Páscoa · Sem açúcar ou sem glúten |
| Decorador(a) de festas | L | 30 dias | Não | decoração de festa | Aniversário infantil · Aniversário adulto · Mesa posta · Balões · Arco de balões · Painel e backdrop · Festa temática · Chá de bebê · Chá revelação · Casamento · Batizado · Formatura · Pegue e monte · Flores e arranjos · Eventos corporativos |
| DJ e som | L | 30 dias | Não | DJ, som para festa | DJ · Aluguel de som · Iluminação · Casamento · Cerimônia · 15 anos · Aniversário · Formatura · Festa corporativa · Palestra e microfone · Telão e projetor · Karaokê · Fumaça e efeitos |
| Recreador(a) | L | 30 dias | Não | animador de festa, monitor | Recreação infantil · Brincadeiras e gincanas · Pintura facial · Personagem · Escultura de balões · Mágica · Contação de histórias · Oficinas · Bolhas de sabão · Tatuagem de glitter · Monitor de brinquedos · Festa do pijama · Espaço kids em casamento · Recreação para adolescentes |

## 9. Consultoria e serviços profissionais

| Profissão | Atende | Retorno | Fixo | Também chamado de | Especialidades |
| --- | --- | --- | --- | --- | --- |
| Advogado(a) | L/D | 90 dias | Não | advocacia (Reg. OAB) | Trabalhista · Família · Divórcio · Pensão alimentícia · Inventário e herança · Consumidor · Imobiliário · Contratos · Previdenciário (INSS) · Criminal · Cível · Empresarial · Tributário · Usucapião · Juizado especial |
| Contador(a) | D | 90 dias | Não | contabilidade (Reg. CRC) | Imposto de renda · MEI · Abertura de empresa · Encerramento de empresa · Simples Nacional · Contabilidade mensal · Folha de pagamento · Empregada doméstica (eSocial) · Carnê-leão · Autônomos e profissionais liberais · Nota fiscal · Malha fina · Planejamento tributário · Regularização de CPF e CNPJ · Ganho de capital |
| Corretor(a) de imóveis | L/D | 90 dias | Não | corretor (Reg. CRECI) | Venda · Compra · Aluguel · Avaliação · Lançamentos · Financiamento · Imóveis comerciais · Terrenos · Imóvel rural · Temporada · Administração de aluguel · Documentação e contratos · Permuta |
| Corretor(a) de seguros | D | 90 dias | Não | seguros (Reg. SUSEP) | Auto · Moto · Residencial · Vida · Saúde · Odontológico · Viagem · Empresarial · Celular · Fiança de aluguel · Previdência privada · Consórcio · Responsabilidade civil · Pet · Bike |
| Consultor(a) financeiro(a) | D | 90 dias | Não | finanças pessoais | Organização financeira · Orçamento familiar · Controle de gastos · Sair das dívidas · Renegociação · Reserva de emergência · Planejamento de metas · Compra de imóvel · Aposentadoria · Primeiros investimentos · Finanças do casal · Autônomos e MEI · Educação financeira |

## Histórico de versões

| Versão | Data | O que mudou |
| --- | --- | --- |
| 1.3 | 08/12/2026 | Especialidades revistas: até 15 por profissão, das mais pedidas para as menos, sem serviços de outra profissão. O cadastro do profissional passa a mostrar estas listas. |
| 1.2 | 25/11/2026 | Coluna Fixo (Sim/Não) em todas as profissões. |
| 1.1 | 24/11/2026 | Coluna Retorno (30 ou 90 dias) em todas as profissões. |
| 1.0 | 18/11/2026 | Primeira versão: 9 áreas, 75 profissões. |
