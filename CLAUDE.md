# CLAUDE.md — PlanMyMeals

Contexto e decisões do projeto. Lê isto antes de qualquer tarefa e mantém-no atualizado: quando uma decisão mudar, altera a secção respetiva e acrescenta uma linha ao registo de decisões (secção 13).

**Responde-me sempre em português de Portugal (pt-PT).**

## 1. Visão geral

App iOS **pessoal** (um único utilizador, no meu iPhone) para:

1. **Planear as refeições da semana**, só para as refeições que como em casa ou que levo de casa.
2. **Cumprir uma dieta**: metas diárias de calorias e proteína, com os valores visíveis em cada refeição.
3. **Gerar a lista de compras** semanal e/ou mensal a partir do plano, já arrumada por supermercado.
4. **Escolher um ou mais supermercados portugueses** onde faço compras.

Fora do âmbito, por agora: um LLM integrado para pedir conselhos. Fica como evolução futura (secção 5); a arquitetura atual não o deve dificultar.

Inspiração: apps de planeamento de refeições com lista de compras automática ("PlanMyMeals" é o nome provisório). Não vai para a App Store.

## 2. Princípios

- **Uso pessoal**: sem contas, login nem backend próprio. Escolher sempre a solução mais simples que funcione para um utilizador.
- **Local-first**: os dados ficam no iPhone; tudo funciona offline, exceto as pesquisas online (Open Food Facts).
- **Os números vêm sempre do código**: calorias, macros, porções e quantidades da lista são calculadas de forma determinística a partir da base de alimentos. Fontes externas de receitas (importação ou, no futuro, um LLM) só fornecem ingredientes e quantidades; a nutrição é sempre recalculada pela app.
- **Nada muda sem confirmação**: o gerador propõe; eu aceito, troco ou bloqueio.
- **Pouco tempo para cozinhar**: pratos em 30 minutos ou menos; cozinhar em quantidade (sopas, sobras para a marmita) quando isso poupa tempo.
- **Interface em pt-PT**; código (tipos, funções, comentários) em inglês. Unidades métricas; dinheiro em euros.

## 3. Ambiente e stack

**Ambiente (nov. 2026):** macOS 15.7 · Xcode 26.3 (SDK iOS 26.2) · iPhone 12 com iOS 26.6.1, já emparelhado com o Mac.

| Área | Decisão | Porquê |
|---|---|---|
| Linguagem / UI | **Swift 6 + SwiftUI** | Só iPhone e uso pessoal: nativo, sem camada multiplataforma, acesso direto a câmara, HealthKit e widgets |
| Deployment target | iOS 26.0 | O único dispositivo está no iOS 26; sem código de compatibilidade |
| Persistência | SwiftData (local) | Integrado no iOS; sincronização iCloud (CloudKit) possível mais tarde |
| Gráficos | Swift Charts | Progresso de kcal e proteína |
| Código de barras | VisionKit `DataScannerViewController` | Nativo; o iPhone 12 suporta |
| Rede | `URLSession` + async/await | Sem dependências (Open Food Facts) |
| Testes | Swift Testing (`@Test`, `#expect`) | Sobretudo para a lógica de domínio |
| Dependências externas | Nenhuma por defeito | Só via SPM e com justificação no registo de decisões |

Alternativas consideradas: React Native (TypeScript) e Flutter (Dart). Só compensariam com Android/web no horizonte ou experiência prévia nessas stacks; numa app só de iPhone acrescentam camadas e dependências sem benefício.

## 4. Funcionalidades

### 4.1 Perfil e metas
- Metas diárias (Definições → Metas): **kcal** (alvo com tolerância, por defeito ±5 %) e **proteína** (mínimo em g). Hidratos de carbono, gordura e fibra opcionais (ainda não existem na app). Valores fora do normal (fora de 800 a 6000 kcal ou de 20 a 400 g de proteína) mostram um aviso.
- Introdução manual ou cálculo assistido: Mifflin-St Jeor × fator de atividade (1,2 · 1,375 · 1,55 · 1,725 · 1,9), ajustado ao objetivo (perder −15 %, manter, ganhar +10 %) e arredondado a 10 kcal; proteína em g por kg de peso (por defeito 1,8 g/kg). A idade vem do ano de nascimento e a fórmula só aceita adultos. O cálculo propõe; as metas só mudam com "Usar".
- Distribuição das metas pelas refeições, configurável (por defeito: pequeno-almoço 25 %, almoço 35 %, lanche 10 %, jantar 30 %, ceia 0 %). Se a soma não der 100 %, as partes contam em proporção; o gerador reparte o dia só pelas refeições desse dia.
- Preferências: alimentos excluídos e alergias, tempo máximo de preparação (por defeito 30 min; dia útil vs fim de semana). Ainda não existem: entram com o gerador, que é quem as usa.

### 4.2 Semana-tipo: onde como
- Grelha **dias × refeições** (Definições → Semana-tipo), de segunda a domingo. Só aparecem as refeições em uso, que são as que têm uma parte na distribuição das metas (> 0 %): para acrescentar a ceia, dá-se-lhe uma percentagem em Metas.
- Cada célula tem um estado: **Casa** · **Marmita** (cozinhada em casa, comida fora) · **Fora** · **Saltar**. Toca-se na célula para o escolher.
- **Casa** e **Marmita** entram no plano e na lista de compras. **Fora** tem uma estimativa de kcal e proteína por tipo de refeição, editável, que conta para o total do dia; em branco, conta como a parte dessa refeição nas metas. O plano reparte o que sobra do dia pelas refeições em casa, segundo a distribuição; uma refeição saltada deixa a sua parte às outras.
- **Sopa** ao almoço e/ou ao jantar (por defeito, só ao jantar): entra nos dias em que essa refeição é em casa ou na marmita.
- Semana-tipo por defeito (uma proposta, a ajustar): nos dias úteis, almoço e lanche na marmita; o resto em casa. Cada semana concreta começa como cópia dela quando se gera o plano e depois muda à parte: no separador Plano, toca-se numa refeição para a pôr Fora (cantina, restaurante) com uma estimativa só dessa refeição, Saltar, Casa ou Marmita; as outras refeições do dia ajustam-se.

### 4.3 Alimentos e receitas
- **Alimento**: nutrição por 100 g (ou 100 ml) da parte comestível; secção da loja (frescos, talho, peixaria, laticínios, mercearia, congelados…); perecibilidade e validade típica em dias; peso comestível por unidade (ex.: 1 ovo M ≈ 50 g; a unidade pode ser uma fatia ou um dente) e densidade quando é preciso converter ml↔g; embalagem típica (ex.: arroz 1 kg, ovos 6/12 un).
- Um alimento sem dados nutricionais (não existe na tabela do INSA e não há rótulo) fica marcado como tal, sem valores inventados: as receitas que o usam em peso ficam sem totais até os dados existirem. Em q.b. não faz falta.
- **Receita**: categoria, ingredientes com quantidade, nº de doses, tipos de refeição onde encaixa, tempo de preparação, se vai na marmita, dias que aguenta no frigorífico, se congela, passos, etiquetas.
- A nutrição de uma receita é **sempre calculada** a partir dos ingredientes, nunca escrita à mão.
- Quantidades em **peso cru / como comprado** (evita confundir arroz cru com cozido).
- Ingredientes "q.b." (sal, especiarias): sem nutrição; aparecem na lista só se não houver na despensa.
- **De onde vêm as receitas** (todas acabam na mesma biblioteca e no mesmo formato JSON):
  1. **Biblioteca inicial** (`Resources/Seed/recipes.json`): as 54 receitas aprovadas em `docs/receitas-iniciais.md`, escritas durante o desenvolvimento com o Claude Code. Cobre pequenos-almoços, lanches, pratos de carne, peixe e vegetarianos, saladas para marmita e sopas. Os ingredientes ligam-se à base de alimentos pela chave (ex.: `peito-frango`), com quantidades para doses-padrão: 1 dose nos pequenos-almoços e lanches, 2 nos pratos e saladas (1 nos três que não vão na marmita) e 6 nas sopas; o gerador ajusta depois a porção. A app carrega-a em cada arranque e atualiza as receitas da biblioteca pela chave, por isso estas não se editam na app: para mudar uma, duplica-se.
  2. **As minhas receitas**: criar (botão + em Receitas), duplicar qualquer receita e editar ou apagar as minhas (menu ⋯ na página da receita). O editor (`RecipeEditorView`, com o rascunho `RecipeDraft` no `Domain/`) mostra os valores por dose enquanto se escreve, só oferece as unidades que o alimento tem (g, ml, unidades/fatias/dentes, q.b.) e só deixa guardar com nome, pelo menos uma refeição e ingredientes com quantidade. Guardam-se no mesmo formato da biblioteca (`RecipeSeed`), com chave `minha-<uuid>` e marcadas como minhas; o gerador e a lista usam-nas como as outras. As receitas da biblioteca que saem do `recipes.json` são apagadas no arranque seguinte; as minhas nunca.
  3. **Importar/exportar JSON**: cópias de segurança e entrada de receitas em lote.
  4. **Importar de um link** (v0.2): muitos sites de receitas publicam os dados em formato estruturado (schema.org/Recipe); a app lê ingredientes e passos, e eu confirmo a correspondência de cada ingrediente com a base de alimentos.
  5. **Futuro, com LLM**: converter texto livre (ex.: uma receita colada) para o mesmo formato.
- Ao propor ou escrever receitas, respeitar os critérios de `docs/receitas-iniciais.md`: alimentos de que não gosto (inclui abacate, pepino e curgete, que estão na base de alimentos mas nunca nas receitas; há um teste que o garante) e pratos em 30 minutos ou menos.

### 4.4 Gerador de plano
- Entrada: semana concreta (estados das células), metas, receitas, preferências, despensa e refeições bloqueadas.
- Para cada célula Casa/Marmita escolhe **receita + porção** (multiplicador de 0,5 a 2,0 em passos de 0,25).
- Restrições principais, por dia: kcal dentro da tolerância e proteína ≥ meta. Depois, por ordem: variedade (limite de repetições por semana; nada igual em dias seguidos, salvo sobras), reaproveitar ingredientes e gastar o que está a acabar a validade, custo (quando há preços).
- **Cozinhar uma vez, comer várias**: uma receita pode cobrir várias células (ex.: jantar de segunda → marmita de terça), respeitando os dias que aguenta no frigorífico.
- **Sopa**: o almoço e o jantar podem levar sopa como entrada (configurável na semana-tipo). A sopa faz-se em quantidade uma ou duas vezes por semana e o que não se come em 3 dias vai para o congelador. Conta para os totais do dia e para a lista de compras.
- Cada refeição mostra kcal e proteína da porção; cada dia mostra os totais face às metas.
- Depois de gerado (separador Plano, semana a semana): trocar a receita (lista ordenada pelo gerador), mudar a porção, mudar onde se come, manter ("bloquear") e "Gerar outra vez" só o resto, ou "Recomeçar com a semana-tipo". Uma refeição mudada à mão fica mantida. Cada mudança ajusta a semana sem a refazer (`MealPlanner.adjust`): mantém os pratos, dá prato às refeições que passaram a ser em casa, refaz as ligações de sobras e sopas (uma sopa que perdeu o lote junta-se ao lote anterior da mesma sopa, se couber) e escolhe de novo as porções; só troca pratos não mantidos num dia que continue fora das metas. Mover refeições entre dias ainda não existe.
- Lógica pura e determinística (semente fixa), coberta por testes.
- **Como funciona** (`MealPlanner`, no `Domain/`):
  1. **Sopas primeiro, em lotes**: cada sopa é feita na primeira refeição do lote e cobre as seguintes enquanto aguenta no frigorífico e tem doses; os lotes alternam de sopa.
  2. **Refeição a refeição, dia a dia**: cada refeição recebe o prato que melhor cobre a sua parte do dia (energia e proteína, já sem a sopa). Os pratos cozinham-se uma vez por semana e os pequenos-almoços e lanches até duas; nada se repete no mesmo dia ou no seguinte; a fonte principal de proteína (o alimento que dá mais proteína à receita) também muda de um dia para o outro; há um pequeno bónus para receitas que reaproveitam alimentos da semana.
  3. **Sobras**: o almoço prefere as sobras do jantar da véspera (receitas de 2 doses que aguentam e, se for marmita, que viajam), e o jantar prefere receitas que as deixem.
  4. **Porções do dia em conjunto**: experimenta todas as combinações de porções do dia e fica com a que põe o dia dentro do intervalo de energia, com a proteína mínima e cada refeição perto da sua parte. Se o dia falhar, troca um prato por um dos seguintes da lista enquanto isso aproxima o dia das metas.
- **Preferências** (`PlanPreferences`): alimentos excluídos e tempo máximo de preparação para dias úteis e fim de semana (por defeito 30 min); as sopas não contam para o tempo, porque se fazem em quantidade. Editam-se em Definições → Preferências.

### 4.5 Lista de compras
- Período: **semanal**, **mensal** ou **híbrido** (por defeito): mercearia, congelados e não perecíveis ao mês; frescos à semana.
- A lista mensal soma os planos das semanas do mês (o gerador pode planear semanas à frente).
- Algoritmo: somar os ingredientes do período → converter para a unidade base (g, ml, un) → subtrair a despensa → arredondar para embalagens → atribuir a um supermercado → agrupar por secção da loja.
- Itens manuais (não alimentares, extras) convivem com os gerados.
- Marcar como comprado atualiza a despensa (quando houver despensa, v0.2).
- **O que existe (v0.1)**: separador Lista, semana a semana, só semanal. `ShoppingCalculator` (no `Domain/`) soma os ingredientes do plano em gramas: cada prato conta a sua porção (as sobras contam no dia em que se comem, porque se cozinham junto), e cada sopa conta o lote inteiro uma vez, onde é feita. Arredonda para embalagens (`Tools/insa/packages.csv`: 57 alimentos, pesos escorridos nas conservas) ou, nos frescos ao peso, para unidades ("3 un", "16 dentes"); os líquidos aparecem em ml. Os ingredientes só q.b. ficam em "Confirmar em casa". Marca-se o que já foi comprado e acrescentam-se outros artigos; tudo fica guardado na semana (`ShoppingState` em `PlannedWeek`). Sem despensa, pede embalagens de coisas que costumam estar em casa (azeite, mostarda).

### 4.6 Supermercados (Portugal)
- Lista inicial: Continente, Pingo Doce, Lidl, Auchan (inclui as antigas lojas Minipreço), Mercadona, Intermarché, Aldi, El Corte Inglés e "Outro" (ex.: mercado, talho). Editável.
- Escolho um ou mais. Cada item da lista vai para um supermercado por esta ordem: loja preferida para o alimento/secção → loja com o preço conhecido mais baixo → escolha manual.
- **O que existe (v0.1)**: Definições → Supermercados, com Continente e Pingo Doce escolhidos por defeito; com mais de um, escolhe-se o supermercado de cada secção (as outras vão para o primeiro). Ainda não há preços nem escolha por alimento.
- **Produto de loja** (opcional): alimento, nome e marca (incluindo marcas próprias), tamanho da embalagem, preço, data do preço, código de barras.
- **Preços**: os supermercados não têm API pública. Fontes: introdução manual (ou a partir do talão) e, como complemento, o [Open Prices](https://prices.openfoodfacts.org) do Open Food Facts (preços colaborativos, leitura sem autenticação; cobertura em Portugal por confirmar). **Sem scraping** dos sites dos supermercados: é frágil e viola os termos de utilização.
- Com preços, a lista mostra o custo estimado por supermercado.

### 4.7 Despensa
- O que tenho em casa, com quantidade e (opcional) validade.
- Entradas: compras marcadas e edição manual. Saídas: refeições marcadas como feitas.
- O que está a acabar a validade ganha prioridade no gerador.

## 5. Futuro: Conselheiro (LLM)

Fora do âmbito por agora. Não criar código, separadores nem dependências para isto até ser decidido; o resto da app não pode depender dele.

- **Ideia**: chat em pt-PT que recebe um resumo gerado pela app (metas, plano da semana com totais, preferências, despensa) para dar conselhos, sugerir trocas e converter receitas em texto livre para o formato JSON da biblioteca. Propostas que mexem em dados aparecem como "Aceitar / Rejeitar" e a nutrição é recalculada pela app.
- **Como seria**: Claude API por HTTP direto (`URLSession`; Swift não tem SDK oficial), chave no Keychain, sem backend. O iPhone 12 não tem Apple Intelligence, por isso não há alternativa no próprio dispositivo. A API é paga à parte de qualquer subscrição do Claude.
- **Quando avançar**: carregar a skill `claude-api` do Claude Code antes de escrever código (modelos, preços e headers mudam).
- **Porta aberta desde já**: existe um único formato JSON de receitas (seed, importação/exportação e um futuro LLM usam o mesmo), e o `Domain/` calcula o resumo da semana (totais por dia face às metas) como tipo de valor, que serviria de contexto ao LLM.

## 6. Dados nutricionais

- **Alimentos genéricos**: Base de Dados da Composição de Alimentos (TCA) do INSA, **v7.1 (2026)**: 1376 alimentos, valores por 100 g de parte edível (as bebidas alcoólicas vêm por 100 ml e ficam de fora). O Excel (`insa_tca.xlsx`) descarrega-se gratuitamente no [PortFIR](https://portfir.insa.min-saude.pt/), em "Descarregar a BDCA em Excel", e não vai para o git.
- **Base de alimentos da app**: os alimentos escolhidos estão em `Tools/insa/foods.csv` (nome na app, secção da loja, peso por unidade, densidade e notas). `Tools/insa/convert_insa.py` gera `Resources/Seed/foods.json` (ver `Tools/README.md`). Em cada arranque, a app insere os alimentos novos e atualiza os existentes pela chave. Quando o INSA não tem o alimento exato, usa-se o mais parecido e a nota diz qual (ex.: carne picada, arroz basmati, manteiga de amendoim).
- **Alimentos que o INSA não tem**: usam os valores do rótulo de um produto concreto, tirados do Open Food Facts e guardados em `Tools/insa/label_nutrition.csv`; a nota do alimento diz qual é o produto. Assim estão o salmão fumado e o húmus (Pingo Doce) e as tortilhas de trigo (Continente). O louro só se usa q.b. e fica sem dados.
- **Condições de utilização do INSA**: a fonte tem de aparecer de forma visível onde os dados são usados ("Fonte: Base de Dados da Composição de Alimentos. Instituto Nacional de Saúde Doutor Ricardo Jorge, I. P. - INSA. v 7.1 - 2026"). A app mostra-a, com a do Open Food Facts quando a houver, na lista e na página de cada alimento, na lista e na página de cada receita e nas Definições.
- **Produtos de marca**: Open Food Facts por código de barras (API v2, `https://world.openfoodfacts.org/api/v2/product/<código>.json`), com `User-Agent` próprio, cache local e respeito pelos limites de pedidos. Dados sob licença ODbL.
- Valores por 100 g; posso sempre corrigi-los à mão.

## 7. Modelo de dados (rascunho)

`UserProfile`, `NutritionTargets`, `Food`, `Recipe`, `RecipeIngredient`, `WeekTemplate`, `Week`, `MealSlot` (dia, refeição, estado, estimativa se Fora), `PlannedMeal` (receita, porção, sopa opcional, bloqueada, feita), `PantryItem`, `Supermarket`, `StoreProduct`, `ShoppingList`, `ShoppingItem`.

- `UserProfile` existe uma só vez (criado no arranque) e guarda as metas, os dados do corpo para o cálculo e a distribuição pelas refeições; `NutritionTargets` e `MealDistribution` são os tipos de valor correspondentes no `Domain/`.
- `WeekTemplate` também existe uma só vez e guarda a grelha da semana-tipo (`WeekPattern` no `Domain/`), as sopas e as estimativas das refeições fora. `DayTargets` (no `Domain/`) calcula o que cabe a cada refeição em casa num dia.
- O gerador trabalha só com tipos de valor do `Domain/`: recebe um `PlanRequest` (dias, metas, distribuição, sopas, `PlanRecipe`s, preferências, refeições bloqueadas e semente) e devolve um `WeekPlan` com um `MealPlanEntry` por refeição (prato e sopa, cada um um `Dish` com receita, porção e, se for o caso, a refeição de onde vêm as sobras). Cada semana planeada é um `Week` (SwiftData) com a data de segunda-feira e um `PlannedWeek` em JSON (grelha da semana, sopas, estimativas das refeições fora só dessa semana, plano, refeições mantidas e semente). O estado do ecrã vive em `PlanScreenModel`.
- Modelos SwiftData compatíveis com CloudKit desde o início: sem `@Attribute(.unique)`, todas as propriedades opcionais ou com valor por defeito, relações opcionais e com inverso.
- Dinheiro em `Decimal`; nutrição em `Double`; semanas começam à segunda-feira.

## 8. Arquitetura e convenções

```
PlanMyMeals/
  App/            ponto de entrada e navegação (separadores: Plano · Lista · Receitas · Definições)
  Features/       uma pasta por ecrã/funcionalidade (views + estado); Shared/ para vistas usadas em vários ecrãs
  Domain/         lógica pura: nutrição, gerador de plano, lista de compras, conversão de unidades
  Data/           modelos SwiftData, importadores (seed INSA, Open Food Facts), exportação/importação JSON
  Services/       clientes de serviços externos (OpenFoodFactsClient)
  Resources/Seed/ JSON de alimentos, receitas e supermercados
PlanMyMealsTests/ testes Swift Testing (sobretudo Domain/)
Tools/            scripts auxiliares (ex.: converter a TCA do INSA)
docs/             propostas e notas de produto (ex.: receitas-iniciais.md)
```

- As pastas criam-se quando são precisas: `Services/` ainda não existe.
- `Domain/` não importa SwiftUI nem SwiftData: recebe e devolve tipos de valor (structs), para ser fácil de testar.
- Views usam `@Query` para listas simples; o estado de cada ecrã vive em classes `@Observable`.
- O projeto usa pastas sincronizadas do Xcode: basta criar os ficheiros no disco; não editar o `project.pbxproj` à mão.
- Strings da interface escritas diretamente em pt-PT; região de desenvolvimento `pt-PT`; números e preços com `FormatStyle` (vírgula decimal, "12,50 €"). A app fixa o locale `pt_PT` no ambiente do SwiftUI: formatar com `Text(valor, format:)`, porque `valor.formatted()` segue a região do telemóvel. Percentagens com `.percent` sobre um `Double` (0,25 → "25%"). Para escrever números, usar `NumberField` (`Features/Shared/`): aceita vírgula ou ponto, seja qual for o teclado, e atualiza o valor enquanto se escreve.
- Concorrência: modo Swift 6, isolamento por defeito no `MainActor`. Os tipos de `Domain/` são `nonisolated` e `Sendable`, para se poderem usar em qualquer contexto (incluindo os testes). Rede e importações em `async`.
- Antes de dar uma tarefa por terminada: build sem erros e testes a passar; se mexeu em ecrãs, verificar no simulador.
- Nunca commitar segredos (chaves da API, `.xcconfig` com chaves).

## 9. Comandos

```bash
# Build (-quiet mostra só avisos e erros)
xcodebuild -project PlanMyMeals.xcodeproj -scheme PlanMyMeals -destination 'platform=iOS Simulator,name=iPhone 16e' -quiet build
# Testes
xcodebuild -project PlanMyMeals.xcodeproj -scheme PlanMyMeals -destination 'platform=iOS Simulator,name=iPhone 16e' test
# Regenerar a base de alimentos depois de mudar Tools/insa/foods.csv, label_nutrition.csv ou packages.csv (só biblioteca padrão do Python)
python3 -I Tools/insa/convert_insa.py ~/Downloads/insa_tca.xlsx
```

- Simulador de referência: **iPhone 16e** (runtime iOS 26.3), com ecrã de 6,1" e 390×844 pt, igual ao do iPhone 12. Ver os disponíveis com `xcrun simctl list devices`.
- O scheme `PlanMyMeals` é partilhado (`PlanMyMeals.xcodeproj/xcshareddata`) e corre os testes de `PlanMyMealsTests/`.

## 10. Instalar no iPhone

- **Agora, com Apple ID gratuito**: no Xcode, Signing & Capabilities → Personal Team; no iPhone, ativar o Modo de programador (Definições → Privacidade e segurança; neste momento está desativado). A app expira ao fim de 7 dias: volto a instalá-la pelo Xcode e os dados mantêm-se, desde que não a apague. Sem iCloud/CloudKit.
- Identificador da app: `pt.pessoal.PlanMyMeals`. Se o Xcode disser que não está disponível, trocar por outro em Signing & Capabilities.
- **Mais tarde, se compensar, Apple Developer Program (99 €/ano)**: instalações válidas por um ano, TestFlight e sincronização iCloud.
- Como os dados só existem no iPhone, a **exportação/importação JSON** (app Ficheiros) faz parte do MVP: Definições → Cópia de segurança. Exporta um ficheiro `PlanMyMeals AAAA-MM-DD.json` (`Backup`, em `Data/`: formato `planmymeals-backup`, versão 1) com o perfil e as metas, a semana-tipo, as preferências, os supermercados, as minhas receitas (no formato da biblioteca) e as semanas planeadas. Restaurar pede confirmação e substitui tudo isso; os alimentos e as receitas da biblioteca vêm com a app e não entram na cópia. Uma cópia de uma versão mais recente é recusada; ingredientes de alimentos que já não existem ficam de fora e são indicados.

## 11. Roadmap

- **v0.1 (MVP)**: metas; semana-tipo e estados das células; base de alimentos (INSA) e biblioteca inicial de receitas; criar/editar receitas; gerador semanal; lista semanal agrupada por supermercado e secção; exportação/importação JSON.
- **v0.2**: planear várias semanas de uma vez; lista mensal e híbrida; despensa; importar receitas a partir de um link.
- **v0.3**: código de barras (Open Food Facts); preços e custo estimado; Open Prices.
- **Depois**: Conselheiro (LLM, secção 5); HealthKit (peso → recalcular metas); widget com as refeições do dia; Atalhos/Siri; notificações locais (ex.: "tirar o frango do congelador"); iCloud.

## 12. Decisões em aberto

- Metas concretas (kcal, proteína) e objetivo: são introduzidas na app, não neste ficheiro.
- Semana-tipo real: a de defeito é uma proposta (marmita ao almoço e ao lanche nos dias úteis, sopa ao jantar); ajustar à minha rotina na app.
- Inscrição no Apple Developer Program (só se a reinstalação semanal ou o iCloud o justificarem).
- Cobertura do Open Prices em Portugal.
- Tortilhas de trigo e húmus: nunca os comprei, por isso os valores são os de um produto de marca própria; trocar pelos do produto que vier a comprar.
- Correções manuais aos alimentos da base: como a base se atualiza em cada arranque, uma correção terá de ficar marcada para não ser substituída (decidir quando houver edição de alimentos).

## 13. Registo de decisões

| Data | Decisão |
|---|---|
| 2026-11-22 | Swift 6 + SwiftUI, só iOS, deployment target iOS 26.0 |
| 2026-11-22 | Local-first com SwiftData, sem backend; exportação/importação JSON no MVP |
| 2026-11-22 | LLM fora do âmbito por agora; fica como evolução futura (secção 5) |
| 2026-11-22 | Nutrição: TCA do INSA + Open Food Facts; números sempre calculados pela app |
| 2026-11-22 | Estados das refeições: Casa, Marmita, Fora (com estimativa), Saltar |
| 2026-11-22 | Lista de compras híbrida por defeito: despensa ao mês, frescos à semana |
| 2026-11-22 | Preços manuais + Open Prices; sem scraping de supermercados |
| 2026-11-22 | Receitas: biblioteca inicial escrita no desenvolvimento + receitas próprias; importação por link na v0.2 |
| 2026-11-22 | Sopa como entrada opcional do almoço e do jantar, feita em quantidade 1–2× por semana |
| 2026-11-22 | Receitas rápidas (30 min ou menos) e sem os alimentos excluídos em `docs/receitas-iniciais.md` |
| 2026-11-22 | Biblioteca inicial aprovada: 54 receitas; aceites o molho de tomate cozinhado e o queijo flamengo (só em tostas mistas e croissants) |
| 2026-11-22 | Projeto Xcode base: pastas sincronizadas, scheme partilhado, região pt-PT, identificador `pt.pessoal.PlanMyMeals` |
| 2026-11-22 | Base de alimentos: 83 alimentos da TCA do INSA v7.1 (2026), escolhidos em `Tools/insa/foods.csv`; o Excel fica fora do git e a fonte aparece na app (condição do INSA) |
| 2026-11-22 | Alimentos sem dados no INSA ficam sem nutrição, em vez de valores inventados; as receitas que os usam ficam sem totais |
| 2026-11-22 | Locale `pt_PT` fixo na interface: vírgula decimal seja qual for a região do telemóvel |
| 2026-11-22 | Alimentos que o INSA não tem: valores de um produto concreto do Open Food Facts, com a fonte visível (salmão fumado e húmus do Pingo Doce, tortilhas do Continente) |
| 2026-11-22 | Biblioteca de 54 receitas em `recipes.json`, com doses-padrão (1 / 2 / 6) e carregada em cada arranque; as receitas da biblioteca não se editam na app, duplicam-se |
| 2026-11-22 | Metas: Mifflin-St Jeor × atividade; perder −15 %, ganhar +10 %; proteína 1,8 g/kg por defeito; o cálculo só muda as metas com "Usar" |
| 2026-11-22 | Distribuição pelas refeições em percentagens (por defeito 25/35/10/30/0), aplicada em proporção às refeições de cada dia |
| 2026-11-22 | Refeições em uso = as que têm parte na distribuição; a semana-tipo e o plano ignoram as que estão a 0 % |
| 2026-11-22 | Refeição fora conta, por defeito, como a sua parte nas metas (editável por tipo de refeição); o resto do dia reparte-se pelas refeições em casa |
| 2026-11-22 | Gerador heurístico e determinístico: sopas em lotes, prato por refeição, porções de cada dia escolhidas em conjunto e trocas quando o dia falha; sobras do jantar para o almoço seguinte; variedade por receita e por fonte de proteína |
| 2026-11-22 | Semanas planeadas guardadas como JSON num único modelo `Week`; cada semana pode ter refeições fora (cantina, restaurante) com estimativa própria, e o resto do dia reajusta-se |
| 2026-11-22 | Lista de compras semanal: soma do plano arredondada a embalagens típicas (`packages.csv`), arrumada por supermercado e secção; comprados e extras guardados na semana |
| 2026-11-22 | Supermercados: Continente e Pingo Doce por defeito; secções atribuídas a um supermercado |
| 2026-11-22 | Abacate, pepino e curgete fora das receitas (trocados por húmus, ovo, pimento, cenoura, brócolos, cogumelos e feijão-verde; creme de curgete passa a creme de cenoura) |
| 2026-11-22 | Receitas próprias: criar, duplicar, editar e apagar na app, no mesmo formato da biblioteca; receitas que saem da biblioteca são apagadas no arranque |
| 2026-11-22 | Cópia de segurança num ficheiro JSON versionado (Definições → Cópia de segurança); restaurar substitui os meus dados, nunca a base de alimentos nem a biblioteca |
| 2026-11-22 | Mudar uma refeição à mão mantém-na ao gerar outra vez; os ajustes mantêm os pratos e só trocam nos dias que falham as metas |
