# Fork do Prism Launcher com interface nova (QML)

Base: Prism Launcher 11.1.1 (tag `11.1.1`, clonada em `upstream/`, ~21 MB, com submódulo libnbtplusplus).
Pacman instalado: `prismlauncher 11.1.1-1.1`. Nada do instalado nem de `~/.local/share/PrismLauncher` foi tocado.

## 1. Arquitetura do Prism (medido no código)

Tudo é um executável só. O CMake monta uma biblioteca estática `Launcher_logic` (lógica + interface juntas)
e o `main.cpp` só chama ela. Ou seja: a separação existe por PASTA, não por biblioteca.

| Parte | Linhas (aprox.) | Onde |
|---|---|---|
| Interface (Qt Widgets) | ~45 mil + 63 arquivos `.ui` | `launcher/ui/` |
| Todo o resto (motor) | ~71 mil | `launcher/` (minecraft ~24k, modplatform ~12k, net ~3k, java ~2k, launch ~1.7k, meta, settings, tasks) |

Motor reaproveitável direto (nada de widget dentro):
- `InstanceList` (QAbstractListModel das instâncias), `BaseInstance`/`MinecraftInstance`, `PackProfile` (componentes/loaders/versões).
- `minecraft/auth/` (AccountList, MinecraftAccount, AuthFlow, passos MSA). O login em si é lógica; só o diálogo `MSALoginDialog` é widget.
- `net/` (NetJob, downloads, cache), `tasks/` (Task, ConcurrentTask, SequentialTask - têm sinais de progresso prontos pra barra).
- `modplatform/` (Modrinth, CurseForge/Flame, ATLauncher, FTB, Technic: APIs e tarefas de instalar modpack).
- `meta/` (lista de versões do Minecraft/Forge/Fabric...), `java/` (detecção/gestão de Java), `launch/` + `LaunchController`.
- `settings/` (SettingsObject) e modelos como `ModFolderModel`, `ResourceFolderModel`, `WorldList`, `VersionProxyModel`, `BaseVersionList`.

O acoplamento chato (lógica que chama widget): ~21 arquivos fora de `ui/` incluem `ui/...` ou usam QWidget/QDialog/QMessageBox:
`Application.cpp/h` (usa QApplication, temas, janela principal), `LaunchController` (pergunta de conta, java, memória via diálogos),
`InstanceTask`/`InstanceCreationTask`/`InstanceImportTask` (caixas de pergunta), `JavaCommon`, `NetJob` (diálogo de falha),
`ModFolderModel`/`ResourceFolderModel`, `PackProfile`, tarefas de instalar modpack (Flame/Modrinth/FTB/ATL), `EnsureAvailableMemory`, `ShortcutUtils`, updaters.
São pontos pequenos (um `QMessageBox::question` aqui, um diálogo ali) - resolvem-se trocando por um "interface de perguntas" (sinal + QML dialog).

## 2. Telas existentes (Widgets) e o que viram

- Janela principal: `MainWindow` + `InstanceView` (grade de instâncias em grupos), barra, sidebar de ações, barra de status/conta, notícias.
- Janela da instância (`pagedialog` + `pages/instance/`): Versão/loaders, Mods, Resource packs, Shader packs, Texture packs, Data packs, Mundos, Servidores, Screenshots, Logs, Notas, Configurações da instância (Java/memória/janela/comandos), Pack gerenciado.
- Nova instância (`NewInstanceDialog` + `pages/modplatform/`): Custom, Importar, Modrinth, CurseForge, ATLauncher, FTB, Technic.
- Baixar mods/resource/shaders (`ResourceDownloadDialog`, `ModPage`, `ResourcePage`, `ModFilterWidget`) - a tela mais complexa (busca, filtros, versões, dependências).
- Contas: `AccountListPage`, `MSALoginDialog` (código de dispositivo/navegador), skins, `ProfileSetupDialog`.
- Configurações globais (`pages/global/`): Launcher, Aparência, Minecraft, Java, Idioma, Ferramentas externas, API keys, Proxy.
- Diálogos diversos: copiar/exportar instância, escolher ícone, progresso, atualização, sobre, setup wizard, mods bloqueados do CurseForge, etc. (~35 diálogos).

## 3. Estratégia recomendada

**Novo front-end QML falando com o motor existente, no mesmo executável, por etapas, mantendo o ponto de entrada do Prism o mais intacto possível.**

Por que não reescrever o motor: ~71 mil linhas de coisa que quebra com cada mudança da Mojang/Microsoft/Modrinth; o Ramon quer continuar recebendo isso do upstream.
Por que não casca externa: ele pediu app só.

Como manter as atualizações do Prism oficial:
- `upstream/` fica como cópia limpa da tag (ou git remote). A interface nova mora em pasta NOSSA (`prism-fork/qml-ui/` ou `launcher/qmlui/`), ligada via UM `if(OPTION)` no CMake.
- Não editar arquivos do motor, salvo os ~21 pontos de acoplamento, e cada edição minúscula e documentada (patch em `patches/`). Atualizar = `git rebase`/aplicar patches na nova tag; conflitos só onde mexemos.
- Os `.ui`/widgets antigos ficam no código (podem ser mantidos como "modo clássico" e até usados de fallback pra telas ainda não refeitas - ver Etapa 1).

Técnicas:
1. `QApplication` continua (Application herda dele e o motor depende); a janela nova é um `QQuickView`/`QQmlApplicationEngine`. Widgets e QML convivem no mesmo processo, então diálogos antigos ainda podem abrir como ponte enquanto a tela nova não existe.
2. Camada de ponte em C++ (`QML_ELEMENT`): expor `InstanceList` (já é QAbstractListModel, serve direto num GridView com roles), `AccountList`, `Task` (progresso), `BaseVersionList`, `ModFolderModel`, `SettingsObject` (via wrapper Q_PROPERTY), e uma classe "Perguntas" que substitui QMessageBox por sinais.
3. Tema: um módulo QML `Theme` lê as cores do Caelestia (`~/.local/state/caelestia/scheme.json` ou o que o qtengine já aplica à paleta Qt) com FileSystemWatcher; escuro sempre.
4. Necessário adicionar ao CMake: `Qt6::Quick`, `Qt6::Qml`, `Qt6::QuickControls2` (pacote qt6-declarative já instalado) e `qt_add_qml_module`.

## 4. Ordem de prioridade das telas / etapas e tamanho

Tamanho: P = dias, M = 1-3 semanas, G = mês+ (considerando trabalho de IA com revisão do Ramon; ordem de grandeza).

| # | Etapa | Conteúdo | Tam. |
|---|---|---|---|
| 0 | Alicerce | CMake com Quick/Qml, janela QML vazia abrindo com pasta de dados separada, tema Caelestia, ponte `InstanceList` | P |
| 1 | Tela principal | Grade/lista de instâncias com ícones, grupos, busca, botão Jogar, menu (iniciar, parar, copiar, apagar, abrir pasta), barra de progresso do jogo, conta atual. Atalho: botões de coisas ainda não feitas abrem o diálogo Widgets antigo | M |
| 2 | Contas | Lista, adicionar conta Microsoft (código de dispositivo), trocar padrão, offline | P-M |
| 3 | Nova instância | Custom (versão + loader) e importar arquivo/URL; progresso de tarefa | M |
| 4 | Configurações da instância | Versão/loaders, Java/memória, janela, comandos, notas, logs ao vivo | M |
| 5 | Mods e pacotes (instalados) | Lista/ligar/desligar/apagar mods, resource/shader/data packs, mundos, screenshots, servidores | M-G |
| 6 | Baixar mods/modpacks | Modrinth + CurseForge: busca, filtros, versão, dependências, instalar modpack | G (a tela mais difícil) |
| 7 | Configurações globais | Java, Minecraft, idioma, API keys, proxy, ferramentas externas | M |
| 8 | Resto | Skins, exportar, atalhos, mods bloqueados do CurseForge, setup wizard, atualizador, FTB/ATL/Technic, tirar os diálogos Widgets do caminho | G |

Marcos úteis: após etapa 1+2 já dá pra abrir e jogar (usável como "launcher só de jogar"); após 5 cobre o uso diário; 6 é o que falta pra substituir de vez.
Total para substituir 100%: vários meses de sessões; para algo que ele já usa todo dia (etapas 0-5): ~1-2 meses.

## 5. Riscos

- Acoplamento motor-widget (~21 arquivos): baixo/médio, resolvível, mas é a parte que quebra em updates do upstream.
- `Application` exige QApplication e carrega tema/ícones Widgets; manter e só adicionar a janela QML.
- Ícones/ListViews: `InstanceView` é desenhado à mão (drag, grupos); em QML refazemos com GridView + modelo de grupos (o `InstanceList` guarda grupos como string por instância; precisa de proxy).
- Tela de baixar mods é gigante (filtros, paginação, dependências, resolução de arquivos bloqueados do CurseForge).
- Manutenção: cada release do Prism pode mexer nos ~21 arquivos; ter lista de patches evita surpresa.
- Chaves de API: BOM. O CMake do Prism já traz o client ID Microsoft e a chave CurseForge do projeto como padrão (`Launcher_MSA_CLIENT_ID`, `Launcher_CURSEFORGE_API_KEY`), então um build próprio funciona. Para distribuir pra outros, o certo seria chaves próprias.
- Marca/licença: Prism é GPL-3; fork precisa continuar GPL-3 e, se distribuir, trocar nome/ícone (regras do projeto). Uso pessoal é livre.
- Qt 6.12 (Arch) é novo; o Prism 11.1.1 pede Qt >= 6.4, ok. `-Werror` está ligado em `Launcher_logic`: com compilador diferente pode falhar por warning (ver seção 7).
- Mexer em tema Caelestia dinâmico: precisa de um watcher próprio, mas é simples.

## 6. Segurança dos dados do Ramon

- Prism usa `~/.local/share/PrismLauncher` (dados) e config do `QStandardPaths`. O fork NÃO deve apontar pra lá no começo.
- Pasta de dados separada: o Prism aceita `-d/--dir <pasta>` (modo "portátil"). Sempre rodar o fork com `prism-fork/dados-teste/` (ou export `XDG_DATA_HOME`/`XDG_CONFIG_HOME`/`XDG_CACHE_HOME` apontando pra pasta falsa como cinto-e-suspensório).
- Criar script `rodar-fork.sh` que SEMPRE passa `-d` + XDG isolado e recusa rodar se detectar o caminho real.
- Contas: tokens ficam em `accounts.json` dentro da pasta de dados (não no keyring, verificado no código), então pasta separada = contas separadas; logar de novo no fork.
- Importar instâncias reais: só COPIAR (nunca apontar pra mesma pasta `instances/`), e só depois que o fork estiver estável. O formato é o mesmo do Prism, então copiar funciona.
- Só trocar para a pasta real quando um backup (`tar` de `~/.local/share/PrismLauncher`) estiver feito.
- Binário: instalar em `~/.local/opt/prism-fork`, nome diferente (ex. `PrismLauncher-Valentim`), `.desktop` próprio; o pacote pacman continua intocado.

## 7. Compilação de teste (feita nesta análise)

Ambiente: CachyOS, gcc, clang, cmake, ninja (12 núcleos, 15 GB RAM, ~4 GB livres na hora), Qt 6.12.

Dependências para compilar (todas já presentes, o cmake configurou sem erros):
qt6-base (Core/Widgets/Concurrent/Network/Xml/DBus/OpenGL/Test), qt6-networkauth, qt6-5compat, qt6-declarative (futuro QML),
extra-cmake-modules, cmark, tomlplusplus, libarchive, zlib, java (JDK, usado para o javacheck), libqrencode e quazip/ghc estão em `libraries/` ou foram achados.
Configuração: `cmake -S upstream -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DLauncher_QT_VERSION_MAJOR=6`.
Resultado da compilação: ver a seção "Resultado do build" no final deste arquivo.

## 8. Próximos passos sugeridos

1. Ramon aprova a estratégia (QML por cima do motor, mesma janela, dados separados).
2. Etapa 0 (alicerce) + protótipo lado a lado da tela principal (skill de protótipo) para ele escolher o visual ANTES de programar.
3. Resolver a questão do client ID Microsoft/CurseForge cedo.

## Resultado do build
(preenchido abaixo)

COMPILOU SEM ERROS (2026-11-02): 499 passos, ~10 min com `ninja -j6` em baixa prioridade, binário `build/launcher/prismlauncher`.
Nenhum pacote do sistema precisou ser instalado. O binário NÃO foi executado (só rodar com `-d` numa pasta de teste, ver seção 6).

## Etapa 1 — feito (2026-11-02, Wanderley)

Branch `ui-nova` em `upstream/` (commits por parte, autor Ramon Valentim). Base continua a tag 11.1.1.

### O que entrou
- **Pasta nova `launcher/qmlui/`** (tudo da interface nova mora aqui):
  - `LibraryModel` (QSortFilterProxyModel sobre o `InstanceList` do motor): ordena por último acesso e expõe papéis
    `instanceId, name, iconKey, mcVersion, loader, loaderVersion, mods, played, playedSecs, lastPlayed, lastLaunch, running, crashed, group`.
    Loader = primeiro componente achado no `PackProfile` (NeoForge, Forge, Fabric, Quilt, LiteLoader; senão "Vanilla").
    Mods = contagem de `.jar` na pasta de mods (barato). Escuta `runningStatusChanged` de cada instância.
  - `QmlBridge` (objeto `Launcher` no QML): `play(id)` chama `APPLICATION->launch(inst)` = mesmo caminho do botão Launch antigo
    (LaunchController, conta padrão, Java, etc.). `stop`, `openInstance(id, página)` (janela de instância antiga),
    `openFolder`, `openClassic` (janela principal antiga), `openSettings`, `openAccounts`. Propriedades: conta padrão, total jogado,
    `selectedId` (usa o setting `SelectedInstance` do próprio Prism).
  - `QmlTheme` (objeto `Theme`): lê `$XDG_STATE_HOME/caelestia/scheme.json` (padrão `~/.local/state/...`, ou `PRISMFORK_SCHEME`),
    com QFileSystemWatcher (arquivo + pasta, porque o Caelestia troca o arquivo). Só aceita `mode: dark`. Sem o arquivo
    (Windows/outros) usa cores fixas = as do protótipo. Fonte: JetBrains Mono / JetBrainsMono Nerd Font se existir; senão a mono do sistema.
  - Provedor de imagem `image://instanceicon/<iconKey>` usando o `IconList` do motor.
  - QML (`qml/Main.qml` + `T`, `Btn`, `Tag`, `Cover`), embutido via `qmlui.qrc`. Só usa QtQuick, QtQuick.Window e QtQuick.Effects
    (sem QtQuick.Controls, pra não depender de estilo de plataforma).
- **Tela Biblioteca (Opção C, variação B)**: topo (logo, Biblioteca/Descobrir/Skins/Configurações, conta), destaque da instância
  selecionada (tag "Jogou há X", nome grande, versão · loader · mods · horas, ▶ Jogar / ■ Parar, Abrir página, ⋯),
  fundo que muda de cor com a instância, faixa de Novidades embaixo (estática nesta etapa), prateleira de capas 168x215
  (capa = degradê do tema + ícone da instância; hover levanta e mostra "▶ Jogar"; clique escolhe, duplo clique abre a página),
  "+ Nova", barra de status (nº instâncias / jogando / total jogado). Teclado: setas na prateleira, Enter joga.
- Telas ainda antigas (abrem os diálogos Widgets do Prism): página da instância, mods, config da instância, nova instância
  (abre a janela principal antiga), contas/skins e configurações globais. "Descobrir" = aviso "em breve".

### Pontos tocados no motor (patches mínimos, marcados com `[prism-fork]`)
- `launcher/Application.h/.cpp`: novo `showLauncherWindow()`; o início normal e a mensagem "activate" chamam ele em vez de
  `showMainWindow()`. Se `PRISM_CLASSIC_UI=1` ou o QML falhar, abre a janela antiga. A janela QML conta em `m_openWindows`
  (fechar = sai, a não ser que um jogo esteja rodando, igual ao Prism).
- `CMakeLists.txt`: opção `Launcher_ENABLE_QML_UI` (ON) + `find_package(Qt6 Quick Qml)`; `Launcher_QmlUI_AppName` = nome provisório.
- `launcher/CMakeLists.txt`: fontes/qrc do qmlui, link Quick/Qml; no Windows o windeployqt agora roda com `--qmldir` (antes `--no-quick-import`).
- `libraries/javacheck` e `libraries/launcher` CMake: `-source/-target 7` → `8` (o JDK 21 do sistema não compila mais Java 7;
  bytecode 8 roda em qualquer Java que o Minecraft usa). Sem isso o NewLaunch.jar não sai e o jogo não abre.

### Como rodar (seguro)
`~/Projetos/andamento/prism-fork/rodar-fork.sh` → sempre `-d ~/Projetos/andamento/prism-fork/dados-teste`, `XDG_DATA_HOME`/`XDG_CACHE_HOME` dentro dela,
e recusa se a pasta for a real (`~/.local/share/PrismLauncher`). `--classico` abre a interface antiga na mesma pasta.
Pasta de teste: cópia (reflink, btrfs, não ocupa espaço extra) do ATM10 To the Sky sem a linha de Java fixo da pasta real,
+ "Vanilla 1.21.4" e "Fabric 1.21.1" criadas à mão (só config, o Prism baixa o resto ao jogar).
Compilar: `cd ~/Projetos/andamento/prism-fork/build && nice ninja -j8` (reconfigura sozinho). Binário: `build/prismfork` (não `build/launcher/`).
Java da pasta de teste: `JavaPath=/usr/lib/jvm/java-21-openjdk/bin/java` no `dados-teste/prismlauncher.cfg` (este build tem o
baixador de Java desligado; sem JavaPath o assistente inicial aparece sempre).

### Testes feitos
- Abre direto na interface nova (sem janela na tela, `QT_QPA_PLATFORM=offscreen`) e o print sai em `prism-fork/etapa1-print.png`:
  3 instâncias reais da pasta de teste, ATM10 com NeoForge 21.1.250, 329 mods, 4h33 jogadas, "jogou há 11 horas", cores do Caelestia.
- Jogar: `PRISMFORK_TEST_PLAY="Vanilla 1.21.4"` → `Launcher.play()` → `APPLICATION->launch()` → LaunchController começou,
  baixou o meta do 1.21.4 e foi pra etapa de conta (AuthFlow). Testado com uma conta FALSA só pra pular o assistente; ela foi
  apagada depois. Falta o teste até o jogo abrir: precisa do login real do Ramon na pasta de teste.
- Ganchos de teste em `QmlUi.cpp` (só agem com a variável): `PRISMFORK_SNAPSHOT=<png>` e `PRISMFORK_TEST_PLAY=<id da instância>`.
- Pegadinha achada: o qrc mora na lib estática, precisa de `Q_INIT_RESOURCE(qmlui)` (feito no `QmlUi::show`).
- Pegadinha 2: defines do qmlui têm que ser PUBLIC, senão o PCH reaproveitado pelo executável quebra (-Werror=invalid-pch).
- 1ª abertura sem conta: o Prism mostra o "Configuração rápida" (página de login Microsoft; dá pra pular com Concluir).

### Nome provisório / trocar depois
"Prism Fork": só em `Launcher_QmlUI_AppName` (CMake) e no fallback `QMLUI_APP_NAME` de `QmlUi.cpp`. O binário/IDs do Prism
(`prismlauncher`, `org.prismlauncher...`) ainda são os originais - trocar isso é o passo de marca (ver Distribuição).

### Versão Windows (anotado, não gerado)
1. **Caminho recomendado: CI do GitHub do próprio Prism** (`.github/workflows/build.yml`). Já gera Windows MSVC e MinGW
   (x64 e arm64), portátil `.zip` e instalador `.exe`. Para o fork: subir o repo (público, GPL) no GitHub, Actions ligadas,
   rodar o workflow `Build` (ou um push). Artefato `PrismLauncher-Windows-MSVC-Portable-*.zip` é o que manda pros amigos.
   - Já ajustado: MinGW instala `qt6-declarative`; windeployqt leva os módulos QML (`--qmldir launcher/qmlui/qml`).
   - Conferir no 1º build: o aqt (MSVC) instala qtdeclarative por padrão; se faltar `QtQuick.Effects`, acrescentar em `modules:`.
   - A fonte JetBrains Mono não vem no Windows: embutir o TTF (licença OFL) no qrc e `QFontDatabase::addApplicationFont` (TODO).
   - Assinatura de código/updater: o workflow usa segredos do Prism; sem eles os passos de assinar são pulados (dá aviso SmartScreen).
2. Alternativa local: cross-compile com MinGW (Docker `msys2`/`mxe` com Qt6) ou build MSVC dentro do Wine - bem mais trabalhoso; só se o CI não der.
3. Nada da interface nova é só-Linux: o caminho do Caelestia simplesmente não existe no Windows e cai nas cores fixas.

### Distribuição (pendente, decidir antes de mandar pra alguém)
- **Nome e logo próprios** (regras da marca Prism): trocar `Launcher_Name`, `Launcher_DisplayName`, `Launcher_AppID`,
  ícones em `program_info/`, `.desktop`, nome do binário e pasta de dados (senão briga com o Prism instalado do amigo).
- **Licença**: continua GPL-3; repo público com o código-fonte e os avisos de copyright do Prism/MultiMC; dizer que é fork.
- **Login Microsoft**: o build usa o `Launcher_MSA_CLIENT_ID` do Prism. Pra distribuir, criar app no Azure (Entra ID, conta pessoal,
  "Allow public client flows"), pedir acesso à API do Minecraft no formulário da Mojang (aprovação demora) e passar
  `-DLauncher_MSA_CLIENT_ID=<id>` no CMake/CI. Mesma ideia pra chave do CurseForge (`Launcher_CURSEFORGE_API_KEY`).

### Falta (próximas etapas)
- Novidades reais (Prism tem `news/NewsChecker`; ou versões novas do Minecraft via `meta`).
- Progresso do "Abrindo o jogo..." (sinais do LaunchTask) e log ao vivo; diálogos do LaunchController ainda são Widgets.
- Busca/grupos na prateleira, capas personalizadas, menu de contexto (copiar/apagar/renomear).
- Etapa 2 (contas em QML), etapa 3 (nova instância), etc. conforme a tabela da seção 4.

### Correção do login Microsoft (2026-11-02)
Problema: ao entrar pelo navegador, a volta do login caía no Prism OFICIAL. O MSAStep usa `x-scheme-handler/<binário>`
(`prismlauncher://oauth/microsoft`) quando o esquema está registrado, e o `.desktop` do pacman atende esse esquema.
O fork tinha o mesmo binário/AppID, então `isSchemeHandlerRegistered()` dava verdadeiro e o retorno ia pro oficial.
Testado com curl no endpoint `authorize` usando o client ID do Prism: `http://127.0.0.1:<porta>` e `prismlauncher://...`
são aceitos; `prismfork://oauth/microsoft` é RECUSADO (`redirect_uri is not valid`). Ou seja, esquema próprio só serve com client ID próprio.
O que foi feito:
- `Launcher_APP_BINARY_NAME=prismfork` (nome provisório, uma linha em `CMakeLists.txt`): binário `build/prismfork`,
  config `prismfork.cfg` (a de teste foi copiada de `prismlauncher.cfg`), esquema `prismfork://`, auxiliares `prismfork_filelink`.
  Os arquivos de marca (`program_info/prismlauncher.{qrc,rc,ico,manifest}`) continuam com o nome antigo via `Launcher_BrandFiles`.
- Nova opção `Launcher_MSA_USE_URL_SCHEME` (OFF) em BuildConfig: com OFF o MSAStep SEMPRE usa o retorno por `http://127.0.0.1`
  (servidor local do próprio app), que não depende de registro nenhum e funciona igual no Windows. Ligar só quando tiver
  app próprio no Azure com `prismfork://oauth/microsoft` cadastrado.
- `.desktop` e instalador Windows (`win_install.nsi.in`) não registram mais `prismlauncher://` nem `curseforge://`,
  só o esquema do fork. Nenhum `.desktop` de usuário foi criado (não é necessário com o retorno por 127.0.0.1); nada do
  xdg-mime do sistema mudou (`xdg-mime query default x-scheme-handler/prismfork` = vazio).
- Entrar por código: o diálogo do Prism já mostra embaixo do botão (depois do "Ou") o código grande, botão de copiar,
  QR code e o link microsoft.com/link. Esse caminho só usa a internet (não depende de esquema) e segue funcionando.
- Windows: com a opção OFF não precisa registrar nada. Se ligar a opção, o instalador NSIS registra `HKCU\Software\Classes\prismfork`
  (a versão portátil .zip não registra; aí o Prism já cai sozinho no retorno por 127.0.0.1 porque é "portable").

### Arte dos modpacks e capas (2026-11-02)
- `qmlui/ArtCache`: para instância de modpack gerenciado (`ManagedPackType` flame/modrinth + `ManagedPackID`) busca a
  ficha do projeto (CurseForge `/v1/mods/<id>` com a chave do Prism; Modrinth `/v2/project/<id>`): logo = capa,
  1ª captura (CurseForge) ou imagem "featured" da galeria (Modrinth) = fundo do destaque. Cache em
  `<pasta de dados>/cache/qmlui-art/` + `index.json` (baixa uma vez só).
- Capa: arte ocupa tudo (cantos arredondados via máscara do MultiEffect; no renderizador por software fica canto reto).
  Sem arte: degradê liso do Caelestia + ícone no tamanho nativo ampliado com `smooth: false` (pixel art nítida).
  Tirados: quadriculado, brilho rosa e sombra.
- Destaque: arte grande com escurecimento suave (em cima pra barra, embaixo pra emendar, à esquerda pro texto); sem arte, degradê liso.
- Nome limpo (`displayName`): "All the Mods 10: To the Sky   ATM10SKY" vira "All the Mods 10: To the Sky" (corta o sufixo depois de 2+ espaços).
- Atenção pra testes: `QT_QPA_PLATFORM=offscreen` usa renderizador por software (sem efeitos). Print fiel só com a janela real
  (`PRISMFORK_SNAPSHOT=<png> timeout 7 ./rodar-fork.sh`).

### Qualidade do degradê, arte e diálogos (2026-11-02, 3ª rodada)
- **Causa das faixas**: a janela QML abria com superfície de 16 bits (RGB565) no NVIDIA/Wayland (medido no print: vermelho
  pulando de 8 em 8). Agora `QmlUi::show` pede RGBA 8-8-8-8 (`QSurfaceFormat`) antes de mostrar. Log com `QSG_INFO=1` confirma 8/8/8/8.
- **`qmlui/SmoothGradient`** (tipo QML `PrismFork.SmoothGradient`): degradê calculado em C++ na resolução real da tela
  (considera o devicePixelRatio), com dither triangular de ±1 nível e emendas suavizadas; só recalcula quando muda o tamanho.
  Usado no fundo sem arte, nas capas sem arte e nas emendas da arte. Sem shader, então roda até no renderizador por software.
- **Arte do destaque** (versão final, aprovada a ideia pelo Ramon): imagem ocupando o destaque inteiro (74% da altura,
  `PreserveAspectCrop`, smooth+mipmap), sem véu por cima. Só dois escurecimentos lisos: de baixo pra cima atrás do
  título/botões (62% da altura da imagem) e leve no topo (130 px) pela barra. A versão "imagem 1:1 na metade direita" foi rejeitada.
  O ArtCache baixa até 8 imagens da galeria (CurseForge screenshots / Modrinth gallery) e guarda a de maior resolução,
  ignorando banners (proporção fora de 0,9–2,6). Cache `cache/qmlui-art/index-v2.json`. O ATM10 Sky só tem 1 captura (992x733);
  as imagens da descrição são banners de 600–837 px, então não servem.
- **Diálogos no Hyprland/Windows**: `DialogParenter` (filtro de eventos no `qApp`): todo `QDialog` sem pai, na hora de
  aparecer, vira transient da janela QML e modal à janela. Testado: "Settings" abriu `float=true` centralizado.
- **Classe/app-id**: `setDesktopFileName(LAUNCHER_APP_BINARY_NAME)` → classe `prismfork` (era `org.prismlauncher.PrismLauncher`).
  Ao instalar de verdade, o `.desktop` do fork tem que se chamar `prismfork.desktop` pra o ícone bater. Regra de janela
  não é necessária; se um dia for: `class:^(prismfork)$`.
- Corrigido: a seleção voltava pra 1ª instância ao abrir (o ListView mexia no índice e gravava). Agora só clique/setas escolhem.
- Gancho de teste novo: `PRISMFORK_TEST_DIALOG=1` abre as configurações (diálogo antigo) após 4 s.


## Para quem for fazer a Etapa 2 (página da instância) — resumo
**Onde está tudo**
- Código: `~/Projetos/andamento/prism-fork/upstream`, branch `ui-nova` (base: tag 11.1.1). Tudo que é novo fica em `launcher/qmlui/`:
  - `QmlUi.cpp/.h`: janela QML, `QmlTheme` (objeto `Theme`, cores Caelestia/fallback, fonte), `QmlBridge` (objeto `Launcher`:
    play/stop/openInstance/openFolder/openClassic/openSettings/openAccounts, conta, total jogado, `selectedId`),
    provedor `image://instanceicon/<iconKey>`, `DialogParenter` (diálogos Widgets flutuam como filhos), ganchos de teste.
  - `LibraryModel.cpp/.h` (objeto `Library`): proxy do `InstanceList` com os papéis usados na tela (ver seção Etapa 1).
  - `ArtCache.cpp/.h`: arte de modpack (logo/galeria) com cache. `SmoothGradient.cpp/.h`: tipo QML `PrismFork.SmoothGradient`.
  - `qml/`: `Main.qml` (tela Biblioteca), `Cover.qml`, `Btn.qml`, `Tag.qml`, `T.qml` (texto padrão); lista em `qmlui.qrc`.
- Patches no motor (todos marcados `[prism-fork]`): `Application.cpp/.h` (showLauncherWindow, app-id), `MSAStep.cpp`,
  `buildconfig/BuildConfig.*` (MSA_USE_URL_SCHEME), `CMakeLists.txt` (nome prismfork, opções), `launcher/CMakeLists.txt`,
  `program_info/*` (arquivos de marca, esquemas), `libraries/{javacheck,launcher}/CMakeLists.txt` (Java 8).
- Hoje "Abrir página"/duplo clique chama `APPLICATION->showInstanceWindow(inst, página)` (janela Widgets antiga).
  Páginas antigas pra se inspirar/reaproveitar lógica: `launcher/ui/pages/instance/` (ModFolderPage, WorldListPage,
  ScreenshotsPage, InstanceSettingsPage, VersionPage, LogPage...). Modelos sem widget prontos pra expor no QML:
  `ModFolderModel`, `ResourcePackFolderModel`, `ShaderPackFolderModel`, `WorldList`, `ScreenshotList` (verificar), `PackProfile`,
  `instance->settings()` (SettingsObject: memória/Java/janela). Visual de referência: protótipo `prototipos/opcao-c-v2.html`, tela "Página da instância".
- Sugestão: criar `qml/InstancePage.qml` (StackView simples ou `Loader` trocando com a Biblioteca) + um `InstanceBridge` C++
  (Q_INVOKABLE que devolve modelos da instância). Manter os botões que ainda não existirem abrindo a página antiga.

**Compilar**
`cd ~/Projetos/andamento/prism-fork/build && nice ninja -j8` (já configurado; reconfigura sozinho ao mudar CMake). Binário `build/prismfork`.
Arquivo novo de C++: adicionar em `QMLUI_SOURCES` no `launcher/CMakeLists.txt`. QML novo: adicionar no `qmlui.qrc`.
Pegadinhas: defines do qmlui precisam ser PUBLIC (PCH); qrc precisa do `Q_INIT_RESOURCE(qmlui)` (já feito); `-Werror` ligado.
Checagem rápida de QML: `/usr/lib/qt6/bin/qmllint -I launcher/qmlui/qml launcher/qmlui/qml/Main.qml`.

**Testar (sem atrapalhar o Ramon)**
- Sempre `~/Projetos/andamento/prism-fork/rodar-fork.sh` (pasta `dados-teste`, nunca a real; recusa a pasta do Prism). Conta do Ramon já logada lá.
- Print sem abrir janela: `PRISMFORK_SNAPSHOT=/tmp/x.png QT_QPA_PLATFORM=offscreen timeout 8 ./rodar-fork.sh`.
  Atenção: offscreen usa renderizador por software (sem MultiEffect: cantos das capas ficam retos; o resto é fiel).
  Janela real só se o Ramon não estiver usando o PC (ele joga; não roubar foco). Fechar pelo PID (`pgrep -x prismfork`), nunca por hyprctl.
- Ganchos: `PRISMFORK_TEST_PLAY=<id da instância>` (aperta Jogar), `PRISMFORK_TEST_DIALOG=1` (abre configurações), `PRISM_CLASSIC_UI=1` (interface antiga).
- A instância selecionada fica em `SelectedInstance` no `dados-teste/prismfork.cfg`.

## Etapa 2 — feito (2026-11-02, Jurema)

Página da instância em QML (Opção C v2), abre com "Abrir página", duplo clique na capa ou pelo menu "⋯" (Mods / Configurações).
Volta com "← Biblioteca", clique no logo ou Esc. Troca de tela = fade curto (Biblioteca `libraryView` ↔ `InstancePage` na mesma janela).

### O que entrou
- **C++ `qmlui/InstanceData.{h,cpp}`** (tipo QML `PrismFork.InstanceData { instanceId; active }`), só embrulha o motor:
  - `ResourceListModel` (proxy com busca via `Resource::applyFilter`, ordem por nome) sobre `loaderModList()`, `shaderPackList()`,
    `resourcePackList()`. Papéis: name, version, fileName, isEnabled, icon, provider, issues, activeInGame, description, authors.
    `setEnabled(row)` = `setResourceEnabled` (renomeia `.disabled`, o motor pergunta se o jogo estiver aberto);
    `remove(row)` = `deleteResources` (vai pra lixeira via `FS::trash`).
  - `WorldsModel` (proxy do `WorldList`): nome, modo (pt-BR), "jogou há X", tamanho, `icon.png` do mundo.
  - `ScreenshotsModel`: pasta `screenshots`, mais novos primeiro, vigia a pasta.
  - Vigia pastas só com a página aberta (`active`), igual às páginas antigas (`startWatching/stopWatching`).
  - "ativo no jogo": shader lido de `config/iris.properties`/`oculus.properties`; resource packs de `options.txt` (`resourcePacks:`).
  - Ações: `openFolder(kind)`, `openFile`, `openOldPage(page)` (janela antiga), `checkModUpdates()` (mesmo fluxo do botão
    "Check for updates": `ResourceUpdateDialog` + `ProgressDialog` do motor, com parent nulo → o `DialogParenter` prende na janela),
    `copyWorld(row)` (`World::install` = cópia da pasta, nome "X (cópia dd-MM-aaaa HH.mm)").
  - Configurações: `settings()`/`saveSettings(map)` com a mesma lógica dos widgets antigos (OverrideMemory/Min/MaxMemAlloc,
    OverrideJavaLocation/JavaPath (+AutomaticJava=false se trocar na mão), OverrideJavaArgs/JvmArgs,
    OverrideWindow/LaunchMaximized/MinecraftWinWidth/Height). `loadJavas()` usa o `JavaInstallList` do motor; `browseJava()`;
    `totalRamMiB` via `HardwareInfo` (Linux/Windows/macOS).
  - Provedor `image://packicon/<arquivo b64>/<caminho interno b64>`: lê o PNG cru de dentro do .jar/.zip (ou pasta) no tamanho
    original (o cache do motor reduz pra 64 px com suavização, borrando pixel art). Carrega em outra thread.
- **QML novo**: `InstancePage.qml` (cabeçalho com arte do modpack, capa, nome, versão/loader, Pasta / Tela antiga / ▶ Jogar;
  cartões Tempo jogado / Último acesso / Mods ligados / Shader no jogo; abas), `ResourceTab.qml` (mods/shaders/packs em 2 colunas,
  chave liga/desliga, "Remover" no hover com confirmação na própria linha), `WorldsTab.qml`, `ShotsTab.qml` (grade 16:9 e
  visualizador em tela cheia com fundo sólido, setas ←/→, nunca amplia além do tamanho real), `SettingsTab.qml`
  (edita numa cópia; "Salvar"/"Desfazer" só aparecem se mudou algo), componentes `Toggle`, `Field`, `Segmented`, `PackIcon`
  (reduz suave, amplia pixel art sem suavizar, inicial do nome se não tiver ícone), `Scroll` (barra fina arrastável).
- "+ Baixar mods/shaders/packs" e "Mais opções (tela antiga)" abrem a janela antiga do Prism na página certa (download fica pra etapa 6).
- `Btn` ganhou `hovered`; tema ganhou cores de reserva `onError`, `onErrorContainer`, `onSecondaryContainer`, `onTertiaryContainer`.

### Ganchos de teste novos (`QmlUi.cpp`, só com a variável)
- `PRISMFORK_TEST_PAGE=<mods|shaders|resourcepacks|worlds|shots|settings>` abre a página da instância selecionada.
- `PRISMFORK_TEST_VIEW=<n>` (com `shots`) abre o print n grande. `PRISMFORK_SNAPSHOT_DELAY=<ms>` atrasa o print.
- `PRISMFORK_TEST_JS='<expressão>'` roda JS no contexto da janela (ex.: `instPage.instData.mods.setEnabled(0,false)`).

### Testado (offscreen, pasta de teste)
- Prints de todas as abas conferidos em tamanho real. Desligar/ligar mod (arquivo vira `.disabled` e volta), busca ("sodium" → 1),
  remover pack (foi pra lixeira de teste `dados-teste/.xdg/data/Trash`), salvar memória/janela no `instance.cfg`, copiar mundo,
  lista de Java (3 achados). Tudo desfeito depois. Na pasta de teste ficaram 6 prints falsos em `ATM10.../minecraft/screenshots` pra testar a aba Prints.
- Não testado: janela real (efeitos/cantos arredondados do cabeçalho só aparecem com GPU), "Procurar atualizações" de verdade
  (consulta 329 mods na internet), diálogos de confirmação do motor com o jogo aberto.

### Falta / ideias
- Aviso de atualização por mod na lista: o motor só sabe depois de rodar a checagem (não guarda); dá pra guardar o resultado do
  `CheckUpdateTask` e marcar a tag "atualização" na linha.
- Data packs, servidores, notas, logs ao vivo, versão/loaders: ainda pela "Tela antiga".
- Trocar a capa da instância, renomear/apagar mundo, apagar print.

## Etapa Descobrir — feito (2026-11-03, Isaura)

Worktree `~/Projetos/andamento/prism-fork/wt-descobrir` (branch `ui-descobrir`, saiu de `ui-nova` 29fd668), build em
`~/Projetos/andamento/prism-fork/build-descobrir`, pasta de teste `dados-teste-descobrir` (+ `dados-teste-atm` só pro teste do ATM10).
Script: `~/Projetos/andamento/prism-fork/rodar-descobrir.sh` (igual ao `rodar-fork.sh`, mas roda por um link `isaura-prism-link`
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

## Etapa Contas/Nova/Config — feito (2026-11-03, Bartolomeu)

Worktree `~/Projetos/andamento/prism-fork/wt-contas` (branch `ui-contas`, saiu do `ui-nova` 29fd668), build em `~/Projetos/andamento/prism-fork/build-contas`
(`-DLauncher_ENABLE_JAVA_DOWNLOADER=ON -DBUILD_TESTING=OFF`; compilar: `cd build-contas && nice ninja -j6 prismfork`),
pasta de teste própria `~/Projetos/andamento/prism-fork/dados-teste-contas` (cópia da `dados-teste`).
Rodar offscreen: `XDG_DATA_HOME=$D/.xdg/data XDG_CACHE_HOME=$D/.xdg/cache QT_QPA_PLATFORM=offscreen build-contas/prismfork -d $D`
(o `rodar-fork.sh` aponta pro `build/` principal; dá pra usar trocando `BIN`).

### C++ novo (`launcher/qmlui/`)
- `QmlTasks` (objeto `Tasks`): roda UMA tarefa do motor (`Task::Ptr`) e mostra progresso no `TaskCard.qml` (canto de baixo):
  título, status, %, barra (sem total = trecho que vai e volta), Cancelar, resultado (some sozinho se deu certo).
  Usado por criar/importar/copiar/exportar instância, trocar skin e baixar Java. Substitui o `ProgressDialog`.
- `QmlAccounts` (objeto `Accounts`, modelo de lista sobre o `AccountList`): papéis accountId/name/kind/status/statusOk/isDefault/busy/face/error;
  `setDefault`, `remove` (recusa se a conta estiver verificando), `refresh`, `move`, `addOffline(nome)` (mesmas regras do Prism:
  precisa de uma conta Microsoft válida; nome 3–16 `[A-Za-z0-9_]`).
  Login Microsoft = mesma lógica do `MSALoginDialog`: dois `AuthFlow` ao mesmo tempo (navegador com retorno em 127.0.0.1 e
  código de dispositivo); o primeiro que terminar vale. Propriedades `loginCode`, `loginLink`, `loginLinkFull` (?otc=), `loginQr`,
  `loginBrowserUrl`, `loginStatus`, `loginError`. Conta que já existia (mesmo perfil) é trocada pela nova.
- `SkinsData` (tipo QML `PrismFork.SkinsData`): `SkinList` do motor da conta padrão (pasta `SkinsDir`), capas do perfil
  (salvas em `skins/capes/<id>.png`; baixa as que faltam), `browseFile` (copia PNG), `importUrl`, `importUser(nome)` (API da
  Mojang: lookup → sessionserver → PNG), `removeSkin` (lixeira), `renameSkin`, `setSkinModel` (classic/slim), `setSkinCape`,
  `apply(chave)` = `NetJob` com `SkinUpload` + `CapeChange` (se mudou) + `refresh` da conta, `resetSkin` (`SkinDelete`).
- Provedores de imagem: `image://accountface/<id>/<rev>` (rosto 8x8 + chapéu), `image://skinview/<front|back>/<classic|slim>/<skin b64>/<capa b64|->/<rev>`
  (vista chapada 16x32 com segunda camada; skin 64x32 antiga = braço/perna espelhados; capa nas costas), `image://cape/<b64>`
  (frente da capa 10x16), `image://qr/<b64>` (QR 1 px por módulo, via `qrencode` que o Prism já usa). Tudo no tamanho real:
  quem amplia é o `Pixel.qml` (escala inteira, `smooth:false`, considera o devicePixelRatio) → pixel art nítida.
- `NewInstanceData` (tipo QML `PrismFork.NewInstanceData`): versões do Minecraft do meta (`net.minecraft`, ordenadas por data;
  filtros snapshot/antigas/busca), loader (`net.fabricmc.fabric-loader`, `org.quiltmc.quilt-loader`, `net.neoforged`,
  `net.minecraftforge`) com versões filtradas pelo Minecraft (Fabric/Quilt: qualquer uma a partir do 1.14, igual ao CustomPage),
  recomendada pré-escolhida. `create(nome, grupo, ícone)` = `VanillaCreationTask` + `InstanceList::wrapInstanceTask`;
  `importPack(arquivo ou link)` = `InstanceImportTask` (mesmo tratamento do ImportPage; `curseforge://` ainda não).
  Grava `LastUsedGroupForNewInstance`. A instância nova é selecionada (sinal `instanceSelectRequest` do motor → `selectedId`).
- `QmlActions` (objeto `Actions`, no mesmo arquivo `QmlNewInstance.*`): `rename` (`InstanceList::setData`), `setIcon`, `importIcon`,
  `setGroup`, `copy` (`InstanceCopyTask`; usa reflink/clone quando o sistema de arquivos permite), `remove` (`trashInstance`,
  senão `deleteInstance`), `undoDelete`, `exportZip` (mesmos filtros do ExportInstanceDialog: sem logs/crash-reports/caches),
  `exportPack(modrinth|curseforge)` (abre o `ExportPackDialog` antigo: muitas escolhas), capa própria:
  `setCover`/`clearCover` → `<instância>/.prismfork/cover.png` (máx. 1024 px). `LibraryModel` dá preferência a ela no `coverArt`
  (com `?v=<mtime>` pra recarregar) e ganhou `refreshArt()`.
- `QmlPrefs` (objeto `Prefs`): `values()`/`save(map)` sobre as chaves do motor (MinMemAlloc, MaxMemAlloc, JvmArgs, JavaPath,
  AutomaticJavaSwitch/Download, CloseAfterLaunch, pastas, Proxy*, MSAClientIDOverride, FlameKeyOverride, ModrinthToken, Language,
  NumberOfConcurrentDownloads, janela) + chaves só da interface nova registradas aqui: `QmlCoverSize` (small/medium/large),
  `QmlNewsPosition` (corner/bottom/never), `QmlHeroTint`. Proxy chama `updateProxySettings`; idioma chama
  `translations()->selectLanguage/updateLanguage`; trocar Java na mão desliga `AutomaticJavaSwitch` (igual ao widget antigo).
  Java: lista do `javalist()` (marca os baixados pelo launcher), `downloadJava(8|17|21|25)` = mesma fonte/lógica do
  `AutoInstallJava` (meta `net.minecraft.java`, runtime do `SysInfo::getSupportedJavaArchitecture()`, Manifest/Archive download),
  `removeManagedJava`.
- `InstanceExtras` (tipo QML `PrismFork.InstanceExtras`, `QmlInstanceExtras.*`): notas (`BaseInstance::notes/setNotes`) e log
  ao vivo (`LaunchTask::getLogModel()`, o mesmo da LogPage; papéis `line`/`level`), pausar/copiar/limpar/abrir pasta de logs.

### QML novo
`AccountsPage.qml` (Conta e skin), `NewInstancePage.qml`, `PrefsPage.qml` (Aparência/Java/Memória/Pastas/Rede e chaves/Idioma/Sobre;
edita cópia, "Salvar"/"Desfazer" só aparecem se mudou), `InstanceMenu.qml` (caixinhas do menu ⋯), `IconPicker.qml`, `Modal.qml`
(cartão sólido centralizado, SEM véu por cima da tela; clique fora/Esc fecha), `TaskCard.qml`, `SubNav.qml`, `FormLine.qml`,
`Slide.qml`, `Pixel.qml`, `LogTab.qml`, `NotesTab.qml`.
`Main.qml`: `screen` ("accounts"/"new"/"prefs") abre as telas inteiras com fade; "Skins", "Configurações", conta (canto) e "+ Nova"
não abrem mais a tela antiga. Menu ⋯ ganhou Renomear, Trocar ícone, Trocar capa, Mudar grupo, Copiar, Exportar, Apagar,
Desfazer o último apagar; abre AO LADO do botão (antes saía da janela com muitos itens). Avatar da conta = rosto da skin.
Capas da prateleira seguem `Prefs.coverSize` (132x170 / 168x215 / 200x256); novidades embaixo, no canto (cartão 250 px à direita) ou nunca.
`InstancePage.qml`: abas "Log" e "Notas".

### Motor
- `CMakeLists.txt` (raiz): `[prism-fork]` baixador de Java ligado também no Linux (antes OFF por padrão no Linux).
  O `build/` principal foi configurado com OFF no cache: lá precisa `-DLauncher_ENABLE_JAVA_DOWNLOADER=ON` (ou apagar a linha do cache).
- Nenhum outro arquivo do motor mudou neste branch.

### Testado de verdade (offscreen, `dados-teste-contas`)
- Prints conferidos em tamanho real: biblioteca, Conta e skin, login (código + QR), Nova instância (Vanilla e Fabric),
  Configurações (Aparência, Java), menu ⋯, caixa de apagar, cartão de progresso, Notas, Log, capas grandes + novidades no canto.
- Criou instância Fabric 26.3 / Fabric 0.20.1 (baixou os arquivos; apareceu e ficou selecionada); importou um `.mrpack` de teste;
  renomear, mudar grupo, copiar (com mundos) e apagar (foi pra lixeira de teste `.xdg/data/Trash`). Instâncias de teste apagadas depois.
- Conta offline criada e removida (a conta real `ValentimTr` ficou intacta). Login: pediu o código de dispositivo de verdade
  e mostrou na tela (cancelado, não logou). Skin de outro jogador por nome (`jeb_`) baixada pra pasta de skins de teste.
- Baixou Java 17 de verdade pelo botão (ficou em `dados-teste-contas/java/java-runtime-beta`). Salvar configurações grava no `prismfork.cfg`.
- NÃO testado: enviar skin/capa pra conta (mudaria a skin real do Ramon), "Voltar pra skin padrão" (idem), exportar .zip e escolher
  arquivo/ícone/capa (abrem seletor de arquivo = janela), log com o jogo rodando (abriria o Minecraft na tela), proxy.
- Atenção: cada abertura do app renova o token da conta; abrir muitas vezes seguidas dá 429 (limite da Mojang por alguns minutos,
  inofensivo, a conta fica "Verificando..." e volta sozinha).

### Falta / ideias
- Data packs e servidores na página da instância (ainda pela "Tela antiga").
- Importar link `curseforge://`; nome do modpack importado vem do arquivo (o motor usaria o nome do pack se ninguém digitar).
- Exportar Modrinth/CurseForge ainda usa o diálogo antigo; seletores de arquivo são os do sistema (no Linux, o portal).
- Rosto da conta offline (sem skin) mostra a inicial.

## Junção e revisão geral (2026-11-03, Clementina)

`ui-descobrir` e `ui-contas` juntados no `ui-nova` (merges `ae8465a` e `f9fdb2a`). Conflitos: `Main.qml` (o Descobrir virou
mais uma tela do sistema `screen` do Bartolomeu: `screen === "discover"`), `QmlUi.cpp`, `launcher/CMakeLists.txt`, `qmlui.qrc`
(ficaram os dois lados) e este PLANO (seções dos dois). O cartão de instalação fica em cima do cartão de tarefas quando os dois aparecem.
Os PLANO.md dos worktrees continuam lá (o Ramon decide se apaga os worktrees); este é o oficial. `~/Projetos/andamento/prism-fork/PLANO.md`
(fora do git) é a versão antiga até a Etapa 2; tudo dele está aqui.

**Build principal**: `build/` agora com `-DLauncher_ENABLE_JAVA_DOWNLOADER=ON` (baixar Java testado: Java 21 "baixado aqui").

### O que mudou na revisão
- **Topo único** `TopNav.qml`: Biblioteca / Descobrir / Skins / Configurações ficam iguais nas 4 telas (antes Skins e Configurações
  viravam "← Biblioteca"). `win.goTab(i)` no `Main.qml`. Telas internas (página da instância, nova instância) seguem com `SubNav`.
- **Texto de exemplo** dos campos (`Field`, notas, argumentos do Java) não some mais ao clicar; só quando digita.
- **Mensagens de progresso claras** `qmlui/FriendlyStatus.{h,cpp}`: traduz as frases do motor (inglês ou pt-BR, via
  `QCoreApplication::translate` com o contexto de cada classe) e troca as genéricas ("Executando tarefa 5 de 5") pela frase do
  sub-passo (sinal `stepProgress`). Downloads mostram "12 de 48 prontos · Baixando sodium.jar"; arquivos de sons/texturas (hash)
  viram "Baixando sons e texturas do jogo...". Ligado no `QmlTasks` (cartão de tarefas) e no `TaskWatcher` (instalações/atualizações).
  Pra traduzir frase nova: tabela `entries()` em `FriendlyStatus.cpp`.
- **Página da instância**: abas novas **Data packs** (por mundo, escolhido num `Dropdown`; pasta global se `GlobalDataPacksEnabled`;
  `+ Baixar data packs` usa o `ModDownload` da Isaura) e **Servidores** (`qmlui/QmlServers.{h,cpp}`, classe `QmlServersModel`: lê/grava
  `servers.dat` com o libnbtplusplus igual à ServersPage; ícone do servidor, "Ver quem está online" = `ServerPingTask`,
  ▶ Entrar = `APPLICATION->launch(..., MinecraftTarget)`, adicionar/editar (caixa), remover (confirma na linha), ↑/↓; travado com o jogo aberto).
  **Mundos**: Renomear (só o nome no level.dat) e Apagar (vai pra lixeira, `FS::trash`; recusa se não tiver lixeira) — o botão
  "Mais opções (tela antiga)" dos mundos saiu (virou atalho pra aba Data packs).
- **Perguntas do motor na tela nova**: `launcher/PrismForkHooks.{h,cpp}` (gancho, vazio na interface antiga) + `qmlui/QmlAsk.{h,cpp}`
  (objeto `Ask`) + `qml/AskBox.qml`. Trocadas: "Você já tem esse modpack (atualizar/criar outra)", "Mods opcionais" (lista de marcar,
  Modrinth e CurseForge), "Trocar o nome da instância?" e "Apagar mundos do modpack antigo?". Patches de 5–10 linhas marcados
  `[prism-fork]` em `InstanceTask.cpp`, `FlameInstanceCreationTask.cpp`, `ModrinthInstanceCreationTask.cpp`.
  Era isso que travava instalação offscreen (diálogo antigo esperando clique).
- **Fonte**: JetBrains Mono oficial (Regular/Bold/ExtraBold, OFL, `qmlui/fonts/`) embutida; só é carregada se o sistema não tiver (Windows).
- `CMakeLists.txt` raiz: `-mguard=cf` só se o compilador aceitar (o MinGW do Arch não aceita; o do MSYS2 sim).

### Ganchos de teste novos
- `PRISMFORK_TEST_STEPS=<arquivo>`: roteiro, uma linha por passo `<ms desde a abertura>|<expressão JS>` ou `<ms>|SNAP <png>`.
  Vários prints numa abertura só (menos renovação de token da conta). Ex.: `3000|win.goTab(2)` / `4000|SNAP /tmp/contas.png`.
  Úteis: `win.openPage(Launcher.selectedId, "servers")`, `instPage.tabId`, `instPage.openDownload("mod")`, `instPage.instData.*`,
  `win.openDiscover()`, `discover.search.query`, `discover.openRow(0)`, `discover.project.installModpack(i, nome)`,
  `win.openScreen("new")`, `newPage.create()`, `prefsPage.section`, `Ask.answer(i)`, `Ask.answerPick(true,[0])`, `Ask.testPick()` (lista de exemplo).

### Testado (offscreen, prints conferidos em tamanho real)
Biblioteca, menu ⋯, página da instância (todas as abas, inclusive Data packs/Servidores/Log/Notas/Configurações), Baixar mods
(mods e data packs), Procurar atualizações (ATM10: 329 mods, 55 atualizações achadas, nada aplicado), Descobrir (Modrinth/CurseForge),
instalar modpack CurseForge (Simply Optimized Forked) e Modrinth (Fabulously Optimized) com a pergunta nova respondida, lista de mods
opcionais (exemplo), nova instância Vanilla, Conta e skin, todas as seções das Configurações. Servidores: adicionar/editar/ordem/ping
(Hypixel respondeu 19 mil online). Instâncias e servidores de teste desfeitos depois (lixeira).

### Telas antigas que ainda aparecem (falta refazer)
- "Tela antiga" no cabeçalho da instância: **Versão/loaders** (VersionPage: trocar versão do Minecraft/loader, bibliotecas) — maior pendência.
- Configurações da instância → "Mais opções (tela antiga)": janela/console, tempo de jogo, comandos (pré/pós/wrapper), variáveis de ambiente,
  GameMode/MangoHud/GPU dedicada, conta por instância, entrar direto em servidor/mundo.
- Configurações gerais → "Todas as opções (tela antiga)" (ferramentas externas, tema de ícones, idioma avançado, etc.) e "Interface antiga".
- Exportar como pack Modrinth/CurseForge (`ExportPackDialog`).
- Diálogos do motor: `BlockedModsDialog` (mods do CurseForge que o autor bloqueou), `UntrustedModsDialog` e "sem arquivo de índice"
  (atualizar pack Modrinth antigo), escolha de mods opcionais do ATLauncher, perguntas do `LaunchController` (escolher conta, Java faltando,
  memória), confirmação de copiar mundo com o jogo aberto.
- Seletores de arquivo são os do sistema (portal no Linux) — isso fica.

### Versão Windows — gerada (2026-11-03, cross-compile no Linux, sem instalar nada no sistema)
Resultado: **`~/Projetos/andamento/prism-fork/PrismFork-windows.zip`** (51 MB; pasta portátil `PrismFork/`, com `portable.txt` = dados ficam
dentro da pasta, não mistura com Prism instalado no PC do amigo). Testado no Wine (prefixo separado `~/.cache/prismfork-wine`, sem
display, `-platform offscreen`): abre na interface nova, sem conta vai pra "Conta e skin", Nova instância lista versões, Descobrir busca
no Modrinth, fonte JetBrains Mono embutida. NÃO testado em Windows de verdade (SmartScreen vai reclamar: exe sem assinatura).
Como foi feito (tudo em `~/Projetos/andamento/prism-fork/windows/`, cópia dos scripts em `packaging/windows-cross/`):
1. Compilador: `mingw-w64-gcc` do Arch (já instalado, UCRT). Qt 6.12 + libs pra Windows = pacotes prontos do **MSYS2 ucrt64** baixados
   e extraídos em `windows/sysroot/` (`resolver.py` lê o índice `ucrt64.db` e resolve dependências; lista em `lista.txt`).
   O Qt do MSYS2 é 6.12.0, igual ao do sistema, então moc/rcc/qmlcachegen do sistema servem (`QT_HOST_PATH=/usr`).
2. `mingw-toolchain.cmake` + embrulhos `gxx.sh`/`gcc.sh` (acrescentam `-Wno-error` — o MinGW 16 dá avisos novos — e `include-fix/`
   com `Shellapi.h` → `shellapi.h`, porque o Linux diferencia maiúsculas).
3. `cd windows/build && nice ninja -j10` (configurado com `-DCMAKE_TOOLCHAIN_FILE=../scripts/mingw-toolchain.cmake -DCMAKE_BUILD_TYPE=Release
   -DLauncher_ENABLE_JAVA_DOWNLOADER=ON -DBUILD_TESTING=OFF -DLauncher_BUILD_PLATFORM=win-mingw-x64`). ~10 min do zero, segundos incremental.
4. `windows/scripts/empacotar.sh`: instala (componentes Runtime + Unspecified; o "bundle" do Prism não funciona em cross), copia plugins
   (platforms, imageformats, iconengines, tls, networkinformation, styles), módulos QML (QtQml, QtQuick + Window/Effects/Shapes/Layouts),
   `qt.conf`, runtime do GCC do sistema e as DLLs do sysroot seguindo os imports (objdump). Gera o zip.
- Pegadinhas: o Wine **não repassa `QT_QPA_PLATFORM`** → usar `wine prismfork.exe -platform offscreen`; caminhos dos ganchos de teste
  no formato `Z:/tmp/...`; `WINEDLLOVERRIDES="winemenubuilder.exe=d;mscoree=;mshtml="` (sem atalhos vazando pro menu do Linux).
- Caminho alternativo (oficial do Prism): CI do GitHub (`.github/workflows/build.yml`). Precisa do Ramon: subir o fork num repositório
  público na conta dele (`gh repo create`), ligar Actions e rodar o workflow "Build". Gera instalador `.exe` e zip MSVC também.

### Versão Linux
- Atalho do usuário `~/.local/share/applications/prismfork.desktop` ("Prism Fork", ícone do Prism, classe `prismfork`) que roda
  `~/Projetos/andamento/prism-fork/rodar-fork.sh` (pasta `dados-teste`, nunca a real). Não registra esquemas/links.
- O binário é o `build/prismfork` (usa o Qt do sistema). AppImage não foi feito: pra mandar pra outra pessoa no Linux, o caminho é
  linuxdeploy + plugin Qt (baixar as ferramentas) ou o CI do Prism (já gera AppImage).

## Nome definitivo: Mod's Chest (2026-11-03, Clementina)

| O quê | Valor |
|---|---|
| Nome exibido (janela, menu, Sobre) | `Mod's Chest` (`Launcher_DisplayName`, `Launcher_QmlUI_AppName`) |
| Nome comum / pasta de dados | `ModsChest` (`Launcher_CommonName`) → `~/.local/share/ModsChest` (Windows: `%APPDATA%\ModsChest`; portátil: a própria pasta) |
| Binário / esquema de link / .cfg | `modschest` (`Launcher_APP_BINARY_NAME`) → `modschest://`, `modschest.cfg` |
| App-id (Wayland), .desktop, ícone | `io.github.modschest.ModsChest` (`Launcher_AppID`; `setDesktopFileName` usa o app-id) |
| Variável de ambiente | `MODSCHEST_*` (ex.: `MODSCHEST_DATA_DIR`) |

- Arquivos de marca renomeados em `program_info/` (`io.github.modschest.ModsChest.{desktop.in,metainfo.xml.in,mime.xml,svg}`, `_256.png`,
  `ModsChest.icon`). `prismlauncher.{ico,rc,qrc,manifest}` mantêm o nome do arquivo (uso interno), mas o `.ico` já é o baú.
- Ícone provisório: baú em pixel art (`program_info/io.github.modschest.ModsChest.svg`), fundo escuro, fecho na cor de destaque.
- `.desktop` não se associa mais a `application/zip` (só `.mrpack` e `modschest://`).
- Créditos: Configurações → Sobre (fork do Prism Launcher/PolyMC/MultiMC, © de cada um, GPL-3.0, "não afiliado"), topo do README,
  `Launcher_Copyright`. `LICENSE`/`COPYING.md` intactos.
- Ficaram com nome antigo só coisas internas: módulo QML `PrismFork`, `PrismForkHooks`, variáveis `PRISMFORK_TEST_*`, pasta `.prismfork/` da capa.
- **Cache do build**: `Launcher_APP_BINARY_NAME`/`Launcher_QmlUI_AppName` são CACHE; em build já configurado passe
  `-DLauncher_APP_BINARY_NAME=modschest "-DLauncher_QmlUI_AppName=Mod's Chest"` (ou apague o `CMakeCache.txt`).
- O `build/` principal já está reconfigurado assim (binário `build/modschest`); `rodar-fork.sh` aponta pra ele.

### Limpeza do PC do Ramon (feita 2026-11-03)
Atalho `~/.local/share/applications/prismfork.desktop`, as pastas `dados-teste`, `dados-teste-contas`, `dados-teste-descobrir`,
`dados-teste-atm`, o prefixo Wine de teste `~/.cache/prismfork-wine` e o que ele vazou (6 `wine-extension-*.desktop` + ícones `hicolor`
de 03/11 15:57) foram pra LIXEIRA. Nenhum esquema `prismfork://`/`modschest://` registrado no xdg-mime. Prism oficial e
`~/.local/share/PrismLauncher` não foram tocados. Código, worktrees e builds continuam.
Obs.: `rodar-fork.sh` recria `dados-teste` vazia se for usado de novo.

## Como gerar os pacotes (passo a passo)

### Linux: AppImage (`ModsChest-x86_64.AppImage`)
Mesmo método do CI do Prism: o **sharun** copia TODAS as bibliotecas pra dentro, inclusive a glibc e o carregador, então
o AppImage roda em distros mais velhas que a do PC que compilou. Script: `packaging/linux/montar-appimage.sh`.
1. Ferramentas (binários oficiais, só uma vez) em `~/Projetos/andamento/prism-fork/ferramentas/`:
   `curl -L -o sharun https://github.com/VHSgunzo/sharun/releases/latest/download/sharun-x86_64-aio` e o
   `mkappimage-*-x86_64.AppImage` da release `continuous` de `github.com/DioEgizio/go-appimage` (salvar como `mkappimage`); `chmod +x` nos dois.
2. Compilar: `cd ~/Projetos/andamento/prism-fork/build && nice ninja -j8` (Release, baixador de Java ON, nome modschest — ver acima).
3. `~/Projetos/andamento/prism-fork/upstream/packaging/linux/montar-appimage.sh` → `~/Projetos/andamento/prism-fork/entrega/linux/ModsChest-x86_64.AppImage`
   (~66 MB). Ele instala o build num AppDir (`entrega/trabalho/AppDir`), roda `sharun lib4bin` com os plugins do Qt escolhidos
   (xcb, wayland, offscreen, imagens, svg, TLS, portal de arquivos — sem temas do KDE/GTK/qtengine) e os módulos QML
   (QtQml, QtQuick, Window, Effects, Shapes, Layouts), escreve o `.env` (`QML_IMPORT_PATH`, portal) e chama o mkappimage.
4. Testar sem janela, numa HOME limpa:
   `H=$(mktemp -d); cd $H && env -i HOME=$H PATH=/usr/bin:/bin QT_QPA_PLATFORM=offscreen APPIMAGE_EXTRACT_AND_RUN=1 PRISMFORK_TEST_STEPS=<roteiro> timeout 20 <AppImage>`
   (roteiro com `SNAP /tmp/x.png`, ver "Ganchos de teste"). Dados vão pra `$H/.local/share/ModsChest`.
- Já gerado uma vez (03/11, antes de pedirem pra parar), testado assim: abriu, sem conta foi pra "Conta e skin", Descobrir/Nova
  instância/Sobre ok. Isso é ANTERIOR às últimas mudanças, então gere de novo depois de mexer no código.
- Atenção: este PC usa pacotes CachyOS **x86-64-v3**; as bibliotecas embutidas exigem CPU com AVX2 (Intel 2013+/Ryzen). Pra servir em
  PC mais velho, gerar no CI do Prism (Ubuntu) ou numa máquina com Arch/Ubuntu comum.
- Faltam pra entrega ao amigo (não feitos, pedido suspenso): `LEIA-ME.txt` (instalar = dar permissão de execução e abrir; precisa de
  conta Microsoft com Minecraft ou conta offline depois de uma Microsoft; dados em `~/.local/share/ModsChest`) e, se quiser, um
  `instalar.sh` que copia o AppImage pra `~/.local/opt/ModsChest/` e cria `~/.local/share/applications/io.github.modschest.ModsChest.desktop`
  (Icon = o png extraído, `StartupWMClass=ModsChest`), mais `desinstalar.sh`.

### Windows: zip portátil (`ModsChest-windows.zip`)
Scripts em `packaging/windows-cross/` (cópia de trabalho em `~/Projetos/andamento/prism-fork/windows/scripts/`). Detalhes na seção
"Versão Windows — gerada" acima. Resumo:
1. Uma vez: sysroot do MSYS2 (`resolver.py ucrt64.db <pacotes>` → baixar a lista de `repo.msys2.org/mingw/ucrt64/` → extrair em
   `windows/sysroot/`). O Qt do MSYS2 precisa ser da MESMA versão do Qt do sistema (hoje 6.12.0); se o Arch atualizar o Qt, baixar o
   `qt6-*` correspondente do MSYS2.
2. Configurar (se `windows/build` não existir ou depois de trocar o nome):
   `cmake -S upstream -B windows/build -G Ninja -DCMAKE_TOOLCHAIN_FILE=windows/scripts/mingw-toolchain.cmake -DCMAKE_BUILD_TYPE=Release
   -DLauncher_QT_VERSION_MAJOR=6 -DLauncher_ENABLE_JAVA_DOWNLOADER=ON -DBUILD_TESTING=OFF -DLauncher_BUILD_PLATFORM=win-mingw-x64
   -DLauncher_APP_BINARY_NAME=modschest "-DLauncher_QmlUI_AppName=Mod's Chest"`
   (o `windows/build` atual ainda está com o nome antigo no cache: passar esses dois `-D` ou recriar a pasta).
3. `cd windows/build && nice ninja -j10`.
4. `windows/scripts/empacotar.sh` (use a versão de `packaging/windows-cross/`, que já usa os nomes novos) →
   `~/Projetos/andamento/prism-fork/entrega/windows/ModsChest-windows.zip`, pasta `ModsChest/` com `portable.txt` (dados ficam na pasta).
5. Testar no Wine sem janela: prefixo próprio, `WINEDLLOVERRIDES="winemenubuilder.exe=d;mscoree=;mshtml="`, sem `DISPLAY`/`WAYLAND_DISPLAY`,
   `wine modschest.exe -platform offscreen` (o Wine não repassa `QT_QPA_PLATFORM`), roteiro com caminhos `Z:/tmp/...`.
   ATENÇÃO: mesmo com o override, o Wine criou `wine-extension-*.desktop` e ícones na 1ª vez → conferir `~/.local/share/applications`
   e mandar pra lixeira depois.
- O `PrismFork-windows.zip` antigo (nome antigo) continua em `~/Projetos/andamento/prism-fork/`; o zip com nome novo NÃO foi gerado.
