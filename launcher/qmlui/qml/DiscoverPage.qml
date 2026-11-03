// Tela "Descobrir": modpacks do Modrinth e do CurseForge (busca, filtros, cartões, página do modpack e Instalar).
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: page
    property alias search: sm
    property alias projectPage: projPage
    property var project: null          // ProjectInfo aberto (null = grade)
    signal back()
    signal openInstance(string id)
    signal goTab(int index)
    signal toast(string msg)

    readonly property var palettes: [
        [Theme.c.primaryContainer, Theme.c.primary],
        [Theme.c.tertiaryContainer, Theme.c.tertiary],
        [Theme.c.successContainer, Theme.c.success],
        [Theme.c.secondaryContainer, Theme.c.secondary]
    ]
    function palFor(name) {
        var h = 0;
        for (var i = 0; i < (name || "").length; i++) h = (h * 31 + name.charCodeAt(i)) % 9973;
        return palettes[h % palettes.length];
    }
    function openRow(row) {
        project = sm.open(row);
    }
    function closeProject() { project = null; grid.forceActiveFocus(); }

    property bool started: false
    onVisibleChanged: if (visible) {
        if (!started) { started = true; sm.loadMcVersions(); sm.search(); }
        else sm.refreshInstalled();
        if (!project) searchField.input.forceActiveFocus();
    }
    Keys.onEscapePressed: project ? closeProject() : page.back()

    SearchModel {
        id: sm
        kind: "modpack"
        provider: "modrinth"
        onFiltersChanged: debounce.restart()
    }
    Timer { id: debounce; interval: 350; onTriggered: if (page.started) sm.search() }
    Connections {
        target: Installs
        function onInstalled(id, name) { sm.refreshInstalled() }
    }

    // ------------------------------------------------------------ topo (mesmo da Biblioteca)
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
        Repeater {
            model: ["Biblioteca", "Descobrir", "Skins", "Configurações"]
            delegate: Item {
                required property var modelData
                required property int index
                width: navT.implicitWidth
                height: 40
                T {
                    id: navT
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData
                    color: index === 1 || navMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                }
                Rectangle {
                    visible: index === 1
                    anchors { left: navT.left; right: navT.right; top: navT.bottom; topMargin: 3 }
                    height: 2
                    color: Theme.c.primary
                }
                MouseArea {
                    id: navMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: index === 1 ? page.closeProject() : page.goTab(index)
                }
            }
        }
    }

    // ------------------------------------------------------------ grade de modpacks
    Item {
        id: browse
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 10; bottomMargin: 26 + 12 }
        visible: opacity > 0
        opacity: page.project ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Row {
            id: titleRow
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 40
            spacing: 14
            T { text: "Modpacks"; font.pixelSize: 24; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
            T {
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3
                text: "prontos pra jogar, com tudo instalado e configurado"
                color: Theme.c.onSurfaceVariant
                font.pixelSize: 12
            }
        }
        Segmented {
            anchors { right: parent.right; verticalCenter: titleRow.verticalCenter }
            options: ["Modrinth", "CurseForge"]
            current: sm.provider === "curseforge" ? 1 : 0
            onPicked: (i) => sm.provider = i === 1 ? "curseforge" : "modrinth"
        }

        Row {
            id: filters
            anchors { left: parent.left; right: parent.right; top: titleRow.bottom; topMargin: 12 }
            spacing: 8
            Field {
                id: searchField
                width: Math.max(220, filters.width - verDd.width - ldDd.width - catDd.width - sortDd.width - 4 * 8)
                placeholder: "Buscar modpacks... (ex.: All the Mods, Cobblemon, Create)"
                onTextChanged: sm.query = text
                Keys.onEscapePressed: text = ""
                Keys.onDownPressed: grid.forceActiveFocus()
            }
            Dropdown {
                id: verDd
                width: 150
                label: "Versão"
                value: sm.mcVersion
                options: [{ label: "Todas", value: "" }].concat(sm.mcVersions.map(function(v) { return { label: v, value: v } }))
                onPicked: (v) => sm.mcVersion = v
            }
            Dropdown {
                id: ldDd
                width: 160
                label: "Loader"
                value: sm.loader
                options: [{ label: "Todos", value: "" }, { label: "NeoForge", value: "neoforge" }, { label: "Forge", value: "forge" },
                          { label: "Fabric", value: "fabric" }, { label: "Quilt", value: "quilt" }]
                onPicked: (v) => sm.loader = v
            }
            Dropdown {
                id: catDd
                width: 190
                label: "Tema"
                value: sm.category
                options: [{ label: "Todos", value: "" }].concat(sm.categories.map(function(c) { return { label: c.label, value: c.id } }))
                onPicked: (v) => sm.category = v
            }
            Dropdown {
                id: sortDd
                width: 190
                label: "Ordem"
                value: sm.sort
                options: sm.sortOptions.map(function(o, i) { return { label: o.label, value: i } })
                onPicked: (v) => sm.sort = v
            }
        }

        GridView {
            id: grid
            anchors { left: parent.left; right: parent.right; top: filters.bottom; topMargin: 16; bottom: parent.bottom; rightMargin: -14 }
            clip: true
            model: sm
            readonly property int cols: Math.max(2, Math.floor((width) / 300))
            cellWidth: Math.floor(width / cols)
            cellHeight: Math.round((cellWidth - 14) * 0.5) + 150
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 600
            keyNavigationEnabled: true
            onContentYChanged: if (contentY + height > contentHeight - cellHeight * 1.5 && sm.canLoadMore) sm.loadMore()
            onCountChanged: if (count > 0 && contentHeight < height + cellHeight && sm.canLoadMore) sm.loadMore()
            Keys.onReturnPressed: if (currentIndex >= 0) page.openRow(currentIndex)
            delegate: PackCard {
                required property int index
                required property var model
                width: grid.cellWidth
                height: grid.cellHeight
                d: model
                pal: page.palFor(model.name)
                onOpen: page.openRow(index)
            }
            footer: Item {
                width: grid.width
                height: sm.loading && grid.count > 0 ? 60 : 10
                Bar { visible: sm.loading && grid.count > 0; anchors.centerIn: parent; width: 180 }
            }
        }
        Scroll { target: grid; anchors.rightMargin: -14 }

        // carregando / vazio / erro
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; top: filters.bottom; topMargin: 90 }
            spacing: 12
            visible: grid.count === 0
            Bar { visible: sm.loading; width: 220; anchors.horizontalCenter: parent.horizontalCenter }
            T {
                anchors.horizontalCenter: parent.horizontalCenter
                text: sm.loading ? "Procurando no " + (sm.provider === "curseforge" ? "CurseForge" : "Modrinth") + "..."
                     : sm.error !== "" ? sm.error : "Nada encontrado com esses filtros."
                font.pixelSize: 14
                color: sm.error !== "" ? Theme.c.error : Theme.c.onSurfaceVariant
            }
            Btn {
                visible: !sm.loading
                anchors.horizontalCenter: parent.horizontalCenter
                text: sm.error !== "" ? "Tentar de novo" : "Limpar filtros"
                onClicked: {
                    if (sm.error === "") { searchField.text = ""; sm.mcVersion = ""; sm.loader = ""; sm.category = ""; }
                    sm.search();
                }
            }
        }
    }

    // ------------------------------------------------------------ página do modpack
    ProjectPage {
        id: projPage
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 10; bottomMargin: 26 + 12 }
        visible: opacity > 0
        opacity: page.project ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        project: page.project
        pal: page.project ? page.palFor(page.project.basic.name) : page.palettes[0]
        onClose: page.closeProject()
        onOpenInstance: (id) => page.openInstance(id)
        onToast: (m) => page.toast(m)
    }
}
