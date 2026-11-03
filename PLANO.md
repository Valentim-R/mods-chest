# PLANO (branch ui-contas)

O plano geral continua em `~/Projetos/prism-fork/PLANO.md` (fora do git). Aqui fica só o que este branch fez,
pra juntar no plano principal quando o `ui-contas` for unido ao `ui-nova`.

## Etapa Contas/Nova/Config — feito (2026-11-03, Bartolomeu)

Worktree `~/Projetos/prism-fork/wt-contas` (branch `ui-contas`, saiu do `ui-nova` 29fd668), build em `~/Projetos/prism-fork/build-contas`
(`-DLauncher_ENABLE_JAVA_DOWNLOADER=ON -DBUILD_TESTING=OFF`; compilar: `cd build-contas && nice ninja -j6 prismfork`),
pasta de teste própria `~/Projetos/prism-fork/dados-teste-contas` (cópia da `dados-teste`).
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
