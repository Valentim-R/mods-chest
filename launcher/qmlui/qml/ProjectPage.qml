// Página de detalhes compartilhada por mods e modpacks.
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: pp
    property var project: null
    property var sources: []
    property string tab: "about"
    property int version: -1
    property var watcher: null
    property int viewing: -1
    property int photo: 0
    property string destination: ""
    property var instances: []
    property string installedIn: ""
    property alias queue: queue
    signal sourcePicked(string source)
    signal close()
    signal openInstance(string id)
    signal toast(string msg)
    signal createInstance()

    readonly property bool mod: !!project && project.kind === "mod"
    readonly property var b: project ? project.basic : ({})
    readonly property var gallery: project ? project.gallery : []
    readonly property var versions: project ? project.versions : []
    readonly property var curVer: versions[version] || null
    readonly property var target: instances.find(i => i.value === destination) || null
    readonly property bool busy: queue.stage !== ""
    readonly property bool installed: mod && !!target && (installedIn === destination || project.alreadyInstalled)
    readonly property bool small: width < 870
    readonly property bool tight: height < 700
    readonly property string provider: b.provider === "curseforge" ? "CurseForge" : "Modrinth"
    readonly property string site: {
        const link = project && project.links.find(l => l.label === provider)
        return link ? link.url : b.website || ""
    }
    readonly property string profileKey: target ? [target.value, target.mc, target.loader].join("|") : ""
    property string loadedProfile: ""

    function refreshTargets() {
        if (!mod || busy) return
        let rows = []
        for (let i = 0; i < Library.count; ++i) {
            const d = Library.get(i)
            if (!d.instanceId || !d.mcVersion || !d.loader || d.loader === "Vanilla") continue
            rows.push({ value: d.instanceId, title: d.displayName, mc: d.mcVersion, loader: d.loader,
                        art: d.coverArt, running: d.running, icon: d.iconKey,
                        label: d.displayName + "  ·  " + d.mcVersion + "  ·  " + d.loader })
        }
        instances = rows
        if (!rows.some(r => r.value === destination)) {
            const first = rows.find(r => r.value === Launcher.selectedId) || rows.find(r => !r.running) || rows[0]
            destination = first ? first.value : ""
        }
        if (profileKey !== loadedProfile) reload()
    }
    function reload() {
        version = -1
        if (!project) return
        if (mod) {
            loadedProfile = profileKey
            project.loadForInstance(destination)
        } else project.loadVersions(false)
    }
    function choose(id) {
        if (busy || id === destination) return
        destination = id
        reload()
    }
    function install() {
        if (!mod || busy || !target || target.running || !curVer || installed || project.versionsLoading) return
        queue.clear()
        if (queue.add(project, version)) queue.review()
    }
    function goBack() {
        if (viewing >= 0) viewing = -1
        else if (queue.stage === "review") queue.back()
        else if (busy) pp.toast("Aguarde a conclusão ou cancele a tarefa.")
        else close()
    }
    function versionName(v) {
        const name = v.number || v.name || v.fileName
        // Os sufixos do Modrinth repetem o jogo e o loader já visíveis no seletor.
        return mod && target ? name.split("+" + target.mc)[0] : name
    }
    function versionLabel(v, i) {
        let detail = []
        if (!mod && v.mcVersions.length) detail.push(v.mcVersions[0])
        if ((!mod || !target) && v.loaders.length) detail.push(v.loaders.join("/"))
        if (v.type !== "release" && !versionName(v).toLowerCase().includes(v.type)) detail.push(v.type)
        if (v.installed) detail.push("Instalada")
        else if (i === project?.bestVersion && mod && target && v.type === "release") detail.push("Recomendada")
        return [versionName(v)].concat(detail).join("  ·  ")
    }
    onProjectChanged: {
        tab = "about"; photo = 0; viewing = -1; version = -1; watcher = null
        destination = ""; instances = []; installedIn = ""; loadedProfile = "-"
        nameField.text = ""
        body.contentY = 0; side.contentY = 0
        if (!project) return
        if (mod) refreshTargets()
        else reload()
    }
    onTabChanged: body.contentY = 0
    // Só mantenha a confirmação local até a biblioteca indexar o arquivo.
    function syncInstalled() {
        if (installedIn === destination && project?.alreadyInstalled) installedIn = ""
    }
    onVisibleChanged: if (visible && mod) {
        if (!busy) installedIn = ""
        refreshTargets()
    }
    Connections {
        target: Library
        enabled: pp.mod
        function onCountChanged() { pp.refreshTargets() }
        function onDataChanged() { pp.refreshTargets() }
        function onModelReset() { pp.refreshTargets() }
        function onLayoutChanged() { pp.refreshTargets() }
    }
    Connections {
        target: pp.project
        function onInstallationChanged() { pp.syncInstalled() }
        function onVersionsChanged() {
            if (!pp.project || pp.project.versionsLoading) pp.version = -1
            else if (pp.version < 0) pp.version = pp.project.bestVersion
        }
    }
    Connections {
        target: pp.watcher
        function onFinished(ok) {
            if (ok) pp.toast("Instalado: " + pp.watcher.title)
            else if (pp.watcher.error) pp.toast(pp.watcher.error)
        }
    }
    DownloadQueue {
        id: queue
        instanceId: pp.destination
        onMessage: (msg) => pp.toast(msg)
        onCompleted: (ok) => { if (ok && !pp.project?.alreadyInstalled) pp.installedIn = pp.destination }
        onChanged: if (!stage && pp.mod) Qt.callLater(pp.refreshTargets)
    }
    component Label: T { font.pixelSize: 16; color: Theme.c.onSurfaceVariant }
    component Heading: PixelTitle { font.pixelSize: pp.small ? 19 : 23 }
    component Choice: Dropdown {
        width: parent.width
        height: pp.tight ? 46 : 54
        popupWidth: Math.max(width, 420)
        enabled: !pp.busy && options.length > 0
    }
    Btn {
        id: back
        width: 132; height: pp.tight ? 46 : 54
        icon: "voltar"; big: true; text: "Voltar"
        onClicked: pp.goBack()
    }
    Row {
        anchors { left: back.right; leftMargin: 22; verticalCenter: back.verticalCenter }
        spacing: 10
        Label { text: "Explorar"; anchors.verticalCenter: parent.verticalCenter }
        PixelIcon { name: "avancar-branco"; size: 20; anchors.verticalCenter: parent.verticalCenter }
        T { text: pp.mod ? "Mods" : "Modpacks"; color: Theme.c.primary; font.pixelSize: 17; font.weight: Font.DemiBold }
    }
    PixelBox {
        id: head
        anchors { left: parent.left; right: parent.right; top: back.bottom; topMargin: pp.tight ? 10 : 20 }
        height: pp.tight ? 120 : pp.small ? 140 : 164
        px: 5
        PackIcon {
            id: logo
            x: pp.small ? 16 : 24; anchors.verticalCenter: parent.verticalCenter
            width: parent.height - (pp.tight ? 36 : 48); height: width
            source: pp.b.icon || ""; name: pp.b.name || ""; radius: 0
        }
        Column {
            anchors { left: logo.right; leftMargin: pp.small ? 14 : 24; right: actions.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
            spacing: pp.tight ? 5 : 10
            T { width: parent.width; text: pp.b.name || ""; font.pixelSize: pp.small || pp.tight ? 24 : 36; font.weight: Font.DemiBold }
            Label { width: parent.width; text: pp.b.author ? "por " + pp.b.author : pp.provider }
            Row {
                height: 28; width: parent.width; spacing: 8; clip: true
                Repeater {
                    model: (pp.b.categories || []).slice(0, 1).concat((pp.b.loaders || []).slice(0, pp.small ? 1 : 3))
                    Rectangle {
                        required property string modelData
                        required property int index
                        height: 28; width: tag.implicitWidth + 20
                        color: index ? Theme.c.primaryContainer : Theme.c.surfaceContainerHighest
                        T { id: tag; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 14; color: parent.index ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant }
                    }
                }
            }
        }
        Row {
            id: actions
            anchors { right: parent.right; rightMargin: pp.small ? 16 : 24; verticalCenter: parent.verticalCenter }
            spacing: 10
            Btn {
                width: pp.small ? 54 : 180; height: pp.tight ? 48 : 58
                text: pp.small ? "" : pp.provider; icon: "link"; big: true
                enabledLook: !!pp.site
                Accessible.name: "Abrir no " + pp.provider
                onClicked: pp.project.openUrl(pp.site)
            }
            Btn {
                width: 58; height: pp.tight ? 48 : 58
                icon: "favorito"; big: true
                primary: !!pp.project && pp.project.favorite
                tone: primary ? "selected" : "control"
                Accessible.name: primary ? "Remover dos favoritos" : "Adicionar aos favoritos"
                onClicked: {
                    pp.project.favorite = !pp.project.favorite
                    pp.toast(pp.project.favorite ? "Adicionado aos favoritos" : "Removido dos favoritos")
                }
            }
        }
    }
    readonly property int gap: tight || small ? 12 : 20
    Flickable {
        id: side
        anchors { right: parent.right; top: head.bottom; topMargin: pp.gap; bottom: parent.bottom }
        width: Math.min(390, Math.round(pp.width * (pp.small ? 0.45 : 0.39)))
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: sideCol.height
        Column {
            id: sideCol
            width: parent.width; spacing: pp.gap
            PixelBox {
                width: parent.width; height: controls.height + controls.y * 2; px: 5
                Column {
                    id: controls
                    x: pp.small || pp.tight ? 16 : 24; y: pp.tight ? 15 : 24
                    width: parent.width - x * 2; spacing: pp.tight ? 7 : 12
                    Heading { text: "Instalação"; bottomPadding: pp.tight ? 0 : 4 }
                    Label { visible: pp.mod; text: "Instância" }
                    Choice {
                        id: destinationBox
                        visible: pp.mod
                        options: pp.instances; value: pp.destination
                        placeholder: "Sem instância com loader"
                        height: pp.tight ? 52 : 62
                        customContent: !!pp.target
                        onPicked: id => pp.choose(id)
                        Image {
                            id: cover
                            visible: !!pp.target
                            x: 13; anchors.verticalCenter: parent.verticalCenter
                            width: pp.tight ? 32 : 40; height: width
                            source: pp.target ? pp.target.art || "image://instanceicon/" + pp.target.icon : ""
                            fillMode: Image.PreserveAspectCrop
                        }
                        Column {
                            visible: !!pp.target
                            anchors { left: cover.right; leftMargin: 10; right: parent.right; rightMargin: 40; verticalCenter: parent.verticalCenter }
                            T { width: parent.width; text: pp.target ? pp.target.title : ""; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Label { width: parent.width; text: pp.target ? "Minecraft " + pp.target.mc + "  ·  " + pp.target.loader : ""; font.pixelSize: 13 }
                        }
                    }
                    Segmented {
                        visible: !pp.mod && pp.sources.length > 1
                        options: ["Modrinth", "CurseForge"]
                        current: pp.b.provider === "curseforge" ? 1 : 0
                        onPicked: i => { if (i !== current) pp.sourcePicked(i === 1 ? "curseforge" : "modrinth") }
                    }
                    Label { visible: !pp.mod || !!pp.target; text: pp.mod ? "Versão do mod" : "Versão do modpack" }
                    Choice {
                        visible: !pp.mod || !!pp.target
                        value: pp.version
                        placeholder: pp.project && pp.project.versionsLoading ? "Buscando versões…" : "Sem versão compatível"
                        customContent: pp.mod && !!pp.curVer
                        T {
                            visible: parent.customContent
                            anchors { left: parent.left; leftMargin: 16; right: recommendation.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            font.pixelSize: 16; font.weight: Font.DemiBold
                            text: pp.curVer ? pp.versionName(pp.curVer) : ""
                        }
                        T {
                            id: recommendation
                            anchors { right: parent.right; rightMargin: 38; verticalCenter: parent.verticalCenter }
                            font.pixelSize: pp.small ? 13 : 15; color: Theme.c.success
                            text: !parent.customContent ? "" : pp.curVer?.installed ? "Instalada" :
                                  pp.version === pp.project?.bestVersion && pp.curVer?.type === "release" ? "Recomendada" : ""
                        }
                        options: pp.versions.map((v, i) => ({label: pp.versionLabel(v, i), value: i}))
                        onPicked: v => pp.version = v
                    }
                    Label { visible: !pp.mod; text: "Nome da instância" }
                    Field { id: nameField; visible: !pp.mod; width: parent.width; height: 48; placeholder: pp.b.name || "" }
                    Label {
                        visible: text.length > 0
                        width: parent.width; font.pixelSize: 14; wrapMode: Text.Wrap
                        text: !pp.project ? "" : pp.mod && !pp.target ? "Crie uma instância com Fabric, Forge, NeoForge ou Quilt para instalar mods."
                            : pp.project.versionError || (pp.mod && pp.target.running ? "Feche o jogo antes de instalar." :
                              pp.installed ? "O mod já está nesta instância. Gerencie as atualizações em Mods." :
                              !pp.project.versionsLoading && !pp.curVer && pp.mod ? "Escolha outra instância ou confira a versão do Minecraft e o carregador." :
                              !pp.mod && pp.curVer ? pp.versionLabel(pp.curVer, pp.version) : "")
                    }
                    Btn {
                        visible: !!pp.project && !!pp.project.versionError
                        width: parent.width; height: 46
                        text: "Tentar de novo"; onClicked: pp.reload()
                    }
                    Btn {
                        visible: pp.mod
                        width: parent.width; height: pp.tight ? 50 : 60; big: true
                        tone: pp.installed ? "installed" : "primary"
                        icon: pp.installed ? "confirmar" : "criar"
                        text: !pp.target ? "Criar instância" : pp.installed ? "Instalado" : "Instalar mod"
                        enabledLook: !pp.busy && (!pp.target || (!pp.target.running && !!pp.curVer && !pp.installed))
                        onClicked: pp.target ? pp.install() : pp.createInstance()
                    }
                    Btn {
                        visible: !pp.mod && !pp.watcher
                        width: parent.width; height: 56; primary: true; big: true
                        text: pp.b.installed ? "Instalar outra cópia" : "Instalar modpack"
                        enabledLook: !!pp.curVer
                        onClicked: {
                            const w = pp.project.installModpack(pp.version, nameField.text)
                            if (w) pp.watcher = w
                            else pp.toast("Essa versão não pode ser baixada diretamente.")
                        }
                    }
                    Column {
                        visible: !!pp.watcher
                        width: parent.width; spacing: 10
                        Label {
                            width: parent.width; wrapMode: Text.Wrap
                            text: !pp.watcher ? "" : pp.watcher.running ? pp.watcher.status || "Instalando…" :
                                  pp.watcher.ok ? "Instalado" : pp.watcher.error
                        }
                        Bar { width: parent.width; visible: !!pp.watcher && pp.watcher.running; value: pp.watcher ? pp.watcher.progress : -1 }
                        Btn {
                            visible: !!pp.watcher && pp.watcher.running && pp.watcher.canAbort
                            text: "Cancelar"; onClicked: pp.watcher.abort()
                        }
                        Btn {
                            visible: !!pp.watcher && pp.watcher.done && pp.watcher.ok && !!pp.watcher.resultId
                            primary: true; text: "Abrir na biblioteca"
                            onClicked: pp.openInstance(pp.watcher.resultId)
                        }
                        Btn { visible: !!pp.watcher && pp.watcher.done; text: pp.watcher && pp.watcher.ok ? "Instalar de novo" : "Tentar de novo"; onClicked: pp.watcher = null }
                    }
                }
            }
            PixelBox {
                width: parent.width; height: details.height + 44; px: 5
                Column {
                    id: details
                    x: controls.x; y: 22; width: controls.width; spacing: 6
                    Heading { text: "Informações"; bottomPadding: 5 }
                    Repeater {
                        model: [
                            ["downloads", "Downloads", pp.b.downloadsText],
                            ["historico", "Atualização", pp.b.updated],
                            ["novidades", "Licença", pp.b.license || pp.provider]
                        ]
                        Item {
                            required property var modelData
                            required property int index
                            width: details.width; height: 38
                            PixelIcon { anchors.verticalCenter: parent.verticalCenter; name: modelData[0] + "-branco"; size: 24 }
                            Label { x: 32; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: pp.small ? 13 : 16; text: modelData[1] === "Licença" && !pp.b.license ? "Fonte" : modelData[1] }
                            T {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                width: parent.width - (pp.small ? 116 : 137); horizontalAlignment: Text.AlignRight
                                text: modelData[2] || "—"; font.pixelSize: pp.small ? 13 : 15; font.weight: Font.DemiBold
                            }
                            Rectangle { visible: index < 2; anchors.bottom: parent.bottom; height: 2; width: parent.width; color: Theme.c.outlineVariant }
                        }
                    }
                }
            }
        }
    }
    Scroll { target: side; anchors.rightMargin: -8 }
    PixelBox {
        id: panel
        anchors { left: parent.left; right: side.left; rightMargin: pp.gap; top: side.top; bottom: side.bottom }
        px: 5
        Segmented {
            id: tabs
            readonly property var keys: ["about", "gallery", "versions"]
            x: 10; y: 10
            width: Math.min(implicitWidth, parent.width - 20)
            navigation: true
            options: ["Descrição", "Galeria", "Versões"]
            current: keys.indexOf(pp.tab)
            onPicked: i => pp.tab = keys[i]
        }
        Flickable {
            id: body
            anchors { fill: parent; margins: pp.small ? 16 : 26; topMargin: tabs.height + 26; bottomMargin: 16 }
            clip: true; visible: pp.tab === "about"
            contentHeight: about.height + 14; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: about
                width: body.width; spacing: 18
                Item {
                    width: parent.width; height: Math.round(width * 0.455)
                    visible: pp.gallery.length > 0 || !!pp.b.art
                    ArtImage {
                        id: coverPhoto
                        anchors.fill: parent
                        source: pp.gallery[pp.photo]?.url || pp.b.art || ""
                    }
                    MouseArea { anchors.fill: parent; enabled: pp.gallery.length > 0; cursorShape: Qt.PointingHandCursor; onClicked: pp.viewing = pp.photo }
                    Repeater {
                        model: pp.gallery.length > 1 ? 2 : 0
                        Btn {
                            required property int index
                            width: 52; height: 52; big: true
                            x: index ? parent.width - 64 : 12
                            anchors.verticalCenter: parent.verticalCenter
                            tone: "support"
                            icon: index ? "avancar" : "voltar"
                            Accessible.name: index ? "Próxima imagem" : "Imagem anterior"
                            onClicked: pp.photo = (pp.photo + (index ? 1 : -1) + pp.gallery.length) % pp.gallery.length
                        }
                    }
                    Rectangle {
                        visible: pp.gallery.length > 1; width: 80; height: 34; color: Qt.alpha(Theme.c.edge, .87)
                        anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
                        T { anchors.centerIn: parent; text: (pp.photo + 1) + " de " + pp.gallery.length; font.pixelSize: 14 }
                    }
                }
                Heading { width: parent.width; text: "Sobre " + (pp.b.name || "") }
                Label { width: parent.width; text: pp.b.summary || ""; wrapMode: Text.Wrap; font.pixelSize: 17; lineHeight: 1.25; color: Theme.c.onSurfaceVariant }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: pp.project ? pp.project.links.filter(l => l.label !== pp.provider) : []
                        Btn { required property var modelData; text: modelData.label + " ↗"; onClicked: pp.project.openUrl(modelData.url) }
                    }
                }
                Label { width: parent.width; wrapMode: Text.Wrap; visible: !!text; text: !pp.project ? "" : pp.project.infoLoading ? "Carregando descrição…" : pp.project.error }
                Text {
                    width: parent.width; textFormat: Text.RichText
                    text: pp.project ? pp.project.body : ""; wrapMode: Text.Wrap
                    color: Theme.c.onSurface; linkColor: Theme.c.primary; font.family: Theme.font; font.pixelSize: 16; lineHeight: 1.16
                    onLinkActivated: l => pp.project.openUrl(l)
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
                }
            }
        }
        Scroll { target: body; anchors.rightMargin: -10; visible: body.visible && body.contentHeight > body.height }
        GridView {
            id: galleryView
            visible: pp.tab === "gallery"; anchors.fill: body; clip: true
            model: visible ? pp.gallery : []
            cellWidth: Math.floor(width / (pp.small ? 1 : 2)); cellHeight: Math.round(cellWidth * .6)
            boundsBehavior: Flickable.StopAtBounds
            delegate: MouseArea {
                required property var modelData
                required property int index
                width: galleryView.cellWidth - 8; height: galleryView.cellHeight - 8
                cursorShape: Qt.PointingHandCursor
                ArtImage { anchors.fill: parent; source: parent.modelData.url }
                onClicked: pp.viewing = index
            }
        }
        Scroll { target: galleryView; anchors.rightMargin: -10; visible: galleryView.visible && galleryView.contentHeight > galleryView.height }
        ListView {
            id: versionList
            visible: pp.tab === "versions"; anchors.fill: body; clip: true
            model: visible ? pp.versions : []
            spacing: 6; boundsBehavior: Flickable.StopAtBounds
            delegate: MouseArea {
                required property var modelData
                required property int index
                width: versionList.width; height: 72
                cursorShape: Qt.PointingHandCursor; hoverEnabled: true
                enabled: !pp.busy
                onClicked: { pp.version = index; side.contentY = 0 }
                PixelBox { anchors.fill: parent; tone: parent.index === pp.version ? "selected" : "support"; hot: parent.containsMouse }
                Column {
                    anchors { left: parent.left; right: parent.right; margins: 16; rightMargin: 44; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    T { width: parent.width; text: pp.versionLabel(modelData, index); font.pixelSize: 16; font.weight: Font.DemiBold }
                    Label { width: parent.width; text: [modelData.date, modelData.fileName].filter(Boolean).join("  ·  "); font.pixelSize: 14 }
                }
                PixelIcon { visible: parent.index === pp.version; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } name: "confirmar-branco"; size: 22 }
            }
        }
        Scroll { target: versionList; anchors.rightMargin: -10; visible: versionList.visible && versionList.contentHeight > versionList.height }
        Label {
            width: body.width; anchors.centerIn: body; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
            visible: (galleryView.visible && !pp.gallery.length) || (versionList.visible && !pp.versions.length)
            text: galleryView.visible ? (pp.project?.infoLoading ? "Carregando…" : "Este projeto não tem imagens.") :
                  pp.project?.versionsLoading ? "Buscando versões…" : "Nenhuma versão disponível para esta seleção."
        }
    }
    Rectangle {
        id: review
        parent: pp.Window.window ? pp.Window.window.contentItem : pp
        visible: pp.visible && pp.busy
        anchors.fill: parent; z: 950; color: "#B3000000"
        onVisibleChanged: if (visible) forceActiveFocus()
        Keys.onEscapePressed: if (queue.stage === "review") queue.back()
        MouseArea { anchors.fill: parent; onWheel: w => w.accepted = true }
        PixelBox {
            anchors.centerIn: parent; width: Math.min(640, parent.width - 44)
            height: Math.min(parent.height - 70, 228 + Math.max(74, queue.count * 74))
            Heading { x: 26; y: 25; text: queue.stage === "review" ? "Confirmar instalação" : queue.watcher?.title || "Preparando…" }
            Label { x: 26; y: 69; width: parent.width - 52; text: pp.target?.label || "" }
            ListView {
                id: files
                anchors { fill: parent; margins: 26; topMargin: 105; bottomMargin: 111 }
                clip: true; model: queue.items; boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: files.width; height: 74
                    PixelBox { anchors.fill: parent; tone: "field" }
                    PackIcon { x: 14; y: 15; width: 44; height: 44; source: modelData.icon; name: modelData.name }
                    Column {
                        x: 73; width: parent.width - 139; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        T { width: parent.width; font.pixelSize: 17; font.bold: true; text: modelData.name }
                        Label { width: parent.width; font.pixelSize: 14; text: (modelData.maybeInstalled ? "Possivelmente instalada · " : modelData.dependency ? "Dependência · " : "") + (modelData.version || modelData.fileName) }
                    }
                    FilterCheck {
                        visible: modelData.dependency && queue.stage === "review"
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        width: 38; height: 46; label: ""; checked: modelData.enabled
                        onClicked: queue.setItemEnabled(index, !checked)
                    }
                }
            }
            Scroll { target: files; anchors.rightMargin: -10 }
            Bar { visible: queue.stage !== "review"; x: 26; width: parent.width - 52; y: parent.height - 100; value: queue.watcher?.progress ?? -1 }
            Row {
                anchors { right: parent.right; bottom: parent.bottom; margins: 26 }
                spacing: 12
                Btn {
                    visible: queue.stage === "review" || !!queue.watcher?.canAbort
                    big: true; height: 54; text: "Cancelar"
                    onClicked: queue.stage === "review" ? queue.back() : queue.watcher.abort()
                }
                Btn { visible: queue.stage === "review"; big: true; primary: true; height: 54; text: "Confirmar e instalar"; onClicked: queue.confirm() }
            }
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
                source: viewer.visible ? viewer.item.full || "" : ""
                cache: false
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
            Btn { icon: "voltar"; tone: "support"; width: 52; enabledLook: pp.viewing > 0; onClicked: pp.viewing-- }
            Btn { icon: "avancar"; tone: "support"; width: 52; enabledLook: pp.project && pp.viewing < pp.project.gallery.length - 1; onClicked: pp.viewing++ }
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: (pp.viewing + 1) + " de " + (pp.project ? pp.project.gallery.length : 0) + (viewer.item.title ? "  ·  " + viewer.item.title : "")
                color: Theme.c.onSurfaceVariant
                width: Math.max(0, viewer.width - 380); font.pixelSize: 15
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
