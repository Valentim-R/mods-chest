// Tela "Nova instância" (Opção C v2): nome, grupo, ícone, como começar (Vanilla/Fabric/Quilt/NeoForge/Forge
// ou importar modpack), versão do Minecraft com filtro e versão do loader. Cria pelo motor do Prism.
import QtQuick
import PrismFork

FocusScope {
    id: page
    signal back()
    signal toast(string msg)
    property string mode: ""           // "" (Vanilla) | uid do loader | "import"
    property string iconKey: "default"
    property bool nameTouched: false
    property string importSource: ""

    readonly property var options: [
        { id: "", title: "Minecraft puro", sub: "Sem mods, original", pal: 2 },
        { id: "net.fabricmc.fabric-loader", title: "Fabric", sub: "Leve, mods e shaders", pal: 0 },
        { id: "org.quiltmc.quilt-loader", title: "Quilt", sub: "Parecido com o Fabric", pal: 4 },
        { id: "net.neoforged", title: "NeoForge", sub: "Modpacks novos", pal: 3 },
        { id: "net.minecraftforge", title: "Forge", sub: "Modpacks clássicos", pal: 1 },
        { id: "import", title: "Importar modpack", sub: ".zip, .mrpack ou link", pal: 5 }
    ]
    readonly property bool compact: width < 890 || height < 700
    function reset() {
        mode = ""; iconKey = "default"; nameTouched = false; importSource = "";
        nameField.text = ""; groupField.text = nd.lastGroup; nd.loader = "";
        nd.loadMc();
    }
    function suggest() {
        if (nameTouched) return;
        nameField.text = mode === "import" ? nd.packName(importSource) : nd.suggestedName();
    }
    function pickMode(id) {
        mode = id;
        if (mode !== "import") nd.loader = mode;
        suggest();
    }
    function create() {
        var err = mode === "import" ? nd.importPack(importSource, nameField.text, groupField.text, iconKey)
                                    : nd.create(nameField.text, groupField.text, iconKey);
        if (err) page.toast(err);
        else page.back();
    }

    Keys.onEscapePressed: page.back()
    onVisibleChanged: if (visible) { forceActiveFocus(); }

    property alias nd: nd
    property alias nameField: nameField
    NewInstanceData {
        id: nd
        onSelectionChanged: page.suggest()
    }

    T {
        id: nav
        x: page.Window.window?.pageInset ?? 32
        pageTitle: true
        text: "Criar instância"
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: nav.x; rightMargin: nav.x; topMargin: 22; bottomMargin: 22 }

        // ------------------------------------------------------------ nome, grupo, ícone
        Row {
            id: topRow
            width: parent.width
            spacing: 10
            Rectangle {
                id: iconBtn
                width: 52; height: 52
                radius: 0
                anchors.verticalCenter: parent.verticalCenter
                color: iconMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
                border.width: 1
                border.color: Theme.c.outlineVariant
                PackIcon { anchors.centerIn: parent; width: 36; height: 36; source: "image://instanceicon/" + page.iconKey; name: nameField.text }
                MouseArea { id: iconMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { iconPick.current = page.iconKey; iconPick.show(); } }
            }
            Field {
                id: nameField; height: 52
                width: parent.width - iconBtn.width - groupField.width - 20
                anchors.verticalCenter: parent.verticalCenter
                placeholder: "Nome da instância"
                onEdited: page.nameTouched = text.trim() !== ""
            }
            Field {
                id: groupField; height: 52
                width: 240
                anchors.verticalCenter: parent.verticalCenter
                placeholder: "Grupo (opcional)"
            }
        }
        Flow {
            id: groupChips
            anchors { right: parent.right; top: topRow.bottom; topMargin: 6 }
            width: 240
            spacing: 4
            visible: nd.groups.length > 0 && groupField.input.activeFocus
            Repeater {
                model: nd.groups
                delegate: Rectangle {
                    required property string modelData
                    width: gl.implicitWidth + 14; height: 36; radius: 0
                    color: gma.containsMouse ? Theme.c.secondaryContainer : Theme.c.surfaceContainerHigh
                    T { id: gl; anchors.centerIn: parent; text: modelData; font.pixelSize: 11 }
                    MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPressed: groupField.text = modelData }
                }
            }
        }

        // ------------------------------------------------------------ como começar
        T {
            id: howLab
            anchors { top: topRow.bottom; topMargin: 16 }
            text: "Carregador de mods"
            font.pixelSize: 17; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant
        }
        Row {
            id: opts
            anchors { left: parent.left; right: parent.right; top: howLab.bottom; topMargin: 8 }
            spacing: 12
            Repeater {
                model: page.options
                delegate: PixelBox {
                    id: opt
                    required property var modelData
                    required property int index
                    readonly property bool on: page.mode === modelData.id
                    width: (opts.width - 12 * (page.options.length - 1)) / page.options.length
                    height: page.compact ? 86 : 104
                    tone: on ? "selected" : "card"; hot: optMa.containsMouse
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        PixelIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: ["vanilla","fabric","quilt","neoforge","forge","importar"][opt.index]
                            size: page.compact ? 32 : 40
                        }
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: opt.modelData.id === "" ? "Vanilla" : opt.modelData.id === "import" ? "Importar" : opt.modelData.title
                            font.pixelSize: page.compact ? 14 : 16; font.weight: Font.DemiBold
                        }
                    }
                    PixelIcon { visible: opt.on; anchors { right: parent.right; top: parent.top; margins: 10 } size: 16; name: "confirmar-branco" }
                    MouseArea {
                        id: optMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.pickMode(opt.modelData.id)
                    }
                }
            }
        }

        // ------------------------------------------------------------ versões
        Item {
            id: lists
            anchors { left: parent.left; right: parent.right; top: opts.bottom; topMargin: 16; bottom: footer.top; bottomMargin: 10 }
            visible: page.mode !== "import"

            // Minecraft
            Item {
                id: mcBox
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: page.mode === "" ? parent.width : parent.width * 0.55 - 8
                Item {
                    id: mcHead
                    width: parent.width
                    readonly property bool stacked: width < 640
                    height: stacked ? 96 : 46
                    T { y: 12; text: "Minecraft"; font.pixelSize: 16; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                    Field {
                        id: mcSearch
                        anchors { right: parent.right; top: parent.top }
                        width: 160; height: 44
                        placeholder: "Buscar versão"
                        onEdited: nd.search = text.trim()
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: mcHead.stacked ? 0 : mcSearch.width + 16; bottom: parent.bottom }
                        spacing: mcHead.width < 360 ? 6 : 10
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Snapshots"; font.pixelSize: 14 }
                        Toggle { Accessible.name: "Snapshots"; on: nd.showSnapshots; onToggled: v => nd.showSnapshots = v }
                        Item { width: 4; height: 1 }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Antigas"; font.pixelSize: 14 }
                        Toggle { Accessible.name: "Versões antigas"; on: nd.showOld; onToggled: v => nd.showOld = v }
                    }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: mcHead.bottom; topMargin: 8; bottom: parent.bottom }
                    radius: 0
                    color: Theme.c.surfaceContainer; border.width: 3; border.color: Theme.c.outlineVariant
                    clip: true
                    VersionList {
                        id: mcList
                        anchors.fill: parent
                        items: nd.mcVersions
                        current: nd.mcVersion
                        onPicked: (id) => nd.mcVersion = id
                        tagFor: (v) => v.id === nd.latestRelease ? "mais nova" : (v.type !== "release" ? v.label : "")
                    }
                    T {
                        anchors.centerIn: parent
                        visible: nd.mcLoading || nd.mcError !== "" || (nd.mcVersions.length === 0 && !nd.mcLoading)
                        text: nd.mcLoading ? "Baixando a lista de versões..." : (nd.mcError || "Nenhuma versão com esse filtro.")
                        color: nd.mcError ? Theme.c.error : Theme.c.onSurfaceVariant
                        font.pixelSize: 12
                    }
                }
            }
            // Loader
            Item {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: parent.width * 0.45 - 8
                visible: page.mode !== ""
                Row {
                    id: ldHead
                    height: mcHead.height
                    spacing: 10
                    T { y: 12; text: (page.options.find(o => o.id === page.mode)?.title || ""); font.pixelSize: 16; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                    T { y: 14; text: nd.mcVersion ? "pro " + nd.mcVersion : ""; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: ldHead.bottom; topMargin: 8; bottom: parent.bottom }
                    radius: 0
                    color: Theme.c.surfaceContainer; border.width: 3; border.color: Theme.c.outlineVariant
                    clip: true
                    VersionList {
                        anchors.fill: parent
                        items: nd.loaderVersions
                        current: nd.loaderVersion
                        onPicked: (id) => nd.loaderVersion = id
                        tagFor: (v) => v.recommended ? "recomendada" : ""
                    }
                    T {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        visible: nd.loaderLoading || nd.loaderError !== ""
                        text: nd.loaderLoading ? "Baixando as versões..." : nd.loaderError
                        color: Theme.c.onSurfaceVariant
                        font.pixelSize: 12
                    }
                }
            }
        }

        // ------------------------------------------------------------ importar
        Column {
            anchors { left: parent.left; right: parent.right; top: opts.bottom; topMargin: 22 }
            visible: page.mode === "import"
            spacing: 10
            T { text: "ARQUIVO OU LINK DO MODPACK"; font.pixelSize: 14; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
            Row {
                spacing: 8
                Field {
                    id: srcField
                    width: Math.min(720, parent.parent.width - 140)
                    placeholder: "cole um link (Modrinth, CurseForge, .zip) ou escolha um arquivo"
                    text: page.importSource
                    onEdited: { page.importSource = text.trim(); page.suggest(); }
                }
                Btn { text: "Procurar..."; onClicked: { var p = nd.browsePack(); if (p) { page.importSource = p; page.suggest(); } } }
            }
            T {
                width: parent.width
                text: "Funciona com .mrpack (Modrinth), .zip do CurseForge, do Prism/MultiMC e do ATLauncher. Para procurar modpacks, use Mods e modpacks."
                font.pixelSize: 12
                color: Theme.c.onSurfaceVariant
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
        }

        // ------------------------------------------------------------ rodapé
        Item {
            id: footer
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 56
            T {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; right: footBtns.left; rightMargin: 12 }
                font.pixelSize: 12
                color: Theme.c.outline
                text: page.mode === "import" ? "O modpack é baixado e montado agora (pode demorar)."
                      : "Dá pra trocar versão, loader e tudo mais depois."
            }
            Row {
                id: footBtns
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { big: true; text: "Cancelar"; onClicked: page.back() }
                Btn {
                    primary: true
                    big: true
                    text: page.mode === "import" ? "Importar" : "Criar instância"
                    enabledLook: !Tasks.running && (page.mode === "import" ? page.importSource !== ""
                                                                         : (nd.mcVersion !== "" && (page.mode === "" || nd.loaderVersion !== "")))
                    onClicked: page.create()
                }
            }
        }
    }

    IconPicker { id: iconPick; onPicked: (k) => page.iconKey = k }

    // lista de versões (grade compacta em colunas, rola na vertical)
    component VersionList: Item {
        id: vl
        property var items: []
        property string current: ""
        property var tagFor: function(v) { return ""; }
        signal picked(string id)
        GridView {
            id: gv
            anchors { fill: parent; margins: 8 }
            clip: true
            model: vl.items
            cellWidth: Math.floor((width - 10) / Math.max(1, Math.floor((width - 10) / 190)))
            cellHeight: 48
            boundsBehavior: Flickable.StopAtBounds
            onCountChanged: positionCurrent.restart()
            Timer { id: positionCurrent; interval: 1; onTriggered: { for (var i = 0; i < vl.items.length; i++) if (vl.items[i].id === vl.current) { gv.positionViewAtIndex(i, GridView.Contain); break; } } }
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: modelData.id === vl.current
                width: gv.cellWidth - 6
                height: 44
                radius: 0
                color: on ? Theme.c.primaryContainer : (vma.containsMouse ? Theme.c.surfaceContainerHigh : "transparent")
                T {
                    id: vt
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    width: Math.min(implicitWidth, parent.width - 20 - (tg.visible ? tg.width + 6 : 0))
                    text: modelData.id
                    font.pixelSize: 15; font.bold: on
                    color: on ? Theme.c.onPrimaryContainer : Theme.c.onSurface
                }
                Tag {
                    id: tg
                    property string label: vl.tagFor(modelData)
                    visible: label !== ""
                    anchors { left: vt.right; leftMargin: 6; verticalCenter: parent.verticalCenter }
                    text: label
                    color: label === "mais nova" || label === "recomendada" ? Theme.c.successContainer : Theme.c.secondaryContainer
                    fg: label === "mais nova" || label === "recomendada" ? Theme.c.success : Theme.c.secondary
                }
                MouseArea { id: vma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vl.picked(modelData.id) }
            }
        }
        Scroll { target: gv }
    }
}
