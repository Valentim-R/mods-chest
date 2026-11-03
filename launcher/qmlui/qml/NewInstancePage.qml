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
        { id: "", title: "Minecraft puro", sub: "Sem mods, do jeito original", pal: 2 },
        { id: "net.fabricmc.fabric-loader", title: "Fabric", sub: "Leve, ideal pra mods e shaders", pal: 0 },
        { id: "org.quiltmc.quilt-loader", title: "Quilt", sub: "Parecido com o Fabric", pal: 4 },
        { id: "net.neoforged", title: "NeoForge", sub: "Modpacks novos (1.20.2+)", pal: 3 },
        { id: "net.minecraftforge", title: "Forge", sub: "Modpacks clássicos", pal: 1 },
        { id: "import", title: "Importar modpack", sub: ".zip, .mrpack ou link", pal: 5 }
    ]
    function palette(i) {
        var p = [[Theme.c.primaryContainer, Theme.c.primary], [Theme.c.tertiaryContainer, Theme.c.tertiary],
                 [Theme.c.successContainer, Theme.c.success], [Theme.c.errorContainer, Theme.c.error],
                 [Theme.c.secondaryContainer, Theme.c.secondary], [Theme.c.surfaceContainerHighest, Theme.c.primary]];
        return p[i % p.length];
    }
    function reset() {
        mode = ""; iconKey = "default"; nameTouched = false; importSource = "";
        nameField.text = ""; groupField.text = data.lastGroup; data.loader = "";
        data.loadMc();
    }
    function suggest() {
        if (nameTouched) return;
        nameField.text = mode === "import" ? data.packName(importSource) : data.suggestedName();
    }
    function create() {
        var err = mode === "import" ? data.importPack(importSource, nameField.text, groupField.text, iconKey)
                                    : data.create(nameField.text, groupField.text, iconKey);
        if (err) page.toast(err);
        else page.back();
    }

    Keys.onEscapePressed: page.back()
    onVisibleChanged: if (visible) { forceActiveFocus(); }

    NewInstanceData {
        id: data
        onSelectionChanged: page.suggest()
    }

    SubNav { id: nav; anchors { left: parent.left; top: parent.top; leftMargin: 24; topMargin: 14 } title: "Nova instância"; onBack: page.back() }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 12; bottomMargin: 26 + 12 }

        // ------------------------------------------------------------ nome, grupo, ícone
        Row {
            id: topRow
            width: parent.width
            spacing: 10
            Rectangle {
                id: iconBtn
                width: 34 + 8; height: 34 + 8
                radius: 8
                anchors.verticalCenter: parent.verticalCenter
                color: iconMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
                border.width: 1
                border.color: Theme.c.outlineVariant
                PackIcon { anchors.centerIn: parent; width: 30; height: 30; source: "image://instanceicon/" + page.iconKey; name: nameField.text }
                MouseArea { id: iconMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { iconPick.current = page.iconKey; iconPick.show(); } }
            }
            Field {
                id: nameField
                width: parent.width - iconBtn.width - groupField.width - 20
                anchors.verticalCenter: parent.verticalCenter
                placeholder: "Nome da instância"
                onEdited: page.nameTouched = text.trim() !== ""
            }
            Field {
                id: groupField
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
            visible: data.groups.length > 0 && groupField.input.activeFocus
            Repeater {
                model: data.groups
                delegate: Rectangle {
                    required property string modelData
                    width: gl.implicitWidth + 14; height: 22; radius: 6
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
            text: "COMO COMEÇAR"
            font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant
        }
        Row {
            id: opts
            anchors { left: parent.left; right: parent.right; top: howLab.bottom; topMargin: 8 }
            spacing: 12
            Repeater {
                model: page.options
                delegate: Rectangle {
                    id: opt
                    required property var modelData
                    required property int index
                    readonly property bool on: page.mode === modelData.id
                    width: (opts.width - 12 * (page.options.length - 1)) / page.options.length
                    height: 124
                    radius: 12
                    color: on || optMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
                    border.width: 2
                    border.color: on ? Theme.c.primary : "transparent"
                    SmoothGradient {
                        id: optCover
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        height: 52
                        radius: 8
                        horizontal: true
                        stops: [[0.0, page.palette(opt.modelData.pal)[0]],
                                [1.0, Qt.tint(page.palette(opt.modelData.pal)[0], Qt.rgba(page.palette(opt.modelData.pal)[1].r, page.palette(opt.modelData.pal)[1].g, page.palette(opt.modelData.pal)[1].b, 0.45))]]
                    }
                    T {
                        anchors { left: optCover.left; leftMargin: 10; verticalCenter: optCover.verticalCenter }
                        text: opt.modelData.id === "import" ? "⇣" : (opt.modelData.id === "" ? "◆" : opt.modelData.title.charAt(0))
                        font.pixelSize: 22; font.bold: true
                        color: page.palette(opt.modelData.pal)[1]
                    }
                    Column {
                        anchors { left: parent.left; right: parent.right; top: optCover.bottom; margins: 10; topMargin: 8 }
                        spacing: 2
                        T { width: parent.width; text: opt.modelData.title; font.bold: true }
                        T { width: parent.width; text: opt.modelData.sub; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
                    }
                    MouseArea {
                        id: optMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            page.mode = opt.modelData.id;
                            if (page.mode !== "import") data.loader = page.mode;
                            page.suggest();
                        }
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
                Row {
                    id: mcHead
                    width: parent.width
                    spacing: 10
                    height: 32
                    T { anchors.verticalCenter: parent.verticalCenter; text: "VERSÃO DO MINECRAFT"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                    Item { width: Math.max(0, mcHead.width - 165 - 130 - 120 - mcSearch.width - 40); height: 1 }
                    Toggle { anchors.verticalCenter: parent.verticalCenter; on: data.showSnapshots; onToggled: (v) => data.showSnapshots = v }
                    T { anchors.verticalCenter: parent.verticalCenter; text: "Snapshots"; font.pixelSize: 12 }
                    Toggle { anchors.verticalCenter: parent.verticalCenter; on: data.showOld; onToggled: (v) => data.showOld = v }
                    T { anchors.verticalCenter: parent.verticalCenter; text: "Antigas"; font.pixelSize: 12 }
                    Field { id: mcSearch; width: 130; height: 30; anchors.verticalCenter: parent.verticalCenter; placeholder: "buscar"; onEdited: data.search = text.trim() }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: mcHead.bottom; topMargin: 8; bottom: parent.bottom }
                    radius: 10
                    color: Theme.c.surfaceContainerLow
                    clip: true
                    VersionList {
                        id: mcList
                        anchors.fill: parent
                        items: data.mcVersions
                        current: data.mcVersion
                        onPicked: (id) => data.mcVersion = id
                        tagFor: (v) => v.id === data.latestRelease ? "mais nova" : (v.type !== "release" ? v.label : "")
                    }
                    T {
                        anchors.centerIn: parent
                        visible: data.mcLoading || data.mcError !== "" || (data.mcVersions.length === 0 && !data.mcLoading)
                        text: data.mcLoading ? "Baixando a lista de versões..." : (data.mcError || "Nenhuma versão com esse filtro.")
                        color: data.mcError ? Theme.c.error : Theme.c.onSurfaceVariant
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
                    height: 32
                    spacing: 10
                    T { anchors.verticalCenter: parent.verticalCenter; text: "VERSÃO DO " + (page.options.filter(o => o.id === page.mode)[0] || { title: "" }).title.toUpperCase(); font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                    T { anchors.verticalCenter: parent.verticalCenter; text: data.mcVersion ? "pro " + data.mcVersion : ""; font.pixelSize: 11; color: Theme.c.outline }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: ldHead.bottom; topMargin: 8; bottom: parent.bottom }
                    radius: 10
                    color: Theme.c.surfaceContainerLow
                    clip: true
                    VersionList {
                        anchors.fill: parent
                        items: data.loaderVersions
                        current: data.loaderVersion
                        onPicked: (id) => data.loaderVersion = id
                        tagFor: (v) => v.recommended ? "recomendada" : ""
                    }
                    T {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        visible: data.loaderLoading || data.loaderError !== ""
                        text: data.loaderLoading ? "Baixando as versões..." : data.loaderError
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
            T { text: "ARQUIVO OU LINK DO MODPACK"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
            Row {
                spacing: 8
                Field {
                    id: srcField
                    width: Math.min(720, parent.parent.width - 140)
                    placeholder: "cole um link (Modrinth, CurseForge, .zip) ou escolha um arquivo"
                    text: page.importSource
                    onEdited: { page.importSource = text.trim(); page.suggest(); }
                }
                Btn { text: "Procurar..."; onClicked: { var p = data.browsePack(); if (p) { page.importSource = p; page.suggest(); } } }
            }
            T {
                width: parent.width
                text: "Funciona com .mrpack (Modrinth), .zip do CurseForge, do Prism/MultiMC e do ATLauncher. Pra procurar modpacks, use a aba Descobrir."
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
            height: 46
            T {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; right: footBtns.left; rightMargin: 12 }
                font.pixelSize: 12
                color: Theme.c.outline
                text: page.mode === "import" ? "O modpack é baixado e montado agora (pode demorar)."
                      : "Os arquivos do jogo baixam na primeira vez que jogar. Dá pra trocar tudo depois."
            }
            Row {
                id: footBtns
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { text: "Cancelar"; onClicked: page.back() }
                Btn {
                    primary: true
                    big: true
                    text: page.mode === "import" ? "Importar" : "Criar instância"
                    enabledLook: !Tasks.running && (page.mode === "import" ? page.importSource !== ""
                                                                         : (data.mcVersion !== "" && (page.mode === "" || data.loaderVersion !== "")))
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
            cellHeight: 38
            boundsBehavior: Flickable.StopAtBounds
            onCountChanged: positionCurrent.restart()
            Timer { id: positionCurrent; interval: 1; onTriggered: { for (var i = 0; i < vl.items.length; i++) if (vl.items[i].id === vl.current) { gv.positionViewAtIndex(i, GridView.Contain); break; } } }
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: modelData.id === vl.current
                width: gv.cellWidth - 6
                height: 32
                radius: 7
                color: on ? Theme.c.primaryContainer : (vma.containsMouse ? Theme.c.surfaceContainerHigh : "transparent")
                T {
                    id: vt
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    width: Math.min(implicitWidth, parent.width - 20 - (tg.visible ? tg.width + 6 : 0))
                    text: modelData.id
                    font.bold: on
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
