# Fork do Prism com interface nova — notas do branch `ui-descobrir`

(O PLANO.md principal fica em `~/Projetos/prism-fork/PLANO.md`; esta seção é pra juntar lá depois.)

## Etapa Descobrir — feito (2026-11-03, Isaura)

Worktree `~/Projetos/prism-fork/wt-descobrir` (branch `ui-descobrir`, saiu de `ui-nova` 29fd668), build em
`~/Projetos/prism-fork/build-descobrir`, pasta de teste `dados-teste-descobrir` (+ `dados-teste-atm` só pro teste do ATM10).
Script: `~/Projetos/prism-fork/rodar-descobrir.sh` (igual ao `rodar-fork.sh`, mas roda por um link `isaura-prism-link`
pra outro teste não matar este com `pkill prismfork`).

### C++ novo (`launcher/qmlui/`)
- `Discover.{h,cpp}`
  - `SearchModel` (tipo QML `PrismFork.SearchModel`): busca no Modrinth/CurseForge de modpack, mod, shader, resource pack
    e data pack. Usa `ModrinthAPI`/`FlameAPI` do motor (`getSearchURL`, `documentToArray`, `loadIndexedPack`) com um
    `NetJob` próprio pra também ler do JSON: downloads, arte (galeria/captura), versões, loaders e categorias.
    Filtros: `query`, `provider`, `sort` (rótulos pt-BR; CurseForge começa em "Populares" porque "Destaques" ignora a busca),
    `mcVersion` (lista de releases do meta `net.minecraft`), `loader` (lista "neoforge,forge"), `category` (`/tag/category` do
    Modrinth, `/categories` do CurseForge). Paginação de 25 (`loadMore`). Com `instanceId` marca `installed`/`installedVersion`
    (metadados `.index` da pasta) e `hasUpdate`; modpack: instalado = alguma instância com `ManagedPackID` igual.
  - `ProjectInfo` (de `SearchModel.open(row)`): descrição (Modrinth: markdown → `markdownToHTML`; CurseForge:
    `/mods/<id>/description`), sem `<img>`/iframe (banners ficariam borrados/estourados; a galeria mostra as imagens),
    galeria, links, versões (`getProjectVersions`, com "só compatíveis" = versão+loader da instância) e `bestVersion`
    (1ª release compatível). `installModpack(i, nome)` = mesmo caminho da tela antiga: `InstanceImportTask(url, true, nullptr,
    {pack_id, pack_version_id})` dentro de `InstanceList::wrapInstanceTask`; logo baixada antes e instalada como ícone
    (`modrinth_<id>`/`curseforge_<id>`). O id da instância criada vem do sinal `InstanceList::instanceSelectRequest`.
  - `InstallCenter` (contexto `Installs`): lista de instalações (continua ao sair da tela), cartão flutuante `InstallsCard.qml`.
  - `TaskWatcher`: progresso/status/detalhe/erro/cancelar de qualquer `Task` do motor pro QML.
  - `DownloadQueue` (`PrismFork.DownloadQueue`): fila por instância; `review()` roda `GetModDependenciesTask` (igual ao
    "Review and confirm" antigo) e põe dependências com "pedido por X" / "talvez já instalado"; `confirm()` =
    `ConcurrentTask` de `ResourceDownloadTask` (metadados `.index` como a tela antiga). Data packs: escolhe o mundo
    (`<mundo>/datapacks` via `DataPackFolderModel`) ou a pasta global se ligada.
  - `CachedNetworkFactory`: imagens do QML com cache em disco em `<dados>/cache/qmlui-net` (400 MB).
- `ModUpdates.{h,cpp}` — `ModUpdateStore`: "Procurar atualizações" sem diálogos. Tarefa em etapas: mods sem origem →
  `EnsureMetadataTask` (Modrinth, depois CurseForge, sem perguntar um a um), depois `ModrinthCheckUpdate` + `FlameCheckUpdate`.
  Resultado guardado em memória e em `<dados>/cache/qmlui-updates/<instância>.json` (pack + arquivo novo completos, então
  "Atualizar" funciona depois de reabrir sem checar de novo). Só vale pra arquivos que ainda existem. Aplicar =
  `ResourceDownloadTask(..., "update")` (apaga o jar velho quando o novo chega).
- `InstanceData`: papel `updateTo` nas linhas de mods; `updateCount`, `unknownCount`, `updatesCheckedText`, `updateWatcher`,
  `applyWatcher`, `updateAll()`, `updateMod(row)`, `mcVersion`, `loaderName`, `loaderFilter`, `hasModLoader`, sinal `profileChanged`.
  O fluxo antigo com diálogos ficou como `openUpdateDialog()` (reserva).
- `LibraryModel`: perfil sem cache (CurseForge recém-instalado grava `mmc-pack.json` só com uid/versão) → `reload(Offline)` uma
  vez e, se continuar vazio, `reload(Online)` uma vez (igual ao 1º Jogar). Antes ficava "Vanilla" e todos os mods "incompatível?".
- `QmlUi.cpp`: registra os tipos novos, fábrica de rede com cache, `Installs`.

### QML novo
`DiscoverPage.qml` (grade de cartões, busca/filtros/ordem, Modrinth|CurseForge), `PackCard.qml`, `ProjectPage.qml`
(cabeçalho com arte, abas Sobre/Galeria/Versões, visualizador de imagem que nunca amplia, caixa Instalar com progresso),
`InstallsCard.qml`, `ModDownload.qml` (abas Mods/Shaders/Resource packs/Data packs, lista + detalhe, fila, revisão),
`ModRow.qml`, `Dropdown.qml` (lista por cima da janela, com filtro quando é longa), `Bar.qml` (barra de progresso),
`ArtImage.qml` (corta pra preencher; se a imagem for pequena, mostra no tamanho real sobre fundo liso, sem esticar).
Mudanças em arquivos existentes (pequenas, marcadas `[descobrir]`): `Main.qml` (aba Descobrir abre a tela, `InstallsCard`),
`InstancePage.qml` ("+ Baixar ..." abre `ModDownload`, aliases `download`/`instData` pros testes), `ResourceTab.qml`
(barra de progresso da checagem, "Atualizar tudo (N)", etiqueta "atualização", "versão → nova", botão "Atualizar" no hover).

### Testado de verdade (offscreen, `dados-teste-descobrir` / `dados-teste-atm`)
- Modrinth: Fabulously Optimized 6.5.0 (1.21.1) instalado em ~90 s, 48 mods com metadados, ícone, `ManagedPack*` certos.
- CurseForge: Simply Optimized Forked (1.21.1), 25 mods, em ~17 s. **ATM10 8.4 (CurseForge): 495 mods, 1,6 GB, ~100 s**, sem
  mods bloqueados.
- Baixar mods: AppleSkin (sem dependência) e Supplementaries (puxou Moonlight Lib como dependência) baixados na pasta certa.
- Atualizações: 24 achadas no FO; atualizar só o BetterGrassify trocou 1.8.6 → 1.8.7 (jar velho apagado).
- Prints conferidos: grade Modrinth e CurseForge, página do modpack (Sobre/Galeria/Versões), cartão de instalação,
  Baixar mods (mods e shaders, detalhe), revisão com dependência, checagem em andamento, etiquetas de atualização.

### Pegadinhas
- Mods bloqueados do CurseForge e "mods opcionais"/"atualizar instância existente?": são os diálogos Widgets do motor
  (`BlockedModsDialog`, `OptionalModDialog`, `askIfShouldUpdate`); aparecem presos à janela pelo `DialogParenter`.
  Offscreen eles travam o teste (ninguém clica) — visto com um pack "Halloween" do CurseForge.
  Instalar um modpack com o mesmo nome de um já instalado (ex.: FO do Modrinth e depois FO do CurseForge) pergunta se quer atualizar.
- Mod do CurseForge cujo autor bloqueou download por terceiros não traz versão nenhuma (o motor descarta arquivo sem URL):
  a tela diz "só pelo site do CurseForge" e tem o botão do site.
- `Task::run` é virtual: classe interna que herda `Task` não pode ter método `run` (`-Werror=overloaded-virtual`).
- Teste offscreen com vários `Timer` via `PRISMFORK_TEST_JS` + `Qt.createQmlObject(...)`; a saída padrão do launcher fica
  atrasada (buffer) — olhe `dados-teste-*/logs/PrismLauncher-0.log`.

### Falta / ideias
- Placeholder dos campos some quando o campo tem foco (comportamento do `Field.qml` comum).
- Status das tarefas do motor às vezes é genérico ("Executando tarefa 5 de 5"); dá pra traduzir as etapas.
- Atualizações só pra mods (shaders/resource packs não).
- Arte do destaque escolhe a maior imagem da galeria; alguns packs têm print com o F3 aberto (feio, mas é a arte do autor).
