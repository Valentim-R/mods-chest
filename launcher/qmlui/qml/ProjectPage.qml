// Página de um modpack (Descobrir): arte, descrição, galeria, versões e o botão Instalar com progresso.
import QtQuick
import QtQuick.Window
import PrismFork

Item {
    id: pp
    property var project: null           // ProjectInfo
    property var pal: [Theme.c.primaryContainer, Theme.c.primary]
    property string tab: "about"
    property int version: -1             // índice escolhido em project.versions
    property var watcher: null           // instalação em andamento desta página
    property int viewing: -1             // imagem da galeria aberta
    property var sources: []
    signal sourcePicked(string source)
    signal close()
    signal openInstance(string id)
    signal toast(string msg)

    readonly property var b: project ? project.basic : ({})
    readonly property color bgc: Theme.c.background
    function bga(a) { return Qt.rgba(bgc.r, bgc.g, bgc.b, a) }

    onProjectChanged: {
        tab = "about";
        viewing = -1;
        watcher = null;
        version = -1;
        nameField.text = "";
        if (project) project.loadVersions(false);
        body.contentY = 0;
        side.contentY = 0;
    }
    Connections {
        target: pp.project
        function onVersionsChanged() { if (pp.version < 0 || pp.version >= pp.project.versions.length) pp.version = pp.project.bestVersion }
    }
    Connections {
        target: pp.watcher
        function onFinished(ok) {
            if (ok) pp.toast("Instalado: " + pp.watcher.title);
            else if (pp.watcher.error) pp.toast("Não deu pra instalar: " + pp.watcher.error);
        }
    }
    readonly property var curVer: project && version >= 0 && version < project.versions.length ? project.versions[version] : null

    // ------------------------------------------------------------ cabeçalho
    Item {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 210

        Item {
            id: headBg
            anchors.fill: parent
            SmoothGradient {
                anchors.fill: parent
                horizontal: true
                stops: [[0.0, Qt.tint(pp.bgc, Qt.rgba(pp.pal[0].r, pp.pal[0].g, pp.pal[0].b, 0.85))],
                        [1.0, Qt.tint(Theme.c.surfaceContainer, Qt.rgba(pp.pal[1].r, pp.pal[1].g, pp.pal[1].b, 0.18))]]
            }
            ArtImage {
                id: headArt
                anchors.fill: parent
                visible: ready && !small
                source: pp.project && pp.project.gallery.length ? pp.project.gallery[0].full : (pp.b.art || "")
            }
            SmoothGradient {
                visible: headArt.visible
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.8
                stops: [[0.0, pp.bga(0.0)], [0.45, pp.bga(0.55)], [1.0, pp.bga(0.94)]]
            }
        }

        Item {
            width: backT.implicitWidth + 24; height: 30
            anchors { left: parent.left; top: parent.top; margins: 12 }
            PixelBox { anchors.fill: parent; tone: "control"; hot: backMa.containsMouse; down: backMa.pressed }
            T { id: backT; anchors.centerIn: parent; text: "← Voltar pra busca"; font.pixelSize: 12 }
            MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pp.close() }
        }

        PackIcon {
            id: logo
            anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 20 }
            width: 96; height: 96
            radius: 0
            source: pp.b.icon || ""
            name: pp.b.name || ""
        }
        Column {
            anchors { left: logo.right; leftMargin: 18; right: parent.right; rightMargin: 20; bottom: logo.bottom }
            spacing: 6
            Row {
                spacing: 6
                Tag { visible: !!pp.b.installed; text: "você já tem" + (pp.b.installedVersion ? " · " + pp.b.installedVersion : ""); color: Theme.c.successContainer; fg: Theme.c.success }
                Repeater { model: pp.b.categories || []; delegate: Tag { required property var modelData; text: modelData } }
            }
            T { width: parent.width; text: pp.b.name || ""; font.pixelSize: 30; font.bold: true }
            T {
                width: parent.width
                color: Theme.c.onSurfaceVariant
                text: {
                    var p = [];
                    if (pp.b.author) p.push("por " + pp.b.author);
                    p.push("↓ " + (pp.b.downloadsText || "0") + " downloads");
                    if (pp.b.followers) p.push(pp.b.followers + " seguidores");
                    if (pp.b.updated) p.push("atualizado em " + pp.b.updated);
                    p.push(pp.b.provider === "curseforge" ? "CurseForge" : "Modrinth");
                    return p.join("  ·  ");
                }
            }
        }
    }

    // ------------------------------------------------------------ coluna da direita: instalar
    PixelBox {
        id: sideBox
        anchors { right: parent.right; top: head.bottom; topMargin: 14; bottom: parent.bottom }
        width: Math.min(330, Math.round(pp.width * 0.46))
        px: 5
    }
    Flickable {
        id: side
        anchors { fill: sideBox; topMargin: 10; bottomMargin: 10 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: (linksCol.visible ? linksCol.y + linksCol.height : sideCol.y + sideCol.height) + 6

        Column {
            id: sideCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; topMargin: 6 }
            spacing: 10

            T { text: "INSTALAR"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }

            T { visible: pp.sources.length > 1; text: "Baixar de:"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
            Segmented {
                visible: pp.sources.length > 1
                options: ["Modrinth", "CurseForge"]
                current: pp.b.provider === "curseforge" ? 1 : 0
                onPicked: (i) => {
                    if (i !== current) pp.sourcePicked(i === 1 ? "curseforge" : "modrinth")
                }
            }
            // escolha da versão
            T { text: "Versão do modpack"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
            Dropdown {
                width: parent.width
                popupWidth: 420
                value: pp.version
                placeholder: pp.project && pp.project.versionsLoading ? "carregando versões..." : "nenhuma versão"
                options: pp.project ? pp.project.versions.map(function(v, i) {
                    var extra = [];
                    if (v.mcVersions.length) extra.push(v.mcVersions[0]);
                    if (v.loaders.length) extra.push(v.loaders.join("/"));
                    if (v.type !== "release") extra.push(v.type);
                    return { label: v.name + (extra.length ? "  ·  " + extra.join(" · ") : ""), value: i };
                }) : []
                onPicked: (v) => pp.version = v
            }
            T {
                width: parent.width
                visible: !!pp.curVer
                wrapMode: Text.WordWrap
                font.pixelSize: 11
                color: Theme.c.onSurfaceVariant
                text: pp.curVer ? "Minecraft " + (pp.curVer.mcVersions[0] || "?") + "  ·  " + (pp.curVer.loaders.join(", ") || "sem loader")
                                  + "  ·  " + pp.curVer.date : ""
            }
            T { text: "Nome da instância"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant; topPadding: 4 }
            Field { id: nameField; width: parent.width; placeholder: pp.b.name || "" }

            Item { width: 1; height: 4 }
            // botão / progresso / pronto
            Btn {
                visible: !pp.watcher
                width: parent.width
                primary: true
                big: true
                text: pp.b.installed ? "Instalar outra cópia" : "Instalar"
                enabledLook: !!pp.curVer
                onClicked: {
                    var w = pp.project.installModpack(pp.version, nameField.text);
                    if (w) pp.watcher = w; else pp.toast("Essa versão não pode ser baixada direto. Tente outra.");
                }
            }
            Column {
                visible: !!pp.watcher
                width: parent.width
                spacing: 8
                Row {
                    spacing: 8
                    T {
                        text: !pp.watcher ? "" : pp.watcher.running ? "Instalando..." : pp.watcher.ok ? "Pronto!" : "Não deu certo"
                        font.bold: true
                        font.pixelSize: 15
                        color: pp.watcher && pp.watcher.done && !pp.watcher.ok ? Theme.c.error : Theme.c.onSurface
                    }
                    T {
                        visible: !!pp.watcher && pp.watcher.running && pp.watcher.progress >= 0
                        anchors.baseline: parent.children[0].baseline
                        text: pp.watcher ? Math.round(pp.watcher.progress * 100) + "%" : ""
                        color: Theme.c.primary
                    }
                }
                Bar {
                    width: parent.width
                    visible: !!pp.watcher && pp.watcher.running
                    value: pp.watcher ? pp.watcher.progress : -1
                }
                T {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    font.pixelSize: 11
                    color: Theme.c.onSurfaceVariant
                    text: !pp.watcher ? "" : pp.watcher.done && !pp.watcher.ok ? pp.watcher.error : (pp.watcher.status + (pp.watcher.details ? "\n" + pp.watcher.details : ""))
                }
                Row {
                    spacing: 8
                    Btn { visible: !!pp.watcher && pp.watcher.running && pp.watcher.canAbort; text: "Cancelar"; onClicked: pp.watcher.abort() }
                    Btn {
                        visible: !!pp.watcher && pp.watcher.done && pp.watcher.ok && pp.watcher.resultId !== ""
                        primary: true
                        text: "Abrir na biblioteca"
                        onClicked: pp.openInstance(pp.watcher.resultId)
                    }
                    Btn { visible: !!pp.watcher && pp.watcher.done; text: pp.watcher && pp.watcher.ok ? "Instalar de novo" : "Tentar de novo"; onClicked: pp.watcher = null }
                }
            }
            T {
                width: parent.width
                visible: !pp.watcher
                wrapMode: Text.WordWrap
                font.pixelSize: 11
                color: Theme.c.outline
                text: "A instalação continua mesmo se você sair desta tela. Modpacks grandes podem levar alguns minutos."
            }
        }
        // links e licença (logo abaixo do bloco de instalar)
        Column {
            id: linksCol
            anchors { left: parent.left; right: parent.right; top: sideCol.bottom; margins: 16; topMargin: 22 }
            spacing: 8
            visible: pp.project && pp.project.links.length > 0
            T { text: "LINKS"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: pp.project ? pp.project.links : []
                    delegate: Btn { required property var modelData; text: modelData.label + " ↗"; onClicked: pp.project.openUrl(modelData.url) }
                }
            }
            T { visible: !!pp.b.license; text: "Licença: " + (pp.b.license || ""); font.pixelSize: 11; color: Theme.c.outline }
        }
    }

    Scroll { target: side; anchors.rightMargin: 6 }

    // ------------------------------------------------------------ abas
    Item {
        id: tabBar
        anchors { left: parent.left; right: side.left; rightMargin: 18; top: head.bottom; topMargin: 14 }
        height: 36
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.c.outlineVariant }
        Row {
            spacing: 6
            Repeater {
                model: [
                    { id: "about", label: "Sobre", n: -1 },
                    { id: "gallery", label: "Galeria", n: pp.project ? pp.project.gallery.length : 0 },
                    { id: "versions", label: "Versões", n: pp.project ? pp.project.versions.length : 0 }
                ]
                delegate: Item {
                    required property var modelData
                    readonly property bool on: pp.tab === modelData.id
                    width: tl.implicitWidth + 28
                    height: 36
                    Row {
                        id: tl
                        anchors.centerIn: parent
                        spacing: 7
                        T { text: modelData.label; color: parent.parent.on ? Theme.c.primary : (tma.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant) }
                        T { visible: modelData.n > 0; text: modelData.n; font.pixelSize: 11; color: Theme.c.outline; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Rectangle { visible: parent.on; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: Theme.c.primary }
                    MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pp.tab = modelData.id }
                }
            }
        }
    }

    Item {
        id: content
        anchors { left: parent.left; right: side.left; rightMargin: 18; top: tabBar.bottom; topMargin: 12; bottom: parent.bottom }

        // Sobre
        Flickable {
            id: body
            anchors.fill: parent
            visible: pp.tab === "about"
            clip: true
            contentHeight: aboutCol.height + 20
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: aboutCol
                width: body.width - 16
                spacing: 12
                T {
                    width: parent.width
                    text: pp.b.summary || ""
                    wrapMode: Text.WordWrap
                    font.pixelSize: 14
                }
                T {
                    visible: pp.project && pp.project.infoLoading
                    text: "carregando descrição..."
                    color: Theme.c.onSurfaceVariant
                }
                Text {
                    width: parent.width
                    textFormat: Text.RichText
                    text: pp.project ? pp.project.body : ""
                    wrapMode: Text.WordWrap
                    color: Theme.c.onSurface
                    linkColor: Theme.c.primary
                    font.family: Theme.font
                    font.pixelSize: 13
                    lineHeight: 1.15
                    onLinkActivated: (l) => pp.project.openUrl(l)
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
                }
            }
        }
        Scroll { target: body; visible: body.visible && body.contentHeight > body.height }

        // Galeria
        GridView {
            id: gal
            anchors.fill: parent
            visible: pp.tab === "gallery"
            clip: true
            model: pp.project ? pp.project.gallery : []
            cellWidth: Math.floor(width / 3)
            cellHeight: Math.round(cellWidth * 9 / 16) + 30
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property var modelData
                required property int index
                width: gal.cellWidth
                height: gal.cellHeight
                Rectangle {
                    id: shot
                    anchors { left: parent.left; right: parent.right; top: parent.top; rightMargin: 10 }
                    height: parent.height - 30
                    radius: 0
                    clip: true
                    color: Theme.c.surfaceContainer
                    border.width: gma.containsMouse ? 2 : 0
                    border.color: Theme.c.primary
                    ArtImage { anchors.fill: parent; anchors.margins: shot.border.width; source: modelData.url }
                    MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pp.viewing = index }
                }
                T { anchors { left: parent.left; right: parent.right; top: shot.bottom; topMargin: 5; rightMargin: 10 } text: modelData.title || ""; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
            }
        }
        Scroll { target: gal; visible: gal.visible }
        T { visible: pp.tab === "gallery" && gal.count === 0; anchors.centerIn: parent; text: "Sem imagens na galeria."; color: Theme.c.onSurfaceVariant }

        // Versões
        ListView {
            id: vers
            anchors.fill: parent
            visible: pp.tab === "versions"
            clip: true
            spacing: 6
            model: pp.project ? pp.project.versions : []
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property var modelData
                required property int index
                readonly property bool chosen: index === pp.version
                width: vers.width - 12
                height: 52
                PixelBox { anchors.fill: parent; tone: parent.chosen ? "primary" : "card"; hot: vma.containsMouse }
                Rectangle { visible: parent.chosen; x: 4; y: 8; width: 3; height: parent.height - 16; color: "#BB99FF" }
                MouseArea { id: vma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pp.version = index }
                Column {
                    anchors { left: parent.left; leftMargin: 14; right: vtags.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    T { width: parent.width; text: modelData.name; font.bold: true; color: chosen ? Theme.c.onSecondaryContainer : Theme.c.onSurface }
                    T {
                        width: parent.width
                        font.pixelSize: 11
                        color: Theme.c.onSurfaceVariant
                        text: ["Minecraft " + (modelData.mcVersions.join(", ") || "?"), modelData.loaders.join(", "), modelData.date].filter(function(x) { return x }).join("  ·  ")
                    }
                }
                Row {
                    id: vtags
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Tag { visible: modelData.type !== "release"; text: modelData.type; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer; anchors.verticalCenter: parent.verticalCenter }
                    Tag { visible: index === pp.project.bestVersion; text: "recomendada"; color: Theme.c.successContainer; fg: Theme.c.success; anchors.verticalCenter: parent.verticalCenter }
                    T { visible: chosen; text: "✓ escolhida"; font.pixelSize: 11; color: Theme.c.onSecondaryContainer; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
        Scroll { target: vers; visible: vers.visible }
        Column {
            visible: pp.tab === "versions" && vers.count === 0
            anchors.centerIn: parent
            spacing: 10
            Bar { visible: pp.project && pp.project.versionsLoading; width: 200 }
            T { text: pp.project && pp.project.versionsLoading ? "carregando versões..." : "Nenhuma versão disponível."; color: Theme.c.onSurfaceVariant }
        }
    }

    // ------------------------------------------------------------ imagem grande da galeria
    Rectangle {
        id: viewer
        parent: pp.Window.window ? pp.Window.window.contentItem : pp
        anchors.fill: parent
        z: 900
        visible: pp.viewing >= 0 && pp.visible
        color: Theme.c.background
        readonly property var item: pp.project && pp.viewing >= 0 && pp.viewing < pp.project.gallery.length ? pp.project.gallery[pp.viewing] : ({})
        MouseArea { anchors.fill: parent; onClicked: pp.viewing = -1 }
        Item {
            id: stage
            anchors { fill: parent; margins: 24; bottomMargin: 70 }
            Image {
                id: bigImg
                anchors.centerIn: parent
                source: viewer.item.full || ""
                asynchronous: true
                smooth: true
                mipmap: true
                readonly property real f: implicitWidth > 0 ? Math.min(1 / Screen.devicePixelRatio, stage.width / implicitWidth, stage.height / implicitHeight) : 0
                width: implicitWidth * f
                height: implicitHeight * f
            }
            Bar { anchors.centerIn: parent; width: 200; visible: bigImg.status === Image.Loading }
        }
        Row {
            anchors { left: parent.left; bottom: parent.bottom; margins: 24 }
            spacing: 8
            Btn { text: "←"; enabledLook: pp.viewing > 0; onClicked: pp.viewing-- }
            Btn { text: "→"; enabledLook: pp.project && pp.viewing < pp.project.gallery.length - 1; onClicked: pp.viewing++ }
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: (pp.viewing + 1) + " de " + (pp.project ? pp.project.gallery.length : 0) + (viewer.item.title ? "  ·  " + viewer.item.title : "")
                color: Theme.c.onSurfaceVariant
                font.pixelSize: 12
            }
        }
        Btn { anchors { right: parent.right; bottom: parent.bottom; margins: 24 } primary: true; text: "Fechar (Esc)"; onClicked: pp.viewing = -1 }
        focus: visible
        Keys.onEscapePressed: pp.viewing = -1
        Keys.onLeftPressed: if (pp.viewing > 0) pp.viewing--
        Keys.onRightPressed: if (pp.viewing < pp.project.gallery.length - 1) pp.viewing++
        onVisibleChanged: if (visible) forceActiveFocus()
    }
}
