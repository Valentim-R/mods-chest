// Interface nova - tela "Biblioteca" (Opção C, variação B: novidades embaixo, capas grandes)
import QtQuick
import QtQuick.Window
import PrismFork

Window {
    id: win
    width: 1280
    height: 760
    minimumWidth: 960
    minimumHeight: 620
    title: Launcher.appName
    color: Theme.c.background

    // ------------------------------------------------------------ estado
    property int cur: -1                  // linha selecionada no Library
    property var sel: ({})                // dados da instância selecionada
    property bool menuOpen: false
    property bool pageOpen: false         // página da instância aberta
    property string screen: ""            // tela inteira aberta por cima: "accounts", "skins", "new", "prefs" ("" = biblioteca)
    function openScreen(name) {
        menuOpen = false;
        pageOpen = false;
        screen = name;
        if (name === "new") newPage.reset();
    }
    // primeira abertura sem conta (o assistente antigo não aparece mais): leva direto a Gerenciar contas
    Timer { running: true; interval: 600; onTriggered: if (Accounts.count === 0 && win.screen === "") win.openScreen("accounts") }
    readonly property bool discoverOpen: screen === "discover"   // [descobrir] tela Descobrir aberta
    function openDiscover() { openScreen("discover"); discover.forceActiveFocus(); }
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
        instPage.tabId = tab || "mods";
        instPage.viewing = -1;
        screen = "";
        pageOpen = true;
        instPage.forceActiveFocus();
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
        compact: win.discoverOpen && discover.filtersOpen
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

    // ------------------------------------------------------------ tela Início
    Item {
        id: libraryView
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.pageOpen || win.screen !== "" ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        readonly property int pad: 44
        readonly property int gap: 16
        readonly property int infoH: 84                       // parte de baixo do cartão (nome, versão, ícone do loader)
        readonly property bool newsBottom: Prefs.newsPosition === "bottom"
        readonly property int newsH: newsBottom ? 34 + 12 : 0
        readonly property int prefCoverH: Prefs.coverSize === "small" ? 120 : Prefs.coverSize === "large" ? 200 : 164
        // o que sobra pro destaque (240 a 500); se faltar espaço, a capa dos cartões encolhe (mínimo 90)
        readonly property int fixedBelow: 40 + infoH + 10 + 36 + 12 + newsH
        readonly property int coverH: Math.max(90, Math.min(prefCoverH, height - 240 - fixedBelow))
        readonly property int heroH: Math.max(240, Math.min(500, height - (fixedBelow + coverH)))

        // estrelinhas fixas (pontos e cruzes de 1 a 2 px), sem animação
        Item {
            id: stars
            anchors.fill: parent
            readonly property var list: {
                var out = [], seed = 20241;
                function rnd() { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; }
                for (var i = 0; i < 80; i++) out.push({ fx: rnd(), fy: rnd(), kind: rnd() < 0.7 ? 0 : (rnd() < 0.6 ? 1 : 2), a: 0.3 + rnd() * 0.5 });
                return out;
            }
            Repeater {
                model: stars.list
                delegate: Item {
                    required property var modelData
                    x: Math.round(modelData.fx * (stars.width - 8)); y: Math.round(modelData.fy * (stars.height - 8))
                    opacity: modelData.a
                    Rectangle { visible: modelData.kind < 2; width: modelData.kind === 0 ? 1 : 2; height: width; color: "#FFFFFF" }
                    Rectangle { visible: modelData.kind === 2; x: -2; y: 0; width: 5; height: 1; color: "#FFFFFF" }
                    Rectangle { visible: modelData.kind === 2; x: 0; y: -2; width: 1; height: 5; color: "#FFFFFF" }
                }
            }
        }

        // ------------------------------------------------------------ destaque (instância selecionada)
        Item {
            id: heroBox
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: libraryView.heroH
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Qt.tint("#0E0E0E", Qt.rgba(win.heroPal[0].r, win.heroPal[0].g, win.heroPal[0].b, 0.55))
            }
            Image {
                id: heroImg
                anchors.fill: parent
                source: sel.heroArt || ""
                fillMode: Image.PreserveAspectCrop
                verticalAlignment: Image.AlignTop
                smooth: true
                mipmap: true
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }
            // escurece a esquerda (onde ficam título e botões) e a base
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#C8000000" }
                    GradientStop { position: 0.55; color: "#40000000" }
                    GradientStop { position: 1.0; color: "#00000000" }
                }
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#B0000000" }
                }
            }
            // borda de baixo em degrau (2 tons)
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 4; color: "#161616" }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 4 } height: 4; color: "#2A2A2A" }

            // ícone da instância no canto (como o raposinho do desenho)
            Item {
                id: heroIcon
                // some quando a caixa de novidades do canto passaria por cima (janela baixa)
                visible: !!sel.iconKey && !(newsCorner.visible && newsCorner.height + 20 + 10 + height + 28 > heroBox.height)
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 40; bottomMargin: 28 }
                width: 96; height: 96
                PixelBox { anchors.fill: parent; tone: "card"; px: 4 }
                Image {
                    anchors { fill: parent; margins: 12 }
                    source: sel.iconKey ? "image://instanceicon/" + sel.iconKey : ""
                    smooth: false; mipmap: false
                    fillMode: Image.PreserveAspectFit
                }
            }

            Column {
                id: hero
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: libraryView.pad; bottomMargin: 28 }
                width: Math.min(parent.width * 0.62, 760, parent.width - libraryView.pad - (newsCorner.visible ? 250 + 24 + 24 : (heroIcon.visible ? 96 + 40 + 24 : 24)))
                spacing: 10

                Row {
                    spacing: 8
                    visible: !!sel.instanceId
                    Tag {
                        text: sel.running ? "Jogando agora" : (sel.lastLaunch > 0 ? "Jogou " + sel.lastPlayed : "Nunca jogada")
                        live: sel.running || sel.lastLaunch > 0
                        color: Theme.c.successContainer
                        fg: Theme.c.success
                    }
                    Tag { visible: !!sel.group; text: "Grupo: " + (sel.group || "") }
                    Tag {
                        visible: !!sel.crashed
                        text: "fechou com erro da última vez"
                        color: Theme.c.errorContainer
                        fg: Theme.c.error
                    }
                }
                T {
                    width: parent.width
                    text: sel.displayName || "Nenhuma instância ainda"
                    font.pixelSize: heroBox.height < 320 ? 30 : 39
                    font.weight: Font.DemiBold
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
                T {
                    width: parent.width
                    text: sel.instanceId ? ("Minecraft " + sel.mcVersion + "  ·  " + sel.loader) : "Crie a primeira em \"Criar instância\", na barra ao lado."
                    font.pixelSize: 18
                    color: Theme.c.onSurfaceVariant
                }
                Row {
                    spacing: 12
                    topPadding: 4
                    Btn {
                        visible: !!sel.instanceId
                        primary: true
                        big: true
                        text: sel.running ? "Parar" : "Jogar"
                        onClicked: sel.running ? Launcher.stop(sel.instanceId) : Launcher.play(sel.instanceId)
                    }
                    Btn {
                        visible: !!sel.instanceId
                        big: true
                        text: "Abrir página"
                        onClicked: win.openPage(sel.instanceId)
                    }
                    Btn {
                        visible: !sel.instanceId
                        primary: true
                        big: true
                        icon: "criar"
                        text: "Criar instância"
                        onClicked: win.openScreen("new")
                    }
                    Btn {
                        id: moreBtn
                        big: true
                        icon: "mais"
                        text: ""
                        onClicked: { menu.place(); win.menuOpen = !win.menuOpen; }
                    }
                }
            }
        }

        // ------------------------------------------------------------ novidades (embaixo, no canto ou nunca: Configurações > Aparência)
        readonly property var newsItems: [
            { tag: "Novo", text: "Contas e skins na tela nova" },
            { tag: "", text: "Nova instância com Fabric, Quilt, NeoForge e Forge" },
            { tag: "", text: "Menu ⋯: copiar, renomear, capa, grupo, exportar" }
        ]
        Item {
            id: newsbar
            visible: libraryView.newsBottom
            anchors { left: parent.left; right: parent.right; top: heroBox.bottom; leftMargin: libraryView.pad; rightMargin: libraryView.pad; topMargin: 12 }
            height: 34
            clip: true
            PixelBox { anchors.fill: parent; tone: "card"; px: 4 }
            Row {
                anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                spacing: 22
                T { text: "Novidades"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideNone }
                Repeater {
                    model: libraryView.newsItems
                    delegate: Row {
                        required property var modelData
                        spacing: 6
                        Tag { visible: !!modelData.tag; text: modelData.tag; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer; anchors.verticalCenter: parent.verticalCenter }
                        T { text: modelData.text; font.pixelSize: 12; elide: Text.ElideNone; color: modelData.tag ? Theme.c.onSurface : Theme.c.onSurfaceVariant }
                    }
                }
            }
        }
        Item {
            id: newsCorner
            visible: Prefs.newsPosition === "corner"
            z: 2
            anchors { right: parent.right; top: parent.top; rightMargin: 24; topMargin: 20 }
            width: 250
            height: newsCol.implicitHeight + 28
            PixelBox { anchors.fill: parent; tone: "card"; px: 5 }
            Column {
                id: newsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                spacing: 9
                T { text: "Novidades"; font.pixelSize: 12; font.weight: Font.DemiBold }
                Repeater {
                    model: libraryView.newsItems
                    delegate: Column {
                        required property var modelData
                        width: newsCol.width
                        spacing: 4
                        Tag { visible: !!modelData.tag; text: modelData.tag; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer }
                        T { width: parent.width; text: modelData.text; font.pixelSize: 12; wrapMode: Text.WordWrap; elide: Text.ElideNone; color: modelData.tag ? Theme.c.onSurface : Theme.c.onSurfaceVariant }
                    }
                }
            }
        }

        // ------------------------------------------------------------ minhas instâncias (cartões, uma "página" por vez)
        Item {
            id: shelfBox
            anchors { left: parent.left; right: parent.right; top: heroBox.bottom; bottom: parent.bottom; leftMargin: libraryView.pad; rightMargin: libraryView.pad; topMargin: 8 + libraryView.newsH }
            clip: true
            readonly property int perPage: Math.max(1, Math.floor((width + libraryView.gap) / (270 + libraryView.gap)))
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
                text: Library.count + (Library.count === 1 ? " instância" : " instâncias")
                font.pixelSize: 15
                color: Theme.c.onSurfaceVariant
            }
            Item {
                id: shelf
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 40 }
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
                            active: tile.slot >= 0 && tile.slot < shelfBox.perPage   // só carrega a arte dos cartões da página
                            sourceComponent: tileFace
                        }
                        Component {
                            id: tileFace
                            Item {
                                PixelBox { anchors.fill: parent; tone: tile.selected ? "primary" : "card"; px: 5; hot: tileMa.containsMouse && !tile.selected }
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
                                Rectangle { x: 5; y: 5 + libraryView.coverH; width: parent.width - 10; height: 3; color: tile.selected ? Theme.c.primary : "#2B2B2B" }
                                Column {
                                    anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16 + 48 + 8; top: tileCover.bottom; topMargin: 14 }
                                    spacing: 2
                                    T { width: parent.width; text: tile.displayName; font.pixelSize: 20; font.weight: Font.DemiBold }
                                    T { width: parent.width; text: tile.loader + "  ·  " + tile.mcVersion; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
                                }
                                PixelIcon {
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter; verticalCenterOffset: (libraryView.coverH + 4) / 2 }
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

    // ------------------------------------------------------------ página da instância
    InstancePage {
        id: instPage
        objectName: "instPage"
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.pageOpen ? 1 : 0
        enabled: win.pageOpen
        transform: Translate { y: win.pageOpen ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: 220 } }
        info: win.sel
        pal: win.heroPal
        onBack: win.closePage()
        onToast: (m) => toast.show(m)
    }

    // ------------------------------------------------------------ [descobrir] tela Descobrir (modpacks)
    DiscoverPage {
        id: discover
        objectName: "discover"
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.discoverOpen ? 1 : 0
        enabled: win.discoverOpen
        transform: Translate { y: win.discoverOpen ? 0 : 6; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: 220 } }
        onBack: win.closeDiscover()
        onGoTab: (i) => win.goTab(i)
        onOpenInstance: (id) => { Launcher.selectedId = id; win.closeDiscover(); }
        onToast: (m) => toast.show(m)
    }

    // instalações de modpack em andamento (aparece em qualquer tela)
    InstallsCard {
        // fica em cima do cartão de tarefas quando os dois aparecem juntos
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 14 + (taskCard.visible ? taskCard.height + 10 : 0) }
        z: 15
        hidden: win.discoverOpen && discover.project !== null
        onOpenInstance: (id) => { Launcher.selectedId = id; win.closeDiscover(); win.pageOpen = false; }
    }

    // ------------------------------------------------------------ telas inteiras (contas, nova instância, configurações)
    SkinsPage {
        id: skinsPage
        objectName: "skinsPage"
        anchors.fill: parent
        visible: win.screen === "skins"
        onBack: win.closeScreen()
        onToast: (m) => toast.show(m)
    }
    AccountsPage {
        id: accountsPage
        objectName: "accountsPage"
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.screen === "accounts" ? 1 : 0
        enabled: win.screen === "accounts"
        Behavior on opacity { NumberAnimation { duration: 200 } }
        onBack: win.closeScreen()
        onToast: (m) => toast.show(m)
    }
    NewInstancePage {
        id: newPage
        objectName: "newPage"
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.screen === "new" ? 1 : 0
        enabled: win.screen === "new"
        Behavior on opacity { NumberAnimation { duration: 200 } }
        onBack: win.closeScreen()
        onToast: (m) => toast.show(m)
    }
    PrefsPage {
        id: prefsPage
        objectName: "prefsPage"
        onGoTab: (i) => win.goTab(i)
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.screen === "prefs" ? 1 : 0
        enabled: win.screen === "prefs"
        Behavior on opacity { NumberAnimation { duration: 200 } }
        onBack: win.closeScreen()
        onToast: (m) => toast.show(m)
    }

    // ações do menu "⋯" (renomear, ícone, capa, grupo, copiar, exportar, apagar)
    InstanceMenu {
        id: instMenu
        objectName: "instMenu"
        anchors.fill: parent
        onToast: (m) => toast.show(m)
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
    Rectangle {
        id: toast
        z: 20
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 20 }
        width: toastText.implicitWidth + 28
        height: 36
        radius: 10
        color: Theme.c.surfaceContainerHighest
        border.color: Theme.c.outlineVariant
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        T { id: toastText; anchors.centerIn: parent; font.pixelSize: 12 }
        Timer { id: toastTimer; interval: 3500; onTriggered: toast.opacity = 0 }
        function show(msg) { toastText.text = msg; opacity = 1; toastTimer.restart(); }
    }
    }
}
