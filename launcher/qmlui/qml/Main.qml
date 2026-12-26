import QtQuick
import QtQuick.Window
import PrismFork

Window {
    id: win
    width: 1280
    height: 760
    minimumWidth: 960
    minimumHeight: 620
    title: Qt.application.displayName
    color: Theme.c.background

    readonly property int pageInset: width < 1160 ? 20 : width < 1360 ? 32 : 48
    readonly property bool compactHeading: height < 700 || width < 1160

    // ------------------------------------------------------------ estado
    property int cur: -1                  // linha selecionada no Library
    property var sel: ({})                // dados da instância selecionada
    // O jogo pode estar em outra instância. Ao voltar ao launcher, a UI responde normalmente.
    readonly property bool renderPaused: visibility === Window.Minimized || visibility === Window.Hidden ||
                                         (!active && Library.anyRunning)
    readonly property var instPage: instanceLoader.item
    readonly property var discover: discoverLoader.item
    readonly property var skinsPage: skinsLoader.item
    readonly property var accountsPage: accountsLoader.item
    readonly property var prefsPage: prefsLoader.item
    readonly property var newPage: newLoader.item
    property bool menuOpen: false
    property bool pageOpen: false         // página da instância aberta
    property string screen: ""            // tela inteira aberta por cima: "accounts", "skins", "new", "prefs" ("" = biblioteca)
    function openScreen(name) {
        menuOpen = false;
        screen = name;
        pageOpen = false;
        if (name === "new" && newPage) newPage.reset();
    }
    readonly property bool discoverOpen: screen === "discover"   // [descobrir] tela Descobrir aberta
    function openDiscover() { openScreen("discover"); if (discover) discover.forceActiveFocus(); }
    function closeDiscover() { closeScreen(); }
    // abas das páginas (TopNav, hoje vazio): 0 Início, 1 Descobrir, 2 Skins, 3 Configurações
    function goTab(i) {
        if (i === 0) { pageOpen = false; closeScreen(); }
        else if (i === 1) openDiscover();
        else if (i === 2) openScreen("skins");
        else if (i === 3) openScreen("prefs");
    }
    // barra lateral: "home" | "discover" | "prefs" | "skins" | "new"
    function navigate(page) {
        if (page === "home") { pageOpen = false; closeScreen(); }
        else if (page === "discover") openDiscover();
        else if (page === "prefs") openScreen("prefs");
        else if (page === "skins") openScreen("skins");
        else if (page === "new") openScreen("new");
    }
    readonly property string sideCurrent: pageOpen ? "" : screen === "discover" ? "discover" : screen === "prefs" ? "prefs"
                                          : screen === "skins" ? "skins" : screen === "accounts" ? "accounts" : screen === "new" ? "new" : "home"
    function loaderIcon(l) {
        var s = String(l || "").toLowerCase();
        if (s.indexOf("neoforge") >= 0) return "neoforge";
        if (s.indexOf("forge") >= 0) return "forge";
        if (s.indexOf("fabric") >= 0) return "fabric";
        if (s.indexOf("quilt") >= 0) return "quilt";
        if (s.indexOf("vanilla") >= 0) return "vanilla";
        return "instancias";
    }
    function closeScreen() {
        screen = "";
        shelf.forceActiveFocus();
    }
    function openPage(id, tab) {
        if (!id) return;
        Launcher.selectedId = id;
        if (instPage) {
            instPage.tabId = tab || "mods";
            instPage.viewing = -1;
        } else {
            instanceLoader.setSource("InstancePage.qml", {
                info: Qt.binding(() => win.sel),
                pal: Qt.binding(() => win.heroPal),
                extras: sessionLog,
                tabId: tab || "mods"
            });
        }
        pageOpen = true;
        screen = "";
        if (instPage) instPage.forceActiveFocus();
    }
    function closePage() {
        pageOpen = false;
        shelf.forceActiveFocus();
    }

    readonly property var palettes: [
        [Theme.c.primaryContainer, Theme.c.primary],
        [Theme.c.tertiaryContainer, Theme.c.tertiary],
        [Theme.c.successContainer, Theme.c.success],
        [Theme.c.errorContainer, Theme.c.error],
        [Theme.c.secondaryContainer, Theme.c.secondary]
    ]
    function paletteFor(name) {
        var h = 0;
        for (var i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 9973;
        return palettes[h % palettes.length];
    }
    function metaLine(d) {
        if (!d || !d.instanceId) return "";
        var parts = [];
        if (d.mcVersion) parts.push(d.mcVersion);
        parts.push(d.loaderVersion ? d.loader + " " + d.loaderVersion : d.loader);
        if (d.mods > 0) parts.push(d.mods + (d.mods === 1 ? " mod" : " mods"));
        parts.push(d.played ? d.played + " jogadas" : "ainda não jogada");
        return parts.join("  ·  ");
    }
    function refresh() {
        if (Library.count === 0) { cur = -1; sel = ({}); return; }
        var r = Library.indexOfId(Launcher.selectedId);
        if (r < 0) r = 0;
        cur = r;
        sel = Library.get(r);
    }
    function pick(row) {
        var d = Library.get(row);
        if (d.instanceId) Launcher.selectedId = d.instanceId;
    }

    Connections {
        target: Library
        function onDataChanged() { win.refresh() }
        function onCountChanged() { win.refresh() }
        function onLayoutChanged() { win.refresh() }
        function onModelReset() { win.refresh() }
    }
    Connections {
        target: Launcher
        function onSelectedIdChanged() { win.refresh() }
    }
    property bool ready: false
    Component.onCompleted: { refresh(); ready = true; shelf.forceActiveFocus(); }

    readonly property var heroPal: sel.name && Prefs.heroTint ? paletteFor(sel.name) : palettes[0]


    // ------------------------------------------------------------ barra lateral fixa (todas as telas)
    SideBar {
        id: sidebar
        objectName: "sidebar"
        z: 40
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        loaderIconFor: win.loaderIcon
        compact: win.discoverOpen && !!discover && discover.filtersOpen && !discover.project
        current: win.sideCurrent
        currentInstance: win.pageOpen ? Launcher.selectedId : ""
        onNavigate: (page) => win.navigate(page)
        onOpenInstance: (id) => win.openPage(id)
        onOpenAccounts: win.openScreen("accounts")
    }

    // área à direita da barra: as páginas ocupam só ela
    Item {
        id: content
        anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom }

    // As estrelas ficam sobre o fundo preto da janela, inclusive na página de contas.
    Item {
        id: stars
        visible: !libraryView.visible || !libraryView.empty
        anchors.fill: parent
        readonly property var list: {
            var out = [], seed = 20241;
            function rnd() { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; }
            for (var i = 0; i < 116; i++) out.push({ fx: rnd(), fy: rnd(), kind: rnd() < 0.7 ? 0 : (rnd() < 0.6 ? 1 : 2), a: 0.3 + rnd() * 0.5 });
            return out;
        }
        Repeater {
            model: stars.list
            delegate: Item {
                required property var modelData
                x: Math.round(modelData.fx * (stars.width - 8)); y: Math.round(modelData.fy * (stars.height - 8))
                readonly property color tint: modelData.kind === 2 ? "#FFE9BE" : modelData.fy < 0.5 ? "#D5C2FF" : "#FFFFFF"
                opacity: modelData.a
                Rectangle { visible: modelData.kind < 2; width: modelData.kind === 0 ? 1 : 2; height: width; color: parent.tint }
                Rectangle { visible: modelData.kind === 2; x: -3; y: 0; width: 8; height: 2; color: parent.tint }
                Rectangle { visible: modelData.kind === 2; x: 0; y: -3; width: 2; height: 8; color: parent.tint }
            }
        }
    }

    // ------------------------------------------------------------ tela Início
    Item {
        id: libraryView
        anchors.fill: parent
        visible: !win.pageOpen && win.screen === ""

        readonly property bool empty: !win.sel.instanceId
        readonly property int pad: width < 840 ? 26 : 46
        readonly property int gap: 16
        readonly property int infoH: 84                       // parte de baixo do cartão (nome, versão, ícone do loader)
        readonly property int prefCoverH: Prefs.coverSize === "small" ? 120 : Prefs.coverSize === "large" ? 200 : Math.min(196, Math.round(shelfBox.cardW * 0.54))
        readonly property int shelfGap: height < 720 ? 16 : 26
        readonly property int fixedBelow: shelfGap + 46 + infoH + 10 + (shelfBox.pages > 1 ? 46 : 24)
        readonly property int coverH: Math.max(90, Math.min(prefCoverH, height - 250 - fixedBelow))
        readonly property int heroH: empty ? height : Math.max(250, Math.min(640, height - fixedBelow - coverH))

        // ------------------------------------------------------------ destaque (instância selecionada)
        Item {
            id: heroBox
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: libraryView.heroH
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Qt.tint(Theme.c.background, Qt.rgba(win.heroPal[0].r, win.heroPal[0].g, win.heroPal[0].b, 0.55))
            }
            // A capa do modpack sempre tem prioridade sobre o cenário da biblioteca.
            Item {
                anchors.fill: parent
                visible: heroImg.opacity < 1
                Image {
                    anchors.fill: parent
                    source: parent.visible ? "qrc:/qmlui/pixel/ceu-orbis.png" : ""
                    cache: false
                    smooth: false
                    fillMode: Image.PreserveAspectCrop
                    horizontalAlignment: Image.AlignRight
                    verticalAlignment: Image.AlignVCenter
                }
                Rectangle { anchors.fill: parent; color: win.heroPal[0]; opacity: !libraryView.empty && Prefs.heroTint ? 0.26 : 0 }
            }
            Image {
                id: heroImg
                anchors.fill: parent
                source: libraryView.visible ? (sel.heroArt || sel.coverArt || "") : ""
                cache: false
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                smooth: !source.toString().startsWith("qrc:/qmlui/pixel/biomas/")
                mipmap: smooth
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }
            // O cenário de boas-vindas já traz o degradê da prancheta.
            Rectangle {
                visible: !libraryView.empty
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#DE080612" }
                    GradientStop { position: 0.42; color: "#98090715" }
                    GradientStop { position: 0.72; color: "#10090715" }
                    GradientStop { position: 1.0; color: "#00000000" }
                }
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                visible: !libraryView.empty
                height: parent.height * 0.58
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#B0000000" }
                }
            }
            Rectangle { visible: !libraryView.empty; anchors.bottom: parent.bottom; width: parent.width; height: 4; color: Theme.c.outlineVariant }

            Item {
                id: heroIcon
                visible: !!win.sel.mcVersion
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: libraryView.pad; bottomMargin: 24 }
                width: heroBox.height < 330 ? 60 : 72
                height: width
                PixelBox { anchors.fill: parent; tone: "card"; px: 4 }
                PixelIcon { anchors.centerIn: parent; name: win.loaderIcon(win.sel.loader); size: 48 }
            }

            Column {
                id: hero
                anchors.left: parent.left
                anchors.leftMargin: libraryView.pad
                y: libraryView.empty ? Math.round((parent.height - height) * 0.51) : parent.height - height - (parent.height < 330 ? 20 : 42)
                width: Math.min(730, parent.width - 2 * libraryView.pad - (heroIcon.visible ? heroIcon.width + 20 : 0),
                                Math.max(480, parent.width * 0.57))
                spacing: libraryView.empty ? 16 : 10

                Tag {
                    visible: !!sel.instanceId && (sel.running || sel.crashed)
                    text: sel.running ? "Jogando agora" : "O jogo fechou com erro"
                    live: !!sel.running
                    color: sel.running ? Theme.c.successContainer : Theme.c.errorContainer
                    fg: sel.running ? Theme.c.success : Theme.c.error
                }
                T {
                    width: parent.width
                    text: sel.displayName || "Bem-vindo ao Orbis"
                    color: Theme.c.onSurface
                    font.pixelSize: libraryView.empty ? (heroBox.width < 830 ? 38 : 46) : (heroBox.height < 330 ? 30 : 39)
                    font.weight: Font.DemiBold
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
                T {
                    width: parent.width
                    text: libraryView.empty ? "Crie sua primeira instância ou explore os modpacks."
                                            : (sel.mcVersion ? "Minecraft " + sel.mcVersion + (sel.loader ? "  ·  " + sel.loader : "") : "Minecraft")
                    font.pixelSize: 18
                    color: Theme.c.onSurfaceVariant
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
                Row {
                    spacing: libraryView.empty ? 10 : 5
                    topPadding: heroBox.height < 330 ? 2 : 12
                    Btn {
                        visible: !!sel.instanceId
                        primary: true
                        big: true
                        width: 139; height: 63
                        danger: !!sel.running
                        text: sel.running ? "Parar" : "Jogar"
                        onClicked: sel.running ? Launcher.stop(sel.instanceId) : Launcher.play(sel.instanceId)
                    }
                    Btn {
                        visible: !!sel.instanceId
                        big: true
                        width: 181; height: 63
                        text: "Configurar"
                        onClicked: win.openPage(sel.instanceId, "settings")
                    }
                    Btn {
                        visible: !sel.instanceId
                        primary: true
                        big: true
                        icon: "criar"
                        width: 209; height: 63
                        text: "Criar instância"
                        onClicked: win.openScreen("new")
                    }
                    Btn {
                        visible: libraryView.empty
                        big: true
                        width: 214; height: 63
                        text: "Explorar modpacks"
                        onClicked: win.openDiscover()
                    }
                    Btn {
                        id: moreBtn
                        width: 67; height: 63
                        big: true
                        icon: "mais"
                        text: ""
                        onClicked: { menu.place(); win.menuOpen = !win.menuOpen; }
                    }
                }
            }
        }

        // ------------------------------------------------------------ minhas instâncias (cartões, uma "página" por vez)
        Item {
            id: shelfBox
            visible: !libraryView.empty
            anchors { left: parent.left; right: parent.right; top: heroBox.bottom; bottom: parent.bottom; leftMargin: libraryView.pad; rightMargin: libraryView.pad; topMargin: libraryView.empty ? 0 : libraryView.shelfGap }
            clip: true
            readonly property int perPage: Math.max(1, Math.min(5, Math.floor((width + libraryView.gap) / (274 + libraryView.gap))))
            readonly property int pages: Math.max(1, Math.ceil(Library.count / perPage))
            readonly property real cardW: (width - (perPage - 1) * libraryView.gap) / perPage
            property int pageIdx: 0
            function goPage(p) { pageIdx = Math.max(0, Math.min(pages - 1, p)); }
            onPagesChanged: goPage(pageIdx)
            onPerPageChanged: goPage(win.cur >= 0 ? Math.floor(win.cur / perPage) : 0)
            Connections { target: win; function onCurChanged() { if (win.cur >= 0) shelfBox.goPage(Math.floor(win.cur / shelfBox.perPage)) } }

            PixelTitle {
                id: shelfLab
                text: "Minhas instâncias"
                elide: Text.ElideNone
            }
            T {
                anchors { right: parent.right; verticalCenter: shelfLab.verticalCenter }
                text: "Ordem de uso recente"
                font.pixelSize: 15
                color: Theme.c.onSurfaceVariant
            }
            Item {
                id: shelf
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 46 }
                height: libraryView.coverH + libraryView.infoH + 10
                clip: true
                focus: true
                Keys.onLeftPressed: if (win.cur > 0) win.pick(win.cur - 1)
                Keys.onRightPressed: if (win.cur < Library.count - 1) win.pick(win.cur + 1)
                Keys.onReturnPressed: if (sel.instanceId) Launcher.play(sel.instanceId)
                Keys.onEnterPressed: if (sel.instanceId) Launcher.play(sel.instanceId)

                // rodinha do mouse troca de página
                WheelHandler {
                    orientation: Qt.Vertical
                    onWheel: (ev) => { shelfBox.goPage(shelfBox.pageIdx + (ev.angleDelta.y < 0 ? 1 : -1)); }
                }

                Repeater {
                    model: Library
                    delegate: Item {
                        id: tile
                        required property int index
                        required property string instanceId
                        required property string name
                        required property string iconKey
                        required property string displayName
                        required property string coverArt
                        required property string loader
                        required property string mcVersion
                        required property bool running
                        readonly property bool selected: index === win.cur
                        readonly property int slot: index - shelfBox.pageIdx * shelfBox.perPage   // posição na página atual
                        width: shelfBox.cardW
                        height: shelf.height
                        x: slot * (shelfBox.cardW + libraryView.gap)
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        visible: slot > -shelfBox.perPage - 1 && slot < 2 * shelfBox.perPage + 1

                        Loader {
                            anchors.fill: parent
                            active: libraryView.visible && tile.slot >= 0 && tile.slot < shelfBox.perPage   // só carrega a arte dos cartões da página
                            sourceComponent: tileFace
                        }
                        Component {
                            id: tileFace
                            Item {
                                PixelBox { anchors.fill: parent; tone: "card"; px: 5; hot: tileMa.containsMouse }
                                Cover {
                                    id: tileCover
                                    x: 5; y: 5
                                    width: parent.width - 10; height: libraryView.coverH
                                    radius: 0
                                    iconSize: libraryView.coverH < 130 ? 56 : 80
                                    iconKey: tile.iconKey
                                    art: tile.coverArt
                                    from: win.paletteFor(tile.name)[0]
                                    to: win.paletteFor(tile.name)[1]
                                    Tag {
                                        visible: tile.running
                                        anchors { left: parent.left; top: parent.top; margins: 8 }
                                        text: "jogando"
                                        live: true
                                        color: Theme.c.successContainer
                                        fg: Theme.c.success
                                    }
                                }
                                Rectangle { x: 5; y: 5 + libraryView.coverH; width: parent.width - 10; height: 3; color: tile.selected ? Theme.c.surfaceBright : Theme.c.outlineVariant }
                                Column {
                                    anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16 + 48 + 8; top: tileCover.bottom; topMargin: 14 }
                                    spacing: 2
                                    T { width: parent.width; text: tile.displayName; font.pixelSize: 20; font.weight: Font.DemiBold }
                                    T { width: parent.width; text: tile.mcVersion ? tile.loader + "  ·  " + tile.mcVersion : "Minecraft"; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
                                }
                                PixelIcon {
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter; verticalCenterOffset: (libraryView.coverH + 4) / 2 }
                                    visible: !!tile.mcVersion
                                    name: win.loaderIcon(tile.loader)
                                    size: 48
                                }
                                MouseArea {
                                    id: tileMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.pick(tile.index); shelf.forceActiveFocus(); }
                                    onDoubleClicked: win.openPage(tile.instanceId)
                                }
                                // botão Jogar/Parar que aparece por cima da capa
                                Btn {
                                    anchors { horizontalCenter: tileCover.horizontalCenter; bottom: tileCover.bottom; bottomMargin: 12 }
                                    primary: true
                                    big: true
                                    width: 139; height: Math.min(63, tileCover.height - 32)
                                    danger: !!tile.running
                                    text: tile.running ? "Parar" : "Jogar"
                                    opacity: tileMa.containsMouse || hovered ? 1 : 0
                                    enabled: opacity > 0
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    onClicked: tile.running ? Launcher.stop(tile.instanceId) : Launcher.play(tile.instanceId)
                                }
                            }
                        }
                    }
                }
            }

            // paginação: "1 de 2" e setas (só quando tem mais de uma página)
            Row {
                visible: shelfBox.pages > 1
                anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 4 }
                spacing: 12
                T { anchors.verticalCenter: parent.verticalCenter; text: (shelfBox.pageIdx + 1) + " de " + shelfBox.pages; font.pixelSize: 15; color: Theme.c.onSurfaceVariant; elide: Text.ElideNone }
                Repeater {
                    model: [-1, 1]
                    delegate: Item {
                        required property int modelData
                        readonly property bool ok: modelData < 0 ? shelfBox.pageIdx > 0 : shelfBox.pageIdx < shelfBox.pages - 1
                        width: 32; height: 32
                        PixelIcon { anchors.centerIn: parent; name: modelData < 0 ? "voltar-branco" : "avancar-branco"; size: 32; opacity: ok ? (pgMa.containsMouse ? 1 : 0.85) : 0.3 }
                        MouseArea { id: pgMa; anchors.fill: parent; hoverEnabled: true; enabled: ok; cursorShape: Qt.PointingHandCursor; onClicked: shelfBox.goPage(shelfBox.pageIdx + modelData) }
                    }
                }
            }
        }

        // menu do "⋯"
        MouseArea {
            anchors.fill: parent
            visible: win.menuOpen
            z: 9
            onClicked: win.menuOpen = false
        }
        Item {
            id: menu
            visible: win.menuOpen
            z: 10
            width: 270
            height: menuCol.implicitHeight + 20
            function place() {
                var p = moreBtn.mapToItem(libraryView, 0, 0);
                x = Math.min(libraryView.width - width - 8, p.x + moreBtn.width + 8);
                y = Math.max(8, Math.min(libraryView.height - height - 8, p.y + moreBtn.height - height));
            }
            PixelBox { anchors.fill: parent; tone: "card"; px: 5 }
            Column {
                id: menuCol
                anchors { fill: parent; margins: 10 }
                Repeater {
                    model: [
                        { label: "Renomear", act: "rename", need: true },
                        { label: "Trocar ícone", act: "icon", need: true },
                        { label: "Trocar capa", act: "cover", need: true },
                        { label: "Mudar grupo", act: "group", need: true },
                        { label: "Copiar instância", act: "copy", need: true },
                        { label: "Exportar", act: "export", need: true },
                        { label: "Abrir pasta da instância", act: "folder", need: true },
                        { label: "Configurações da instância", act: "settings", need: true },
                        { label: "Apagar", act: "delete", need: true, danger: true },
                        { label: "Desfazer o último apagar", act: "undo", need: false },
                        { label: "Interface antiga do Prism", act: "classic", need: false }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: menuCol.width
                        height: visible ? 34 : 0
                        visible: (!modelData.need || !!sel.instanceId) && (modelData.act !== "undo" || Actions.canUndoDelete)
                        color: itemMa.containsMouse ? (modelData.danger ? Theme.c.errorContainer : Theme.c.surfaceContainerHighest) : "transparent"
                        T { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } text: modelData.label; font.pixelSize: 14; color: modelData.danger ? Theme.c.error : Theme.c.onSurface }
                        MouseArea {
                            id: itemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.menuOpen = false;
                                if (modelData.act === "folder") Launcher.openFolder(sel.instanceId);
                                else if (modelData.act === "settings") win.openPage(sel.instanceId, "settings");
                                else if (modelData.act === "classic") Launcher.openClassic();
                                else if (modelData.act === "undo") Actions.undoDelete();
                                else instMenu.run(modelData.act, sel.instanceId);
                            }
                        }
                    }
                }
            }
        }
    }

    // Só cria a árvore de cada tela ao entrar. Um rascunho ou tarefa pendente
    // conserva o objeto necessário até que seja seguro liberá-lo.
    component PageLoader: Loader {
        anchors.fill: parent
        focus: visible
        active: visible || retain
        property bool retain: false
        property string pageName
        onLoaded: {
            item.objectName = pageName
            item.back.connect(win.closeScreen)
            item.toast.connect(toast.show)
        }
    }

    // O histórico da sessão sobrevive à destruição da aba de console.
    InstanceExtras { id: sessionLog; instanceId: win.sel.instanceId || "" }
    Loader {
        id: instanceLoader
        anchors.fill: parent
        visible: win.pageOpen
        focus: visible
        readonly property bool retain: !!item?.keepAlive
        active: visible || retain
        onLoaded: {
            item.objectName = "instPage"
            item.back.connect(win.closePage)
            item.toast.connect(toast.show)
        }
    }

    // Mantém a busca e a fila ao sair. As imagens dos resultados só ficam
    // ativas enquanto a página está em primeiro plano.
    PageLoader {
        id: discoverLoader
        pageName: "discover"
        visible: win.discoverOpen
        source: "DiscoverPage.qml"
        onLoaded: {
            retain = true
            item.createInstance.connect(() => win.openScreen("new"))
            item.goTab.connect(win.goTab)
            item.openInstance.connect(id => { Launcher.selectedId = id; win.closeDiscover() })
        }
    }

    InstallsCard {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 14 + (taskCard.visible ? taskCard.height + 10 : 0) }
        z: 15
        hidden: win.discoverOpen && !!discover?.project
        onOpenInstance: (id) => { Launcher.selectedId = id; win.closeDiscover(); win.pageOpen = false; }
    }

    PageLoader {
        id: skinsLoader
        pageName: "skinsPage"
        source: "SkinsPage.qml"
        visible: win.screen === "skins"
        retain: !!item?.busy
        onLoaded: item.openAccounts.connect(() => win.openScreen("accounts"))
    }
    PageLoader {
        id: accountsLoader
        pageName: "accountsPage"
        source: "AccountsPage.qml"
        visible: win.screen === "accounts"
        retain: Accounts.loginActive
        onLoaded: item.openSkins.connect(() => win.openScreen("skins"))
    }
    PageLoader {
        id: newLoader
        pageName: "newPage"
        source: "NewInstancePage.qml"
        visible: win.screen === "new"
        retain: !!item && Tasks.running
    }
    PageLoader {
        id: prefsLoader
        pageName: "prefsPage"
        source: "PrefsPage.qml"
        visible: win.screen === "prefs"
        retain: !!item?.dirty
        property string lastSection: "look"
        onLoaded: {
            item.section = lastSection
            item.sectionChanged.connect(() => lastSection = item.section)
            item.goTab.connect(win.goTab)
        }
    }

    // As ações podem terminar depois que o diálogo já fechou.
    Connections { target: Actions; function onMessage(text) { toast.show(text) } }
    Connections { target: Accounts; function onMessage(text) { toast.show(text) } }
    Loader {
        id: instMenu
        anchors.fill: parent
        active: false
        focus: active
        source: "InstanceMenu.qml"
        function run(action, id) {
            active = true
            if (item) item.run(action, id)
        }
        Connections {
            target: instMenu.item
            function onShowingChanged() {
                if (!instMenu.item.showing) instMenu.active = false
            }
        }
        onLoaded: {
            item.objectName = "instMenu"
            item.toast.connect(toast.show)
        }
    }

    // perguntas do motor durante tarefas (substitui as janelas antigas de pergunta)
    AskBox { objectName: "askBox" }

    // progresso das tarefas longas
    TaskCard {
        id: taskCard
        z: 25
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 14 }
    }

    // avisos rápidos
    PixelBox {
        id: toast
        z: 20
        y: 20
        x: accountsPage?.visible ? parent.width - width - accountsPage.inset : (parent.width - width) / 2
        width: Math.min(accountsPage?.visible ? accountsPage.noticeWidth : parent.width - 32, toastText.implicitWidth + 48)
        height: Math.max(52, toastText.implicitHeight + 32)
        tone: "control"
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        T { id: toastText; width: parent.width - 48; anchors.centerIn: parent; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 15; wrapMode: Text.Wrap; maximumLineCount: 4 }
        Timer { id: toastTimer; interval: 3500; onTriggered: toast.opacity = 0 }
        function show(msg) { toastText.text = msg; opacity = 1; toastTimer.restart(); }
    }
    }
}
