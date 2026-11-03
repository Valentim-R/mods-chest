// "+ Baixar mods" da página da instância: busca no Modrinth/CurseForge já filtrada pra versão e loader da instância,
// abas Mods / Shaders / Resource packs / Data packs, escolha de versão, fila, dependências e revisão antes de baixar.
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: md
    property var idata: null             // InstanceData da página
    property string instanceId: ""
    property string instName: ""
    property string kind: "mod"
    property bool onlyCompatible: true
    property var sel: null                // ProjectInfo do item escolhido
    property int selRow: -1
    property int selVersion: -1
    property bool pendingAdd: false
    property alias search: sm
    property alias queue: queue
    signal close()
    signal toast(string msg)

    readonly property var kinds: [
        { id: "mod", label: "Mods", noun: "mods" },
        { id: "shader", label: "Shaders", noun: "shaders" },
        { id: "resourcepack", label: "Resource packs", noun: "resource packs" },
        { id: "datapack", label: "Data packs", noun: "data packs" }
    ]
    function nounOf(k) { for (var i = 0; i < kinds.length; i++) if (kinds[i].id === k) return kinds[i].noun; return "itens" }

    function start(k) {
        kind = k || "mod";
        sel = null; selRow = -1;
        sm.instanceId = instanceId;
        sm.loadMcVersions();
        sm.refreshInstalled();
        sm.search();
        search.text = "";
        search.input.forceActiveFocus();
    }
    function pick(row, add) {
        selRow = row;
        sel = sm.open(row);
        selVersion = -1;
        pendingAdd = !!add;
        if (sel) sel.loadVersions(md.onlyCompatible);
    }
    Connections {
        target: md.sel
        function onVersionsChanged() {
            if (md.sel.versionsLoading) return;
            md.selVersion = md.sel.bestVersion;
            if (md.pendingAdd) {
                md.pendingAdd = false;
                if (md.sel.bestVersion < 0) md.toast("Nenhuma versão compatível com esta instância.");
                else if (queue.add(md.sel, md.sel.bestVersion)) md.toast("Na fila: " + md.sel.basic.name);
            }
        }
    }

    Keys.onEscapePressed: {
        if (queue.stage === "review") queue.back();
        else md.close();
    }

    SearchModel {
        id: sm
        provider: "modrinth"
        kind: md.kind
        mcVersion: md.onlyCompatible && md.idata ? md.idata.mcVersion : ""
        loader: md.onlyCompatible && md.kind === "mod" && md.idata ? md.idata.loaderFilter : ""
        onFiltersChanged: if (md.visible) debounce.restart()
    }
    Timer { id: debounce; interval: 350; onTriggered: { md.sel = null; md.selRow = -1; sm.search(); } }
    DownloadQueue {
        id: queue
        instanceId: md.instanceId
        onMessage: (t) => md.toast(t)
        onChanged: sm.setQueued(queue.keys)
        onInstalledSomething: sm.refreshInstalled()
    }

    // ------------------------------------------------------------ título
    Item {
        id: top
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 44
        Column {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            spacing: 2
            T { text: "Baixar para " + md.instName; font.pixelSize: 20; font.bold: true }
            T {
                font.pixelSize: 11
                color: Theme.c.onSurfaceVariant
                text: md.idata ? "Minecraft " + md.idata.mcVersion + (md.idata.loaderName ? "  ·  " + md.idata.loaderName : "  ·  sem loader de mods") : ""
            }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 12
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Toggle { anchors.verticalCenter: parent.verticalCenter; on: md.onlyCompatible; onToggled: (v) => { md.onlyCompatible = v; if (md.sel) md.sel.loadVersions(v); } }
                T { anchors.verticalCenter: parent.verticalCenter; text: "Só o que funciona nesta instância"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
            }
            Segmented {
                anchors.verticalCenter: parent.verticalCenter
                options: ["Modrinth", "CurseForge"]
                current: sm.provider === "curseforge" ? 1 : 0
                onPicked: (i) => sm.provider = i === 1 ? "curseforge" : "modrinth"
            }
            Btn { anchors.verticalCenter: parent.verticalCenter; text: "Fechar"; onClicked: md.close() }
        }
    }

    // ------------------------------------------------------------ abas de tipo
    Item {
        id: tabs
        anchors { left: parent.left; right: parent.right; top: top.bottom; topMargin: 8 }
        height: 36
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.c.outlineVariant }
        Row {
            spacing: 6
            Repeater {
                model: md.kinds
                delegate: Item {
                    required property var modelData
                    readonly property bool on: md.kind === modelData.id
                    width: kl.implicitWidth + 28
                    height: 36
                    T { id: kl; anchors.centerIn: parent; text: modelData.label; color: parent.on ? Theme.c.primary : (kma.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant) }
                    Rectangle { visible: parent.on; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: Theme.c.primary }
                    MouseArea { id: kma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { md.sel = null; md.selRow = -1; md.kind = modelData.id; } }
                }
            }
        }
    }

    // ------------------------------------------------------------ busca + filtros
    Row {
        id: filters
        anchors { left: parent.left; top: tabs.bottom; topMargin: 12 }
        width: list.width
        spacing: 8
        Field {
            id: search
            width: filters.width - catDd.width - sortDd.width - 16
            placeholder: "Buscar " + md.nounOf(md.kind) + "..."
            onTextChanged: sm.query = text
            Keys.onEscapePressed: text === "" ? md.close() : text = ""
            Keys.onDownPressed: list.forceActiveFocus()
        }
        Dropdown {
            id: catDd
            width: 160
            label: "Tema"
            value: sm.category
            options: [{ label: "Todos", value: "" }].concat(sm.categories.map(function(c) { return { label: c.label, value: c.id } }))
            onPicked: (v) => sm.category = v
        }
        Dropdown {
            id: sortDd
            width: 180
            label: "Ordem"
            value: sm.sort
            options: sm.sortOptions.map(function(o, i) { return { label: o.label, value: i } })
            onPicked: (v) => sm.sort = v
        }
    }

    // ------------------------------------------------------------ lista
    ListView {
        id: list
        anchors { left: parent.left; top: filters.bottom; topMargin: 10; bottom: qbar.visible ? qbar.top : parent.bottom; bottomMargin: qbar.visible ? 10 : 0 }
        width: parent.width - detail.width - 16
        clip: true
        model: sm
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400
        onContentYChanged: if (contentY + height > contentHeight - 300 && sm.canLoadMore) sm.loadMore()
        Keys.onUpPressed: if (md.selRow > 0) md.pick(md.selRow - 1)
        Keys.onDownPressed: if (md.selRow < count - 1) md.pick(md.selRow + 1)
        delegate: ModRow {
            required property int index
            required property var model
            width: list.width - 12
            d: model
            selected: index === md.selRow
            onPicked: md.pick(index)
            onAdd: md.pick(index, true)
            onUnqueue: queue.remove(sm.provider + ":" + model.projectId)
        }
        footer: Item { width: list.width; height: sm.loading && list.count > 0 ? 50 : 6; Bar { visible: sm.loading && list.count > 0; anchors.centerIn: parent; width: 160 } }
    }
    Scroll { target: list }
    Column {
        anchors { horizontalCenter: list.horizontalCenter; top: list.top; topMargin: 70 }
        spacing: 12
        visible: list.count === 0
        Bar { visible: sm.loading; width: 200; anchors.horizontalCenter: parent.horizontalCenter }
        T {
            anchors.horizontalCenter: parent.horizontalCenter
            text: sm.loading ? "Procurando..." : sm.error !== "" ? sm.error
                 : (md.onlyCompatible ? "Nada compatível com Minecraft " + (md.idata ? md.idata.mcVersion : "") + " aqui." : "Nada encontrado.")
            color: sm.error !== "" ? Theme.c.error : Theme.c.onSurfaceVariant
        }
        Btn {
            visible: !sm.loading && md.onlyCompatible && sm.error === ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Mostrar de todas as versões"
            onClicked: md.onlyCompatible = false
        }
    }

    // ------------------------------------------------------------ detalhe do escolhido
    Rectangle {
        id: detail
        anchors { right: parent.right; top: filters.top; bottom: list.bottom }
        width: Math.min(440, parent.width * 0.4)
        radius: 12
        color: Theme.c.surfaceContainer
        clip: true

        Column {
            anchors.centerIn: parent
            visible: !md.sel
            spacing: 6
            T { anchors.horizontalCenter: parent.horizontalCenter; text: "Escolha um item na lista"; color: Theme.c.onSurfaceVariant }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: "pra ver detalhes e versões"; font.pixelSize: 11; color: Theme.c.outline }
        }

        Flickable {
            id: dflick
            anchors.fill: parent
            visible: !!md.sel
            contentHeight: dcol.height + 24
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: dcol
                width: dflick.width
                spacing: 12
                // arte (só se tiver resolução boa)
                Item {
                    id: dartBox
                    width: parent.width
                    height: dart.ready && !dart.small ? dart.height : 0
                    clip: true
                    ArtImage {
                        id: dart
                        width: parent.width
                        height: Math.round(width * 0.42)
                        source: md.sel ? (md.sel.gallery.length ? md.sel.gallery[0].url : (md.sel.basic.art || "")) : ""
                    }
                }
                Row {
                    x: 16
                    width: parent.width - 32
                    spacing: 12
                    topPadding: dartBox.height > 0 ? 0 : 16
                    PackIcon { width: 56; height: 56; radius: 10; source: md.sel ? md.sel.basic.icon : ""; name: md.sel ? md.sel.basic.name : "" }
                    Column {
                        width: parent.width - 68
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        T { width: parent.width; text: md.sel ? md.sel.basic.name : ""; font.pixelSize: 17; font.bold: true }
                        T {
                            width: parent.width
                            font.pixelSize: 11
                            color: Theme.c.onSurfaceVariant
                            text: md.sel ? ["por " + (md.sel.basic.author || "?"), "↓ " + md.sel.basic.downloadsText, md.sel.basic.updated ? "atualizado " + md.sel.basic.updated : ""].filter(function(x) { return x }).join("  ·  ") : ""
                        }
                    }
                }
                T {
                    x: 16
                    width: parent.width - 32
                    wrapMode: Text.WordWrap
                    text: md.sel ? md.sel.basic.summary : ""
                    font.pixelSize: 12
                    color: Theme.c.onSurfaceVariant
                }
                // instalado?
                Rectangle {
                    x: 16
                    width: parent.width - 32
                    height: 34
                    radius: 8
                    visible: !!(md.sel && md.sel.basic.installed)
                    color: md.sel && md.sel.basic.hasUpdate ? Theme.c.tertiaryContainer : Theme.c.successContainer
                    T {
                        anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        font.pixelSize: 12
                        color: md.sel && md.sel.basic.hasUpdate ? Theme.c.onTertiaryContainer : Theme.c.success
                        text: md.sel ? (md.sel.basic.hasUpdate ? "Instalado, tem versão nova. Escolha abaixo pra atualizar." : "Já instalado" + (md.sel.basic.installedVersion ? " (" + md.sel.basic.installedVersion + ")" : "") + ".") : ""
                    }
                }
                // versão + adicionar
                Column {
                    x: 16
                    width: parent.width - 32
                    spacing: 8
                    T { text: "Versão"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
                    Dropdown {
                        width: parent.width
                        popupWidth: Math.max(width, 380)
                        value: md.selVersion
                        placeholder: md.sel && md.sel.versionsLoading ? "carregando versões..." : "nenhuma versão compatível"
                        options: md.sel ? md.sel.versions.map(function(v, i) {
                            var extra = [];
                            if (v.mcVersions.length) extra.push(v.mcVersions[0]);
                            if (v.loaders.length) extra.push(v.loaders.join("/"));
                            if (v.type !== "release") extra.push(v.type);
                            if (v.installed) extra.push("instalada");
                            return { label: v.name + (extra.length ? "  ·  " + extra.join(" · ") : ""), value: i };
                        }) : []
                        onPicked: (v) => md.selVersion = v
                    }
                    Row {
                        spacing: 8
                        readonly property bool queued: md.sel ? queue.keys.indexOf(md.sel.basic.key) >= 0 : false
                        readonly property var ver: md.sel && md.selVersion >= 0 && md.selVersion < md.sel.versions.length ? md.sel.versions[md.selVersion] : null
                        Btn {
                            primary: true
                            enabledLook: !!parent.ver && !parent.ver.installed
                            text: parent.ver && parent.ver.installed ? "Esta versão já está instalada"
                                 : parent.queued ? "Trocar versão na fila"
                                 : (md.sel && md.sel.basic.installed ? "Atualizar pra esta versão" : "+ Adicionar à fila")
                            onClicked: if (queue.add(md.sel, md.selVersion)) md.toast("Na fila: " + md.sel.basic.name)
                        }
                        Btn { visible: parent.queued; text: "Tirar da fila"; onClicked: queue.remove(md.sel.basic.key) }
                    }
                    T {
                        width: parent.width
                        visible: !!md.sel && !md.sel.versionsLoading && md.sel.versions.length === 0
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                        color: Theme.c.onSurfaceVariant
                        text: md.onlyCompatible ? "Sem versão pra Minecraft " + (md.idata ? md.idata.mcVersion : "") + (md.kind === "mod" && md.idata ? " com " + md.idata.loaderName : "") + "."
                                                : (md.sel && md.sel.basic.provider === "curseforge" ? "O autor só libera download pelo site do CurseForge." : "Sem versões disponíveis.")
                    }
                }
                Flow {
                    x: 16
                    width: parent.width - 32
                    spacing: 6
                    Repeater {
                        model: md.sel ? md.sel.links : []
                        delegate: Btn { required property var modelData; text: modelData.label + " ↗"; onClicked: md.sel.openUrl(modelData.url) }
                    }
                }
                Rectangle { x: 16; width: parent.width - 32; height: 1; color: Theme.c.outlineVariant }
                Text {
                    x: 16
                    width: parent.width - 32
                    textFormat: Text.RichText
                    text: md.sel ? (md.sel.infoLoading ? "carregando descrição..." : md.sel.body) : ""
                    wrapMode: Text.WordWrap
                    color: Theme.c.onSurface
                    linkColor: Theme.c.primary
                    font.family: Theme.font
                    font.pixelSize: 12
                    onLinkActivated: (l) => md.sel.openUrl(l)
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
                }
            }
        }
        Scroll { target: dflick; visible: dflick.visible && dflick.contentHeight > dflick.height }
    }

    // ------------------------------------------------------------ fila
    Rectangle {
        id: qbar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 54
        radius: 12
        visible: queue.count > 0 && queue.stage === ""
        color: Theme.c.secondaryContainer
        Row {
            anchors { left: parent.left; leftMargin: 16; right: qbtns.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 10
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: queue.count + (queue.count === 1 ? " na fila" : " na fila")
                font.bold: true
                color: Theme.c.onSecondaryContainer
            }
            T {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 120
                text: queue.items.map(function(i) { return i.name }).join(", ")
                font.pixelSize: 12
                color: Theme.c.onSecondaryContainer
                opacity: 0.85
            }
        }
        Row {
            id: qbtns
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 8
            Btn { text: "Limpar"; onClicked: queue.clear() }
            Btn { primary: true; text: "Revisar e baixar →"; onClicked: queue.review() }
        }
    }

    // ------------------------------------------------------------ revisão / dependências / download
    Rectangle {
        anchors.fill: parent
        z: 50
        visible: queue.stage !== ""
        color: Theme.c.background
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: rev
            anchors.centerIn: parent
            width: Math.min(parent.width, 760)
            height: Math.min(parent.height, 560)
            radius: 14
            color: Theme.c.surfaceContainer

            Column {
                id: rhead
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                spacing: 6
                T {
                    text: queue.stage === "resolving" ? "Procurando dependências..." : queue.stage === "downloading" ? "Baixando..." : "Confira antes de baixar"
                    font.pixelSize: 20
                    font.bold: true
                }
                T {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: 12
                    color: Theme.c.onSurfaceVariant
                    text: queue.stage === "review" ? "Mods que outros precisam pra funcionar entram sozinhos (marcados como dependência). Desmarque o que não quiser."
                         : (queue.watcher ? (queue.watcher.status || "") : "")
                }
                Bar {
                    visible: queue.stage !== "review"
                    width: parent.width
                    value: queue.watcher ? queue.watcher.progress : -1
                }
            }
            ListView {
                id: rlist
                anchors { left: parent.left; right: parent.right; top: rhead.bottom; bottom: rfoot.top; margins: 20; topMargin: 14; bottomMargin: 12 }
                clip: true
                spacing: 6
                model: queue.items
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: rlist.width - 12
                    height: 54
                    radius: 8
                    color: Theme.c.surfaceContainerHigh
                    opacity: modelData.enabled ? 1 : 0.55
                    Toggle {
                        id: rt
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        on: modelData.enabled
                        onToggled: (v) => queue.setItemEnabled(index, v)
                    }
                    PackIcon { id: ri; anchors { left: rt.right; leftMargin: 12; verticalCenter: parent.verticalCenter } width: 34; height: 34; source: modelData.icon; name: modelData.name }
                    Column {
                        anchors { left: ri.right; leftMargin: 12; right: rtags.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        T { width: parent.width; text: modelData.name; font.bold: true }
                        T {
                            width: parent.width
                            font.pixelSize: 11
                            color: Theme.c.onSurfaceVariant
                            text: modelData.version + (modelData.requiredBy ? "  ·  pedido por " + modelData.requiredBy : "")
                        }
                    }
                    Row {
                        id: rtags
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Tag { visible: modelData.dependency; text: "dependência"; color: Theme.c.tertiaryContainer; fg: Theme.c.onTertiaryContainer }
                        Tag { visible: modelData.maybeInstalled; text: "talvez já instalado" }
                        Tag { text: modelData.provider === "curseforge" ? "CurseForge" : "Modrinth" }
                    }
                }
            }
            Scroll { target: rlist }
            Item {
                id: rfoot
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 }
                height: 42
                Row {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    visible: queue.stage === "review" && queue.items.some(function(i) { return i.kind === "datapack" })
                    T { anchors.verticalCenter: parent.verticalCenter; text: "Data packs vão para"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
                    Dropdown {
                        width: 240
                        value: queue.world
                        placeholder: "nenhum mundo ainda"
                        options: queue.worlds.map(function(w, i) { return { label: w.label, value: i } })
                        onPicked: (v) => queue.world = v
                    }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Btn {
                        visible: queue.stage === "review"
                        text: "← Voltar"
                        onClicked: queue.back()
                    }
                    Btn {
                        visible: queue.stage !== "review" && queue.watcher && queue.watcher.canAbort
                        text: "Cancelar"
                        onClicked: queue.watcher.abort()
                    }
                    Btn {
                        visible: queue.stage === "review"
                        primary: true
                        big: true
                        readonly property int n: queue.items.filter(function(i) { return i.enabled }).length
                        enabledLook: n > 0
                        text: "Baixar " + n + (n === 1 ? " arquivo" : " arquivos")
                        onClicked: queue.confirm()
                    }
                }
            }
        }
    }
}
