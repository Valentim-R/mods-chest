// Página da instância (Opção C v2): cabeçalho com arte, números, abas Mods/Shaders/Resource packs/Mundos/Prints/Configurações.
import QtQuick
import QtQuick.Effects
import QtQuick.Window
import PrismFork

FocusScope {
    id: page
    property var info: ({})              // dados da instância (Library.get)
    property var pal: [Theme.c.primaryContainer, Theme.c.primary]
    property string tabId: "mods"
    property int viewing: -1             // print aberto em tela cheia (-1 = nenhum)
    property bool downloading: false     // [descobrir] tela "Baixar mods" aberta
    function openDownload(kind) { downloading = true; dl.start(kind); }
    property alias instData: inst
    property alias download: dl
    signal back()
    signal toast(string msg)

    readonly property color bgc: Theme.c.background
    function bga(a) { return Qt.rgba(bgc.r, bgc.g, bgc.b, a) }

    InstanceData {
        id: inst
        instanceId: page.info.instanceId || ""
        active: page.visible
        onMessage: (text) => page.toast(text)
    }

    InstanceExtras { id: extras; instanceId: page.info.instanceId || "" }

    readonly property var tabs: [
        { id: "mods", label: "Mods", n: inst.mods.total },
        { id: "shaders", label: "Shaders", n: inst.shaders.total },
        { id: "resourcepacks", label: "Resource packs", n: inst.resourcePacks.total },
        { id: "worlds", label: "Mundos", n: inst.worlds.count },
        { id: "datapacks", label: "Data packs", n: inst.dataPacks.total },
        { id: "servers", label: "Servidores", n: inst.servers.count },
        { id: "shots", label: "Prints", n: inst.screenshots.count },
        { id: "log", label: "Log", n: -1 },
        { id: "notes", label: "Notas", n: -1 },
        { id: "settings", label: "Configurações", n: -1 }
    ]

    Keys.onEscapePressed: {
        if (viewing >= 0) viewing = -1;
        else if (downloading) downloading = false;
        else page.back();
    }
    readonly property string curId: info.instanceId || ""
    onCurIdChanged: downloading = false
    onVisibleChanged: if (visible) { forceActiveFocus(); inst.refreshGameState(); }

    // ------------------------------------------------------------ topo
    Row {
        id: nav
        anchors { left: parent.left; top: parent.top; leftMargin: 24; topMargin: 14 }
        spacing: 20
        height: 40
        T {
            anchors.verticalCenter: parent.verticalCenter
            text: Launcher.appName.toUpperCase()
            color: Theme.c.primary
            font.weight: Font.ExtraBold
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.back() }
        }
        Item {
            width: backText.implicitWidth
            height: 40
            T {
                id: backText
                anchors.verticalCenter: parent.verticalCenter
                text: "← Biblioteca"
                color: backMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
            }
            MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.back() }
        }
        Item {
            width: Math.min(curText.implicitWidth, 520)
            height: 40
            T { id: curText; width: parent.width; anchors.verticalCenter: parent.verticalCenter; text: page.info.displayName || "" }
            Rectangle { anchors { left: curText.left; right: curText.right; top: curText.bottom; topMargin: 3 } height: 2; color: Theme.c.primary }
        }
    }

    // [descobrir] baixar mods/shaders/packs (por cima da página)
    ModDownload {
        id: dl
        objectName: "modDownload"
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 26 + 16 }
        visible: opacity > 0
        opacity: page.downloading ? 1 : 0
        enabled: page.downloading
        Behavior on opacity { NumberAnimation { duration: 180 } }
        idata: inst
        instanceId: page.info.instanceId || ""
        instName: page.info.displayName || ""
        onClose: { page.downloading = false; page.forceActiveFocus(); }
        onToast: (m) => page.toast(m)
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 26 + 16 }
        visible: opacity > 0
        opacity: page.downloading ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        // ------------------------------------------------------------ cabeçalho
        Item {
            id: head
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 168

            Item {
                id: headBg
                anchors.fill: parent
                // cantos arredondados (no renderizador por software fica reto, igual às capas)
                layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: headMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
                SmoothGradient {
                    anchors.fill: parent
                    visible: headImg.status !== Image.Ready
                    horizontal: true
                    stops: [
                        [0.0, Qt.tint(page.bgc, Qt.rgba(page.pal[0].r, page.pal[0].g, page.pal[0].b, 0.85))],
                        [1.0, Qt.tint(Theme.c.surfaceContainer, Qt.rgba(page.pal[1].r, page.pal[1].g, page.pal[1].b, 0.18))]
                    ]
                }
                Image {
                    id: headImg
                    anchors.fill: parent
                    source: page.info.heroArt || ""
                    fillMode: Image.PreserveAspectCrop
                    verticalAlignment: Image.AlignVCenter
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    visible: status === Image.Ready
                }
                // escurecimento liso só embaixo, atrás do nome (sem véu na imagem toda)
                SmoothGradient {
                    visible: headImg.status === Image.Ready
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height * 0.78
                    stops: [[0.0, page.bga(0.0)], [0.45, page.bga(0.55)], [1.0, page.bga(0.92)]]
                }
            }
            Item {
                id: headMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; radius: 14; color: "black" }
            }

            Cover {
                id: headCover
                anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 18 }
                width: 112; height: 112
                radius: 10
                iconKey: page.info.iconKey || ""
                art: page.info.coverArt || ""
                iconSize: 64
                from: page.pal[0]
                to: page.pal[1]
            }
            Column {
                anchors { left: headCover.right; leftMargin: 18; right: headBtns.left; rightMargin: 18; bottom: headCover.bottom }
                spacing: 6
                Row {
                    spacing: 6
                    Tag {
                        visible: !!page.info.running
                        text: "jogando agora"
                        live: true
                        color: Theme.c.successContainer
                        fg: Theme.c.success
                    }
                    Tag {
                        visible: !!page.info.crashed
                        text: "fechou com erro da última vez"
                        color: Theme.c.errorContainer
                        fg: Theme.c.error
                    }
                    Tag { visible: !!page.info.group; text: "Grupo: " + (page.info.group || "") }
                }
                T {
                    width: parent.width
                    text: page.info.displayName || ""
                    font.pixelSize: 28
                    font.bold: true
                }
                T {
                    width: parent.width
                    color: Theme.c.onSurfaceVariant
                    text: {
                        var d = page.info;
                        if (!d.instanceId) return "";
                        var p = [];
                        if (d.mcVersion) p.push("Minecraft " + d.mcVersion);
                        p.push(d.loaderVersion ? d.loader + " " + d.loaderVersion : d.loader);
                        return p.join("  ·  ");
                    }
                }
            }
            Row {
                id: headBtns
                anchors { right: parent.right; rightMargin: 18; bottom: headCover.bottom }
                spacing: 8
                Btn { anchors.verticalCenter: parent.verticalCenter; text: "Pasta"; onClicked: inst.openFolder("root") }
                Btn { anchors.verticalCenter: parent.verticalCenter; text: "Tela antiga"; onClicked: inst.openOldPage("") }
                Btn {
                    primary: true
                    big: true
                    text: page.info.running ? "■ Parar" : "▶ Jogar"
                    onClicked: page.info.running ? Launcher.stop(page.info.instanceId) : Launcher.play(page.info.instanceId)
                }
            }
        }

        // ------------------------------------------------------------ números
        Row {
            id: stats
            anchors { left: parent.left; right: parent.right; top: head.bottom; topMargin: 12 }
            spacing: 10
            readonly property real cardW: (width - spacing * 3) / 4
            Repeater {
                model: [
                    { k: "Tempo jogado", v: page.info.played || "nada ainda" },
                    { k: "Último acesso", v: page.info.lastLaunch > 0 ? page.info.lastPlayed : "nunca" },
                    { k: "Mods ligados", v: inst.mods.total > 0 ? inst.mods.enabledCount + " de " + inst.mods.total : "nenhum" },
                    { k: "Shader no jogo", v: inst.shadersOn && inst.activeShader ? inst.activeShader.replace(/\.zip$/i, "") : "desligado" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: stats.cardW
                    height: 58
                    radius: 12
                    color: Theme.c.surfaceContainer
                    Column {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
                        spacing: 3
                        T { text: modelData.k; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
                        T { width: parent.width; text: modelData.v; font.pixelSize: 16; font.bold: true }
                    }
                }
            }
        }

        // ------------------------------------------------------------ abas
        Item {
            id: tabBar
            anchors { left: parent.left; right: parent.right; top: stats.bottom; topMargin: 14 }
            height: 36
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.c.outlineVariant }
            Row {
                spacing: 6
                Repeater {
                    model: page.tabs
                    delegate: Item {
                        required property var modelData
                        readonly property bool on: page.tabId === modelData.id
                        width: tabLabel.implicitWidth + 28
                        height: 36
                        Row {
                            id: tabLabel
                            anchors.centerIn: parent
                            spacing: 7
                            T {
                                text: modelData.label
                                color: parent.parent.on ? Theme.c.primary : (tabMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant)
                            }
                            T {
                                visible: modelData.n > 0
                                text: modelData.n
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.c.outline
                            }
                        }
                        Rectangle {
                            visible: parent.on
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 2
                            color: Theme.c.primary
                        }
                        MouseArea { id: tabMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.tabId = modelData.id }
                    }
                }
            }
        }

        // ------------------------------------------------------------ conteúdo
        Item {
            id: content
            anchors { left: parent.left; right: parent.right; top: tabBar.bottom; topMargin: 12; bottom: parent.bottom }

            ResourceTab {
                anchors.fill: parent
                visible: page.tabId === "mods"
                list: inst.mods
                kind: "mods"
                noun: "mod"; nounPlural: "mods"
                emptyHint: "Use \"+ Baixar mods\" ou jogue arquivos .jar na pasta."
                onOpenFolder: inst.openFolder("mods")
                idata: inst
                onDownload: page.openDownload("mod")
                onCheckUpdates: inst.checkModUpdates()
            }
            ResourceTab {
                anchors.fill: parent
                visible: page.tabId === "shaders"
                list: inst.shaders
                kind: "shaders"
                noun: "shader"; nounPlural: "shaders"
                showIcons: false
                emptyHint: "Shaders precisam de Iris/Oculus nos mods."
                onOpenFolder: inst.openFolder("shaders")
                onDownload: page.openDownload("shader")
            }
            ResourceTab {
                anchors.fill: parent
                visible: page.tabId === "resourcepacks"
                list: inst.resourcePacks
                kind: "resourcepacks"
                noun: "pack"; nounPlural: "packs"
                emptyHint: "Jogue arquivos .zip de resource pack na pasta."
                onOpenFolder: inst.openFolder("resourcepacks")
                onDownload: page.openDownload("resourcepack")
            }
            ResourceTab {
                anchors.fill: parent
                visible: page.tabId === "datapacks"
                list: inst.dataPacks
                kind: "datapacks"
                noun: "data pack"; nounPlural: "data packs"
                emptyHint: inst.dataPackTargets.length === 0 ? "Data packs ficam dentro de um mundo: crie um mundo no jogo primeiro."
                                                             : "Use \"+ Baixar data packs\" ou jogue arquivos .zip na pasta."
                targets: inst.dataPackTargets
                target: inst.dataPackTarget
                onPickTarget: (i) => inst.dataPackTarget = i
                onOpenFolder: inst.openFolder("datapacks")
                onDownload: page.openDownload("datapack")
            }
            ServersTab {
                anchors.fill: parent
                visible: page.tabId === "servers"
                idata: inst
                onToast: (m) => page.toast(m)
            }
            WorldsTab {
                anchors.fill: parent
                visible: page.tabId === "worlds"
                idata: inst
                onOpenDataPacks: page.tabId = "datapacks"
                onToast: (m) => page.toast(m)
            }
            ShotsTab {
                anchors.fill: parent
                visible: page.tabId === "shots"
                idata: inst
                onView: (i) => page.viewing = i
            }
            LogTab {
                anchors.fill: parent
                visible: page.tabId === "log"
                extras: extras
                onToast: (m) => page.toast(m)
            }
            NotesTab {
                anchors.fill: parent
                visible: page.tabId === "notes"
                extras: extras
                onToast: (m) => page.toast(m)
            }
            SettingsTab {
                anchors.fill: parent
                visible: page.tabId === "settings"
                idata: inst
                onToast: (m) => page.toast(m)
            }
        }
    }

    // ------------------------------------------------------------ print em tamanho grande
    Rectangle {
        id: viewer
        anchors.fill: parent
        visible: page.viewing >= 0
        color: Theme.c.background          // fundo sólido, nada transparente por cima
        z: 30
        property var item: ({})
        function sync() { item = page.viewing >= 0 ? inst.screenshots.get(page.viewing) : ({}); }
        Connections { target: page; function onViewingChanged() { viewer.sync() } }
        MouseArea { anchors.fill: parent; onClicked: page.viewing = -1 }

        Item {
            id: stage
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: viewBar.top; margins: 24 }
            Image {
                id: big
                anchors.centerIn: parent
                source: viewer.item.url || ""
                asynchronous: true
                smooth: true
                mipmap: true
                fillMode: Image.PreserveAspectFit
                // nunca amplia: no máximo o tamanho original
                readonly property real f: implicitWidth > 0 ? Math.min(1 / Screen.devicePixelRatio, stage.width / implicitWidth, stage.height / implicitHeight) : 0
                width: implicitWidth * f
                height: implicitHeight * f
            }
            MouseArea { anchors.fill: big }   // clicar na imagem não fecha
            T { anchors.centerIn: parent; visible: big.status === Image.Loading; text: "abrindo..."; color: Theme.c.onSurfaceVariant }
        }
        Item {
            id: viewBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24 }
            height: 34
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { text: "←"; enabledLook: page.viewing > 0; onClicked: page.viewing-- }
                Btn { text: "→"; enabledLook: page.viewing < inst.screenshots.count - 1; onClicked: page.viewing++ }
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (page.viewing + 1) + " de " + inst.screenshots.count + "  ·  " + (viewer.item.date || "") + "  ·  " + (big.implicitWidth > 0 ? big.implicitWidth + " x " + big.implicitHeight : "")
                    color: Theme.c.onSurfaceVariant
                    font.pixelSize: 12
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { text: "Abrir no visualizador"; onClicked: inst.openFile(viewer.item.path) }
                Btn { text: "Abrir pasta"; onClicked: inst.openFolder("screenshots") }
                Btn { primary: true; text: "Fechar (Esc)"; onClicked: page.viewing = -1 }
            }
        }
        Keys.onLeftPressed: if (page.viewing > 0) page.viewing--
        Keys.onRightPressed: if (page.viewing < inst.screenshots.count - 1) page.viewing++
        onVisibleChanged: if (visible) forceActiveFocus(); else page.forceActiveFocus()
        Keys.onEscapePressed: page.viewing = -1
    }
}
