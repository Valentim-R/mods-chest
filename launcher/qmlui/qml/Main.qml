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
    property string screen: ""            // tela inteira aberta por cima: "accounts", "new", "prefs" ("" = biblioteca)
    function openScreen(name) {
        menuOpen = false;
        pageOpen = false;
        screen = name;
        if (name === "new") newPage.reset();
    }
    readonly property bool discoverOpen: screen === "discover"   // [descobrir] tela Descobrir aberta
    function openDiscover() { openScreen("discover"); discover.forceActiveFocus(); }
    function closeDiscover() { closeScreen(); }
    function closeScreen() {
        screen = "";
        shelf.forceActiveFocus();
    }
    // tamanho das capas (Configurações > Aparência)
    readonly property int coverW: Prefs.coverSize === "small" ? 132 : Prefs.coverSize === "large" ? 200 : 168
    readonly property int coverH: Prefs.coverSize === "small" ? 170 : Prefs.coverSize === "large" ? 256 : 215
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
        if (shelf.currentIndex !== r) shelf.currentIndex = r;
        shelf.positionViewAtIndex(r, ListView.Contain);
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
    Component.onCompleted: { refresh(); ready = true; }

    readonly property var heroPal: sel.name && Prefs.heroTint ? paletteFor(sel.name) : palettes[0]

    // ------------------------------------------------------------ fundo do destaque
    // Fundo: degradê liso (com dither) nas cores do Caelestia.
    // Com arte do modpack: a imagem fica no tamanho real (no máximo 1:1, sem ampliar), à direita,
    // e só as bordas se misturam com o fundo (esquerda, embaixo e um pouco no topo).
    readonly property color bgc: Theme.c.background
    function bga(a) { return Qt.rgba(bgc.r, bgc.g, bgc.b, a) }

    // ------------------------------------------------------------ tela Biblioteca
    Item {
        id: libraryView
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.pageOpen || win.screen !== "" ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Item {
            id: bg
            anchors.fill: parent

            // sem arte: degradê com a cor da instância; com arte: fundo liso (as bordas da imagem se misturam nele)
            SmoothGradient {
                anchors.fill: parent
                opacity: heroBox.opacity > 0 ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 400 } }
                stops: [
                    [0.0, Qt.tint(win.bgc, Qt.rgba(win.heroPal[0].r, win.heroPal[0].g, win.heroPal[0].b, 0.70))],
                    [0.40, Qt.tint(win.bgc, Qt.rgba(win.heroPal[0].r, win.heroPal[0].g, win.heroPal[0].b, 0.28))],
                    [0.72, win.bgc],
                    [1.0, win.bgc]
                ]
            }

            // arte do modpack ocupando o destaque inteiro, de ponta a ponta
            Item {
                id: heroBox
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.74
                opacity: heroImg.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }

                Image {
                    id: heroImg
                    anchors.fill: parent
                    source: sel.heroArt || ""
                    fillMode: Image.PreserveAspectCrop
                    verticalAlignment: Image.AlignTop
                    smooth: true
                    mipmap: true
                    asynchronous: true
                }
                // escurecimento liso só atrás do título/botões (de baixo pra cima), emendando com a prateleira
                SmoothGradient {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height * 0.62
                    stops: [[0.0, win.bga(0.0)], [0.30, win.bga(0.50)], [0.60, win.bga(0.82)], [1.0, win.bga(1.0)]]
                }
                // bem leve no topo, pela barra
                SmoothGradient {
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 130
                    stops: [[0.0, win.bga(0.62)], [1.0, win.bga(0.0)]]
                }
            }
        }

        // ------------------------------------------------------------ topo
        Row {
            id: nav
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 24; rightMargin: 24; topMargin: 14 }
            spacing: 20
            height: 40
            z: 3

            T {
                anchors.verticalCenter: parent.verticalCenter
                text: Launcher.appName.toUpperCase()
                color: Theme.c.primary
                font.bold: true
                font.weight: Font.ExtraBold
            }
            Repeater {
                model: [
                    { label: "Biblioteca", on: true },
                    { label: "Descobrir", on: false },
                    { label: "Skins", on: false },
                    { label: "Configurações", on: false }
                ]
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: navText.implicitWidth
                    height: 40
                    T {
                        id: navText
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: modelData.on || navMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                    }
                    Rectangle {
                        visible: modelData.on
                        anchors { left: navText.left; right: navText.right; top: navText.bottom; topMargin: 3 }
                        height: 2
                        color: Theme.c.primary
                    }
                    MouseArea {
                        id: navMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (index === 1) win.openDiscover();
                            else if (index === 2) win.openScreen("accounts");
                            else if (index === 3) win.openScreen("prefs");
                        }
                    }
                }
            }
        }
        // ------------------------------------------------------------ prateleira (capas grandes)
        Item {
            id: shelfBox
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; bottomMargin: 26 + 16 }
            height: 22 + win.coverH + 30 + 10
            T {
                id: shelfLab
                text: "SUAS INSTÂNCIAS  ·  clique pra escolher, duplo clique pra abrir"
                font.pixelSize: 11
                font.letterSpacing: 0.9
                color: Theme.c.onSurfaceVariant
            }
            ListView {
                id: shelf
                anchors { left: parent.left; right: parent.right; top: shelfLab.bottom; topMargin: 8; bottom: parent.bottom }
                orientation: ListView.Horizontal
                spacing: 12
                clip: false
                model: Library
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                focus: true
                keyNavigationEnabled: false
                Keys.onLeftPressed: if (win.cur > 0) win.pick(win.cur - 1)
                Keys.onRightPressed: if (win.cur < Library.count - 1) win.pick(win.cur + 1)
                Keys.onReturnPressed: if (sel.instanceId) Launcher.play(sel.instanceId)
                Keys.onEnterPressed: if (sel.instanceId) Launcher.play(sel.instanceId)

                // rodinha do mouse rola pros lados
                WheelHandler {
                    orientation: Qt.Vertical
                    onWheel: (ev) => { shelf.flick(ev.angleDelta.y * 12, 0); }
                }

                delegate: Item {
                    id: tile
                    required property int index
                    required property string instanceId
                    required property string name
                    required property string iconKey
                    required property string displayName
                    required property string coverArt
                    required property bool running
                    readonly property bool selected: index === win.cur
                    readonly property bool hot: selected || tileMa.containsMouse
                    width: win.coverW
                    height: win.coverH + 30

                    Cover {
                        id: tileCover
                        width: win.coverW; height: win.coverH
                        iconSize: Prefs.coverSize === "small" ? 72 : Prefs.coverSize === "large" ? 112 : 96
                        y: tile.hot ? -6 : 0
                        scale: tile.hot ? 1.04 : 1
                        iconKey: tile.iconKey
                        art: tile.coverArt
                        from: win.paletteFor(tile.name)[0]
                        to: win.paletteFor(tile.name)[1]
                        ring: tile.hot
                        Behavior on y { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                        Tag {
                            visible: tile.running
                            anchors { left: parent.left; top: parent.top; margins: 8 }
                            text: "jogando"
                            live: true
                            color: Theme.c.successContainer
                            fg: Theme.c.success
                        }
                    }
                    T {
                        anchors { left: parent.left; right: parent.right; top: tileCover.bottom; topMargin: 6 + (tile.hot ? 6 : 0) }
                        text: tile.displayName
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: tileMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { shelf.currentIndex = tile.index; win.pick(tile.index); shelf.forceActiveFocus(); }
                        onDoubleClicked: win.openPage(tile.instanceId)
                    }
                    // botão "Jogar" que aparece por cima da capa
                    Rectangle {
                        anchors { horizontalCenter: tileCover.horizontalCenter; bottom: tileCover.bottom; bottomMargin: 12 }
                        width: hoverPlay.implicitWidth + 20
                        height: 24
                        radius: 6
                        color: hoverMa.containsMouse ? Theme.c.onPrimaryContainer : Theme.c.primary
                        opacity: tileMa.containsMouse || hoverMa.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        T { id: hoverPlay; anchors.centerIn: parent; text: tile.running ? "■ Parar" : "▶ Jogar"; font.pixelSize: 11; font.bold: true; color: Theme.c.onPrimary }
                        MouseArea {
                            id: hoverMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tile.running ? Launcher.stop(tile.instanceId) : Launcher.play(tile.instanceId)
                        }
                    }
                }

                footer: Item {
                    width: win.coverW + 12
                    height: win.coverH + 30
                    Rectangle {
                        x: 12
                        width: win.coverW; height: win.coverH
                        radius: 8
                        color: newMa.containsMouse ? Theme.c.surfaceContainer : "transparent"
                        border.width: 2
                        border.color: Theme.c.outlineVariant
                        T { anchors.centerIn: parent; text: "+"; font.pixelSize: 26; color: Theme.c.onSurfaceVariant }
                    }
                    T { x: 12; y: win.coverH + 6; text: "Nova"; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
                    MouseArea {
                        id: newMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.openScreen("new")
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
        Rectangle {
            id: newsbar
            visible: Prefs.newsPosition === "bottom"
            anchors { left: parent.left; right: parent.right; bottom: shelfBox.top; leftMargin: 24; rightMargin: 24; bottomMargin: visible ? 14 : 0 }
            height: visible ? 34 : 0
            radius: 10
            clip: true
            color: Qt.rgba(Theme.c.surfaceContainer.r, Theme.c.surfaceContainer.g, Theme.c.surfaceContainer.b, 0.8)
            Row {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 22
                T { text: "Novidades"; font.pixelSize: 11; font.bold: true }
                Repeater {
                    model: libraryView.newsItems
                    delegate: Row {
                        required property var modelData
                        spacing: 6
                        Tag { visible: !!modelData.tag; text: modelData.tag; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer; anchors.verticalCenter: parent.verticalCenter }
                        T { text: modelData.text; font.pixelSize: 11; color: modelData.tag ? Theme.c.onSurface : Theme.c.onSurfaceVariant }
                    }
                }
            }
        }
        Rectangle {
            id: newsCorner
            visible: Prefs.newsPosition === "corner"
            z: 2
            anchors { right: parent.right; top: parent.top; rightMargin: 24; topMargin: 70 }
            width: 250
            height: newsCol.implicitHeight + 24
            radius: 12
            color: Qt.rgba(Theme.c.surfaceContainer.r, Theme.c.surfaceContainer.g, Theme.c.surfaceContainer.b, 0.9)
            Column {
                id: newsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 9
                T { text: "Novidades"; font.pixelSize: 11; font.bold: true }
                Repeater {
                    model: libraryView.newsItems
                    delegate: Column {
                        required property var modelData
                        width: newsCol.width
                        spacing: 4
                        Tag { visible: !!modelData.tag; text: modelData.tag; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer }
                        T { width: parent.width; text: modelData.text; font.pixelSize: 11; wrapMode: Text.WordWrap; elide: Text.ElideNone; color: modelData.tag ? Theme.c.onSurface : Theme.c.onSurfaceVariant }
                    }
                }
            }
        }

        // ------------------------------------------------------------ destaque (instância selecionada)
        Column {
            id: hero
            anchors { left: parent.left; right: parent.right; bottom: newsbar.top; leftMargin: 30; rightMargin: 30; bottomMargin: 18 }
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
                Tag {
                    visible: !!sel.group
                    text: "Grupo: " + (sel.group || "")
                }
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
                font.pixelSize: 38
                font.bold: true
            }
            T {
                width: parent.width
                text: sel.instanceId ? metaLine(sel) : "Crie a primeira no botão \"+ Nova\" lá embaixo."
                color: Theme.c.onSurfaceVariant
            }
            Row {
                spacing: 8
                topPadding: 2
                Btn {
                    primary: true
                    big: true
                    text: sel.running ? "■ Parar" : "▶ Jogar"
                    enabledLook: !!sel.instanceId
                    onClicked: sel.running ? Launcher.stop(sel.instanceId) : Launcher.play(sel.instanceId)
                }
                Btn {
                    big: true
                    text: "Abrir página"
                    enabledLook: !!sel.instanceId
                    onClicked: win.openPage(sel.instanceId)
                }
                Btn {
                    id: moreBtn
                    big: true
                    text: "⋯"
                    onClicked: win.menuOpen = !win.menuOpen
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
        Rectangle {
            id: menu
            visible: win.menuOpen
            z: 10
            // ao lado do botão "⋯", subindo a partir da linha dos botões, sem sair da janela
            x: hero.x + moreBtn.parent.x + moreBtn.x + moreBtn.width + 8
            y: Math.max(14, hero.y + moreBtn.parent.y + moreBtn.y + moreBtn.height - height)
            width: 260
            height: menuCol.implicitHeight + 12
            radius: 10
            color: Theme.c.surfaceContainerHigh
            border.color: Theme.c.outlineVariant
            Column {
                id: menuCol
                anchors { fill: parent; margins: 6 }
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
                        height: 32
                        radius: 6
                        visible: (!modelData.need || !!sel.instanceId) && (modelData.act !== "undo" || Actions.canUndoDelete)
                        color: itemMa.containsMouse ? Theme.c.surfaceContainerHighest : "transparent"
                        T { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } text: modelData.label; font.pixelSize: 12; color: modelData.danger ? Theme.c.error : Theme.c.onSurface }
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

    // conta
    Rectangle {
        id: acct
        visible: !(win.pageOpen && instPage.viewing >= 0) && win.screen !== "accounts"
        z: 3
        anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 14 }
        height: 44
        width: acctRow.implicitWidth + 16
        radius: 8
        color: acctMa.containsMouse ? Theme.c.surfaceContainer : "transparent"
        Row {
            id: acctRow
            anchors.centerIn: parent
            spacing: 9
            Rectangle {
                width: 32; height: 32; radius: 7
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.c.tertiary }
                    GradientStop { position: 1; color: Theme.c.primary }
                }
                opacity: Launcher.accountName ? 1 : 0.35
                Pixel {
                    anchors.fill: parent
                    // rosto da skin da conta padrão (pixel art nítida); sem skin fica o degradê
                    source: {
                        Accounts.revision;
                        var i = Accounts.indexOfId(Accounts.defaultId);
                        return i >= 0 && Accounts.get(i).kind === "msa" ? Accounts.get(i).face : "";
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                T { text: Launcher.accountName || "Entrar"; font.bold: true }
                T { text: Launcher.accountKind; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
            }
        }
        MouseArea { id: acctMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.openScreen("accounts") }
    }

    // ------------------------------------------------------------ barra de status
    Rectangle {
        id: statusBar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 26
        color: Theme.c.surfaceContainerLow
        Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: Theme.c.outlineVariant }
        T {
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            font.pixelSize: 11
            color: Theme.c.onSurfaceVariant
            text: sel.running ? "Jogando " + sel.displayName
                 : Library.count + (Library.count === 1 ? " instância" : " instâncias")
                   + (Theme.fromCaelestia ? "  ·  cores do Caelestia" : "")
        }
        T {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            font.pixelSize: 11
            color: Theme.c.onSurfaceVariant
            text: Launcher.totalPlayed ? "Total jogado: " + Launcher.totalPlayed : ""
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
        onGoTab: (i) => { if (i === 0) win.closeDiscover(); else if (i === 2) win.openScreen("accounts"); else if (i === 3) win.openScreen("prefs"); }
        onOpenInstance: (id) => { Launcher.selectedId = id; win.closeDiscover(); }
        onToast: (m) => toast.show(m)
    }

    // instalações de modpack em andamento (aparece em qualquer tela)
    InstallsCard {
        // fica em cima do cartão de tarefas quando os dois aparecem juntos
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 26 + 14 + (taskCard.visible ? taskCard.height + 10 : 0) }
        z: 15
        hidden: win.discoverOpen && discover.project !== null
        onOpenInstance: (id) => { Launcher.selectedId = id; win.closeDiscover(); win.pageOpen = false; }
    }

    // ------------------------------------------------------------ telas inteiras (contas, nova instância, configurações)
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

    // progresso das tarefas longas
    TaskCard {
        id: taskCard
        z: 25
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 26 + 14 }
    }

    // avisos rápidos
    Rectangle {
        id: toast
        z: 20
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 70 }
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
