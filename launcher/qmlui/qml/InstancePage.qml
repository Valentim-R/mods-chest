// Página da instância (Opção C v2): cabeçalho com arte, números, abas Mods/Shaders/Resource packs/Mundos/Prints/Configurações.
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: page
    property var info: ({})              // dados da instância (Library.get)
    property var pal: [Theme.c.primaryContainer, Theme.c.primary]
    property string tabId: "mods"
    property int viewing: -1             // print aberto em tela cheia (-1 = nenhum)
    property bool downloading: false     // [descobrir] tela "Baixar mods" aberta
    function openDownload(kind) {
        downloading = true
        if (download) download.start(kind)
    }
    property alias instData: inst
    readonly property var download: downloadLoader.item
    readonly property bool keepAlive: settingsLoader.retain || downloadLoader.busy
    signal back()
    signal toast(string msg)

    InstanceData {
        id: inst
        instanceId: page.info.instanceId || ""
        active: page.visible
        onMessage: (text) => page.toast(text)
    }

    property InstanceExtras extras

    component TabLoader: Loader {
        anchors.fill: parent
        property bool retain: false
        active: visible || retain
        focus: visible
    }

    readonly property var tabs: [
        { id: "mods", label: "Mods", n: inst.mods.total },
        { id: "shaders", label: "Shaders", n: inst.shaders.total },
        { id: "resourcepacks", label: "Recursos", n: inst.resourcePacks.total },
        { id: "worlds", label: "Mundos", n: inst.worlds.count },
        { id: "datapacks", label: "Data packs", n: inst.dataPacks.total },
        { id: "servers", label: "Servidores", n: inst.servers.count },
        { id: "shots", label: "Capturas", n: inst.screenshots.count },
        { id: "log", label: "Console", n: -1 },
        { id: "settings", label: page.width < 1200 ? "Ajustes" : "Configurações", n: -1 }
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
    readonly property bool compact: width < 870 || height < 710
    Row {
        id: nav
        x: 24; y: page.compact ? 8 : 15; height: 46; spacing: 14
        Btn { text: "Instâncias"; icon: "voltar"; height: 46; onClicked: page.back() }
        T { anchors.verticalCenter: parent.verticalCenter; text: "/"; color: Theme.c.onSurfaceVariant; font.pixelSize: 16 }
        T { anchors.verticalCenter: parent.verticalCenter; width: page.width - 218; text: page.info.displayName || ""; font.pixelSize: 16 }
    }

    // [descobrir] baixar mods/shaders/packs (por cima da página)
    Loader {
        id: downloadLoader
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 26 + 16 }
        visible: opacity > 0
        opacity: page.downloading ? 1 : 0
        readonly property bool busy: !!item?.queue.count || !!item?.queue.stage || !!item?.pendingAdd
        active: page.downloading || visible || busy
        enabled: page.downloading
        focus: enabled
        Behavior on opacity { NumberAnimation { duration: 180 } }
        sourceComponent: ModDownload {
            objectName: "modDownload"
            idata: inst
            instanceId: page.info.instanceId || ""
            instName: page.info.displayName || ""
            onClose: { page.downloading = false; page.forceActiveFocus(); }
            onToast: (m) => page.toast(m)
        }
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 26 + 16 }
        visible: opacity > 0
        opacity: page.downloading ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Item {
            id: head
            width: parent.width; height: page.compact ? 80 : 112
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - 8; width: page.compact ? 82 : 148
                color: Theme.c.surfaceContainer
                Cover {
                    anchors.fill: parent; anchors.margins: 3
                    art: page.info.coverArt || ""; iconKey: page.info.iconKey || ""
                    radius: 0; iconSize: 54
                    from: page.pal[0]; to: page.pal[1]
                }
            }
            Column {
                x: page.compact ? 96 : 170
                width: tools.x - x - 12; anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                T { width: parent.width; text: page.info.displayName || ""; font.pixelSize: page.compact ? 23 : 34; font.weight: Font.DemiBold }
                T {
                    width: parent.width; color: Theme.c.onSurfaceVariant; font.pixelSize: page.compact ? 14 : 16
                    text: ["Minecraft " + (page.info.mcVersion || ""), page.info.loader, page.info.loaderVersion].filter(Boolean).join("  ·  ")
                }
            }
            Row {
                id: tools
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { height: play.height; width: page.compact ? 46 : 54; icon: "pasta"; big: true; Accessible.name: "Abrir pasta"; onClicked: inst.openFolder("root") }
                Btn { height: play.height; width: page.compact ? 46 : 54; icon: "mais"; big: true; Accessible.name: "Opções avançadas"; onClicked: inst.openOldPage("") }
                Btn {
                    id: play
                    width: page.compact ? 130 : 174; height: page.compact ? 50 : 58
                    primary: true; big: true; danger: !!page.info.running
                    text: page.info.running ? "Parar" : "Jogar"; icon: page.info.running ? "parar" : "jogar"
                    onClicked: page.info.running ? Launcher.stop(page.info.instanceId) : Launcher.play(page.info.instanceId)
                }
            }
        }
        Row {
            id: stats
            y: head.height + 8
            width: parent.width; height: page.compact ? 0 : 54; visible: !page.compact; spacing: 8
            Repeater {
                model: [
                    ["Tempo jogado", page.info.played || "nada ainda"],
                    ["Último acesso", page.info.lastLaunch > 0 ? page.info.lastPlayed : "nunca"],
                    ["Mods ativos", inst.mods.enabledCount + " de " + inst.mods.total],
                    ["Shader", inst.shadersOn && inst.activeShader ? inst.activeShader : "Desligado"]
                ]
                PixelBox {
                    required property var modelData
                    width: (stats.width - 24) / 4; height: 54; px: 3
                    Column {
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        width: parent.width - 28
                        T { text: modelData[0]; font.pixelSize: 13; color: Theme.c.onSurfaceVariant }
                        T { width: parent.width; text: modelData[1]; font.pixelSize: 15; font.weight: Font.DemiBold }
                    }
                }
            }
        }
        Segmented {
            id: tabBar
            anchors { left: parent.left; right: parent.right; top: stats.bottom; topMargin: page.compact ? 4 : 16 }
            navigation: true
            options: page.tabs.map(t => t.label)
            current: page.tabs.findIndex(t => t.id === page.tabId)
            onPicked: i => page.tabId = page.tabs[i].id
        }

        // ------------------------------------------------------------ conteúdo
        Item {
            id: content
            anchors { left: parent.left; right: parent.right; top: tabBar.bottom; topMargin: 12; bottom: parent.bottom }

            TabLoader {
                visible: page.tabId === "mods"
                sourceComponent: ResourceTab {
                    list: inst.mods
                    kind: "mods"
                    noun: "mod"; nounPlural: "mods"
                    emptyHint: "Use \"+ Baixar mods\" ou jogue arquivos .jar na pasta."
                    onOpenFolder: inst.openFolder("mods")
                    idata: inst
                    onDownload: page.openDownload("mod")
                    onCheckUpdates: inst.checkModUpdates()
                }
            }
            TabLoader {
                visible: page.tabId === "shaders"
                sourceComponent: ResourceTab {
                    list: inst.shaders
                    kind: "shaders"
                    noun: "shader"; nounPlural: "shaders"
                    showIcons: false
                    emptyHint: "Shaders precisam de Iris/Oculus nos mods."
                    onOpenFolder: inst.openFolder("shaders")
                    onDownload: page.openDownload("shader")
                }
            }
            TabLoader {
                visible: page.tabId === "resourcepacks"
                sourceComponent: ResourceTab {
                    list: inst.resourcePacks
                    kind: "resourcepacks"
                    noun: "pack"; nounPlural: "packs"
                    emptyHint: "Jogue arquivos .zip de resource pack na pasta."
                    onOpenFolder: inst.openFolder("resourcepacks")
                    onDownload: page.openDownload("resourcepack")
                }
            }
            TabLoader {
                visible: page.tabId === "datapacks"
                sourceComponent: ResourceTab {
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
            }
            TabLoader {
                visible: page.tabId === "servers"
                sourceComponent: ServersTab {
                    idata: inst
                    onToast: (m) => page.toast(m)
                }
            }
            TabLoader {
                visible: page.tabId === "worlds"
                sourceComponent: WorldsTab {
                    idata: inst
                    onOpenDataPacks: page.tabId = "datapacks"
                    onToast: (m) => page.toast(m)
                }
            }
            TabLoader {
                visible: page.tabId === "shots"
                sourceComponent: ShotsTab {
                    idata: inst
                    onView: (i) => page.viewing = i
                }
            }
            TabLoader {
                visible: page.tabId === "log"
                sourceComponent: LogTab {
                    extras: page.extras
                    onToast: (m) => page.toast(m)
                }
            }
            TabLoader {
                id: settingsLoader
                visible: page.tabId === "settings"
                retain: !!item?.dirty
                sourceComponent: SettingsTab {
                    idata: inst
                    onToast: (m) => page.toast(m)
                }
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
                source: viewer.visible ? viewer.item.url || "" : ""
                cache: false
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
            height: 46
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { width: 48; tone: "support"; icon: "voltar"; enabledLook: page.viewing > 0; onClicked: page.viewing-- }
                Btn { width: 48; tone: "support"; icon: "avancar"; enabledLook: page.viewing < inst.screenshots.count - 1; onClicked: page.viewing++ }
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, viewBar.width - viewerActions.width - 128)
                    text: (page.viewing + 1) + " de " + inst.screenshots.count + "  ·  " + (viewer.item.date || "") + "  ·  " + (big.implicitWidth > 0 ? big.implicitWidth + " x " + big.implicitHeight : "")
                    color: Theme.c.onSurfaceVariant
                    font.pixelSize: 12
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                id: viewerActions
                Btn { text: viewBar.width < 750 ? "Abrir" : "Abrir no visualizador"; onClicked: inst.openFile(viewer.item.path) }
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
