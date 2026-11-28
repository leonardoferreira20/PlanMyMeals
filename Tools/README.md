# Ferramentas

Scripts de apoio ao desenvolvimento. Não fazem parte da app.

## Base de alimentos (INSA)

`insa/convert_insa.py` gera `PlanMyMeals/Resources/Seed/foods.json`, a base de alimentos que a app carrega no arranque. Junta três ficheiros:

- o Excel da **Base de Dados da Composição de Alimentos** do INSA, com os valores nutricionais;
- `insa/foods.csv`, com os alimentos que a app usa e o que o INSA não tem: nome na app, secção da loja, peso por unidade, densidade e notas;
- `insa/label_nutrition.csv`, com os valores do rótulo dos alimentos que não existem na tabela do INSA.

### Regenerar o JSON

1. Descarregar o Excel no [PortFIR](https://portfir.insa.min-saude.pt/), em "Descarregar a BDCA em Excel" (`insa_tca.xlsx`). O Excel não vai para o git.
2. Correr o script na raiz do repositório. Usa só a biblioteca padrão do Python 3, que vem com as ferramentas de linha de comandos do Xcode:

   ```bash
   python3 -I Tools/insa/convert_insa.py ~/Downloads/insa_tca.xlsx
   ```

3. Ler os avisos, rever o diff do `foods.json`, compilar e correr os testes.

O script para com um erro se um código do INSA deixar de existir ou mudar de nome, por exemplo numa versão nova da tabela. Nesse caso, confirmar a correspondência e atualizar `insa_name` no CSV. Também avisa quando a energia não bate certo com os macronutrientes, o que costuma indicar colunas trocadas.

### Colunas de `foods.csv`

| Coluna | Conteúdo |
|---|---|
| `key` | Identificador estável (minúsculas, números e hífens). As receitas usam-no para se ligarem ao alimento: não mudar. |
| `section` | Secção da loja: `produce`, `butcher`, `fishmonger`, `deli`, `dairyAndEggs`, `bakery`, `pantry`, `frozen` ou `other`. |
| `name` | Nome na app. |
| `insa_code`, `insa_name` | Código e nome do alimento na tabela do INSA. Vazios se o INSA não o tiver: o alimento fica sem dados nutricionais. |
| `grams_per_piece`, `piece_name` | Peso comestível de uma unidade e o que é a unidade (ex.: `fatia`, `dente`; vazio para uma unidade inteira). |
| `grams_per_ml` | Densidade, para ingredientes medidos em ml. |
| `note` | Nota que a app mostra, por exemplo quando se usa um alimento parecido do INSA. |

### Alimentos que o INSA não tem

Os valores vêm do rótulo de um produto concreto, de preferência através do [Open Food Facts](https://world.openfoodfacts.org/). Cada alimento ocupa uma linha de `insa/label_nutrition.csv`:

| Coluna | Conteúdo |
|---|---|
| `key` | Chave do alimento em `foods.csv`, onde tem de ficar sem `insa_code`. |
| `energy_kcal`, `protein`, `carbohydrates`, `fat`, `fiber` | Valores por 100 g, como no rótulo. Se o rótulo não declarar a fibra, põe-se 0 só quando o alimento não a tem (ex.: peixe). |
| `source` | Fonte que a app mostra, ex.: `Open Food Facts (licença ODbL)`. |

A `note` do alimento em `foods.csv` diz de que produto são os valores (nome, marca e código de barras), para se poder confirmar ou trocar mais tarde.

### Embalagens

`insa/packages.csv` dá a embalagem típica dos alimentos que se compram embalados, para a lista de compras arredondar a embalagens inteiras:

| Coluna | Conteúdo |
|---|---|
| `key` | Chave do alimento em `foods.csv`. |
| `package_grams` | Gramas numa embalagem; nas conservas, peso escorrido. Nos líquidos, gramas (ml × densidade). |
| `package_name` | Como se chama, no singular: `lata`, `pacote`, `saco`… A app faz o plural. |

Os alimentos que se compram ao peso ou à unidade (fruta, legumes soltos, peixe inteiro) e os temperos ficam de fora.

### Condições de utilização

Ao descarregar o Excel, aceitam-se as condições do INSA: a fonte tem de aparecer de forma visível onde os dados forem usados. O script grava-a no `foods.json`, e a app mostra-a nas listas e nas páginas dos alimentos e das receitas e nas Definições. Os dados do Open Food Facts estão sob a licença ODbL e a app também mostra essa fonte.
