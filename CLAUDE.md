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
- Metas diárias: **kcal** (alvo com tolerância, por defeito ±5 %) e **proteína** (mínimo em g). Hidratos de carbono, gordura e fibra opcionais.
- Introdução manual ou cálculo assistido: Mifflin-St Jeor × fator de atividade, ajustado ao objetivo (perder / manter / ganhar); proteína em g por kg de peso.
- Distribuição das metas pelas refeições, configurável (ex.: pequeno-almoço 25 %, almoço 35 %, lanche 10 %, jantar 30 %).
- Preferências: alimentos excluídos e alergias, tempo máximo de preparação (por defeito 30 min; dia útil vs fim de semana).

### 4.2 Semana-tipo: onde como
- Grelha **dias × refeições** (pequeno-almoço, almoço, lanche, jantar, ceia; as refeições ativas são configuráveis).
- Cada célula tem um estado: **Casa** · **Marmita** (cozinhada em casa, comida fora) · **Fora** · **Saltar**.
- **Casa** e **Marmita** entram no plano e na lista de compras. **Fora** tem uma estimativa de kcal e proteína (valor por defeito por tipo de refeição, editável) que conta para o total do dia, para o plano compensar nas refeições de casa.
- Existe uma semana-tipo por defeito; cada semana concreta começa como cópia dela e pode ser alterada.

### 4.3 Alimentos e receitas
- **Alimento**: nutrição por 100 g (ou 100 ml) da parte comestível; secção da loja (frescos, talho, peixaria, laticínios, mercearia, congelados…); perecibilidade e validade típica em dias; peso comestível por unidade (ex.: 1 ovo M ≈ 50 g) e densidade quando é preciso converter ml↔g; embalagem típica (ex.: arroz 1 kg, ovos 6/12 un).
- **Receita**: ingredientes com quantidade, nº de doses, tipos de refeição onde encaixa, tempo de preparação, dias que aguenta no frigorífico, se congela, passos, etiquetas.
- A nutrição de uma receita é **sempre calculada** a partir dos ingredientes, nunca escrita à mão.
- Quantidades em **peso cru / como comprado** (evita confundir arroz cru com cozido).
- Ingredientes "q.b." (sal, especiarias): sem nutrição; aparecem na lista só se não houver na despensa.
- **De onde vêm as receitas** (todas acabam na mesma biblioteca e no mesmo formato JSON):
  1. **Biblioteca inicial** (`Resources/Seed/recipes.json`): as 54 receitas aprovadas em `docs/receitas-iniciais.md`, escritas durante o desenvolvimento com o Claude Code. Cobre pequenos-almoços, lanches, pratos de carne, peixe e vegetarianos, saladas para marmita e sopas. Os ingredientes ligam-se à base de alimentos por um identificador estável. A app carrega-a no primeiro arranque.
  2. **As minhas receitas**: criar, duplicar e editar na app (ex.: duplicar uma da biblioteca e ajustar).
  3. **Importar/exportar JSON**: cópias de segurança e entrada de receitas em lote.
  4. **Importar de um link** (v0.2): muitos sites de receitas publicam os dados em formato estruturado (schema.org/Recipe); a app lê ingredientes e passos, e eu confirmo a correspondência de cada ingrediente com a base de alimentos.
  5. **Futuro, com LLM**: converter texto livre (ex.: uma receita colada) para o mesmo formato.
- Ao propor ou escrever receitas, respeitar os critérios de `docs/receitas-iniciais.md`: alimentos de que não gosto e pratos em 30 minutos ou menos.

### 4.4 Gerador de plano
- Entrada: semana concreta (estados das células), metas, receitas, preferências, despensa e refeições bloqueadas.
- Para cada célula Casa/Marmita escolhe **receita + porção** (multiplicador de 0,5 a 2,0 em passos de 0,25).
- Restrições principais, por dia: kcal dentro da tolerância e proteína ≥ meta. Depois, por ordem: variedade (limite de repetições por semana; nada igual em dias seguidos, salvo sobras), reaproveitar ingredientes e gastar o que está a acabar a validade, custo (quando há preços).
- **Cozinhar uma vez, comer várias**: uma receita pode cobrir várias células (ex.: jantar de segunda → marmita de terça), respeitando os dias que aguenta no frigorífico.
- **Sopa**: o almoço e o jantar podem levar sopa como entrada (configurável na semana-tipo). A sopa faz-se em quantidade uma ou duas vezes por semana e o que não se come em 3 dias vai para o congelador. Conta para os totais do dia e para a lista de compras.
- Cada refeição mostra kcal e proteína da porção; cada dia mostra os totais face às metas.
- Depois de gerado: bloquear, trocar ou mover refeições e regenerar só o resto.
- Lógica pura e determinística (semente fixa), coberta por testes.

### 4.5 Lista de compras
- Período: **semanal**, **mensal** ou **híbrido** (por defeito): mercearia, congelados e não perecíveis ao mês; frescos à semana.
- A lista mensal soma os planos das semanas do mês (o gerador pode planear semanas à frente).
- Algoritmo: somar os ingredientes do período → converter para a unidade base (g, ml, un) → subtrair a despensa → arredondar para embalagens → atribuir a um supermercado → agrupar por secção da loja.
- Itens manuais (não alimentares, extras) convivem com os gerados.
- Marcar como comprado atualiza a despensa.

### 4.6 Supermercados (Portugal)
- Lista inicial: Continente, Pingo Doce, Lidl, Auchan (inclui as antigas lojas Minipreço), Mercadona, Intermarché, Aldi, El Corte Inglés e "Outro" (ex.: mercado, talho). Editável.
- Escolho um ou mais. Cada item da lista vai para um supermercado por esta ordem: loja preferida para o alimento/secção → loja com o preço conhecido mais baixo → escolha manual.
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

- **Alimentos genéricos**: Tabela da Composição de Alimentos (TCA) do INSA, v7.0 (2025), descarregável gratuitamente em Excel no portal PortFIR. Converter um subconjunto para JSON em `Resources/Seed/` com um script em `Tools/`. Uso pessoal; rever os termos se a app algum dia for distribuída.
- **Produtos de marca**: Open Food Facts por código de barras (API v2, `https://world.openfoodfacts.org/api/v2/product/<código>.json`), com `User-Agent` próprio, cache local e respeito pelos limites de pedidos. Dados sob licença ODbL.
- Valores por 100 g; posso sempre corrigi-los à mão.

## 7. Modelo de dados (rascunho)

`UserProfile`, `NutritionTargets`, `Food`, `Recipe`, `RecipeIngredient`, `WeekTemplate`, `Week`, `MealSlot` (dia, refeição, estado, estimativa se Fora), `PlannedMeal` (receita, porção, sopa opcional, bloqueada, feita), `PantryItem`, `Supermarket`, `StoreProduct`, `ShoppingList`, `ShoppingItem`.

- Modelos SwiftData compatíveis com CloudKit desde o início: sem `@Attribute(.unique)`, todas as propriedades opcionais ou com valor por defeito, relações opcionais e com inverso.
- Dinheiro em `Decimal`; nutrição em `Double`; semanas começam à segunda-feira.

## 8. Arquitetura e convenções

```
PlanMyMeals/
  App/            ponto de entrada e navegação (separadores: Plano · Lista · Receitas · Definições)
  Features/       uma pasta por ecrã/funcionalidade (views + estado)
  Domain/         lógica pura: nutrição, gerador de plano, lista de compras, conversão de unidades
  Data/           modelos SwiftData, importadores (seed INSA, Open Food Facts), exportação/importação JSON
  Services/       clientes de serviços externos (OpenFoodFactsClient)
  Resources/Seed/ JSON de alimentos, receitas e supermercados
PlanMyMealsTests/ testes Swift Testing (sobretudo Domain/)
Tools/            scripts auxiliares (ex.: converter a TCA do INSA)
docs/             propostas e notas de produto (ex.: receitas-iniciais.md)
```

- As pastas criam-se quando são precisas: `Services/`, `Resources/Seed/` e `Tools/` ainda não existem.
- `Domain/` não importa SwiftUI nem SwiftData: recebe e devolve tipos de valor (structs), para ser fácil de testar.
- Views usam `@Query` para listas simples; o estado de cada ecrã vive em classes `@Observable`.
- O projeto usa pastas sincronizadas do Xcode: basta criar os ficheiros no disco; não editar o `project.pbxproj` à mão.
- Strings da interface escritas diretamente em pt-PT; região de desenvolvimento `pt-PT`; números e preços com `FormatStyle` (vírgula decimal, "12,50 €").
- Concorrência: modo Swift 6, isolamento por defeito no `MainActor`. Os tipos de `Domain/` são `nonisolated` e `Sendable`, para se poderem usar em qualquer contexto (incluindo os testes). Rede e importações em `async`.
- Antes de dar uma tarefa por terminada: build sem erros e testes a passar; se mexeu em ecrãs, verificar no simulador.
- Nunca commitar segredos (chaves da API, `.xcconfig` com chaves).

## 9. Comandos

```bash
# Build (-quiet mostra só avisos e erros)
xcodebuild -project PlanMyMeals.xcodeproj -scheme PlanMyMeals -destination 'platform=iOS Simulator,name=iPhone 16e' -quiet build
# Testes
xcodebuild -project PlanMyMeals.xcodeproj -scheme PlanMyMeals -destination 'platform=iOS Simulator,name=iPhone 16e' test
```

- Simulador de referência: **iPhone 16e** (runtime iOS 26.3), com ecrã de 6,1" e 390×844 pt, igual ao do iPhone 12. Ver os disponíveis com `xcrun simctl list devices`.
- O scheme `PlanMyMeals` é partilhado (`PlanMyMeals.xcodeproj/xcshareddata`) e corre os testes de `PlanMyMealsTests/`.

## 10. Instalar no iPhone

- **Agora, com Apple ID gratuito**: no Xcode, Signing & Capabilities → Personal Team; no iPhone, ativar o Modo de programador (Definições → Privacidade e segurança; neste momento está desativado). A app expira ao fim de 7 dias: volto a instalá-la pelo Xcode e os dados mantêm-se, desde que não a apague. Sem iCloud/CloudKit.
- Identificador da app: `pt.pessoal.PlanMyMeals`. Se o Xcode disser que não está disponível, trocar por outro em Signing & Capabilities.
- **Mais tarde, se compensar, Apple Developer Program (99 €/ano)**: instalações válidas por um ano, TestFlight e sincronização iCloud.
- Como os dados só existem no iPhone, a **exportação/importação JSON** (app Ficheiros) faz parte do MVP.

## 11. Roadmap

- **v0.1 (MVP)**: metas; semana-tipo e estados das células; base de alimentos (INSA) e biblioteca inicial de receitas; criar/editar receitas; gerador semanal; lista semanal agrupada por supermercado e secção; exportação/importação JSON.
- **v0.2**: planear várias semanas de uma vez; lista mensal e híbrida; despensa; importar receitas a partir de um link.
- **v0.3**: código de barras (Open Food Facts); preços e custo estimado; Open Prices.
- **Depois**: Conselheiro (LLM, secção 5); HealthKit (peso → recalcular metas); widget com as refeições do dia; Atalhos/Siri; notificações locais (ex.: "tirar o frango do congelador"); iCloud.

## 12. Decisões em aberto

- Metas concretas (kcal, proteína) e objetivo: são introduzidas na app, não neste ficheiro.
- Refeições ativas e semana-tipo por defeito.
- Inscrição no Apple Developer Program (só se a reinstalação semanal ou o iCloud o justificarem).
- Cobertura do Open Prices em Portugal; formato e termos da TCA do INSA.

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
