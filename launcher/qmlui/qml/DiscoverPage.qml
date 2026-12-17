import QtQuick
import PrismFork

FocusScope {
    id: page
    property alias search: sm
    property alias projectPage: projPage
    property var project: null          // ProjectInfo aberto (null = lista)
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
        let h = 0;
        for (let i = 0; i < (name || "").length; i++) h = (h * 31 + name.charCodeAt(i)) % 9973;
        return palettes[h % palettes.length];
    }
    property bool filtersOpen: false
    property bool started: false

    function openRow(row) {
        if (row < 0 || row >= list.count) return
        list.currentIndex = row
        project = sm.open(row)
        if (project) {
            projPage.sources = project.basic.sources
            projPage.forceActiveFocus()
        }
    }
    function closeProject() {
        project = null
        list.forceActiveFocus()
    }
    function start() {
        sm.refreshInstalled()
        if (!started) {
            started = true
            sm.loadMcVersions()
            sm.search()
        }
        if (!project) input.forceActiveFocus()
    }
    Component.onCompleted: if (visible && !started) start()
    onVisibleChanged: if (visible) start()
    Keys.onEscapePressed: {
        if (project) closeProject()
        else if (filtersOpen) filtersOpen = false
        else back()
    }
    SearchModel {
        id: sm
        kind: "modpack"
        provider: "all"
        onFiltersChanged: if (page.started) debounce.restart()
        onStateChanged: {
            if (canLoadMore) Qt.callLater(list.checkMore)
            if (page.project) projPage.sources = sm.sourcesFor(page.project.basic.key)
        }
    }
    Timer { id: debounce; interval: 350; onTriggered: sm.search() }
    Connections {
        target: Installs
        function onInstalled(id, name) { sm.refreshInstalled() }
    }
    FilterPanel {
        id: panel
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: Math.min(320, Math.max(250, page.width - 700))
        visible: page.filtersOpen && !page.project
        search: sm
    }
    Item {
        id: browse
        visible: !page.project
        readonly property int inset: page.width < 1050 ? 16 : 32
        anchors { fill: parent; leftMargin: inset; rightMargin: inset + (page.filtersOpen ? panel.width : 0); bottomMargin: 16 }
        T { y: 25; text: "Explorar"; font.pixelSize: 40; font.weight: Font.DemiBold }
        Row {
            anchors { right: parent.right; top: parent.top; topMargin: 33 }
            visible: sm.warning !== ""
            spacing: 12
            T {
                anchors.verticalCenter: parent.verticalCenter
                text: sm.warning
                color: "#B1BDB7"
            }
            Btn { text: "Tentar de novo"; onClicked: sm.retry() }
        }
        Item {
            id: field
            anchors { left: parent.left; right: toggle.left; rightMargin: 12 }
            y: 105; height: 56
            PixelBox { anchors.fill: parent; tone: "field"; hot: input.activeFocus }
            PixelIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "buscar-branco" }
            TextInput {
                id: input
                anchors { left: parent.left; leftMargin: 54; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                clip: true
                font.family: Theme.font; font.pixelSize: 17
                color: "#EFF1EA"; selectionColor: "#513980"
                onTextChanged: sm.query = text
                Keys.onDownPressed: {
                    if (list.currentIndex < 0 && list.count) list.currentIndex = 0
                    list.forceActiveFocus()
                }
            }
            T {
                anchors.fill: input; visible: !input.text
                text: "Buscar modpacks"; color: "#B1BDB7"; font.pixelSize: 17
            }
            TapHandler { onTapped: input.forceActiveFocus() }
        }
        MouseArea {
            id: toggle
            anchors.right: parent.right
            y: field.y; height: field.height; width: 160
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: page.filtersOpen = !page.filtersOpen
            PixelBox { anchors.fill: parent; hot: toggle.containsMouse; down: toggle.pressed }
            Row {
                anchors.centerIn: parent; spacing: 8
                PixelIcon { name: page.filtersOpen ? "fechar-branco" : "filtros-branco" }
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.filtersOpen ? "Ocultar" : "Filtros"
                    font.pixelSize: 17; font.weight: Font.DemiBold
                }
            }
        }
        T {
            y: 184
            text: list.count === 1 ? "1 carregado" : list.count + " carregados"
            font.pixelSize: 17; font.weight: Font.DemiBold
        }
        Dropdown {
            anchors.right: parent.right
            y: 174; width: 270; height: 42
            value: sm.sort
            options: sm.sortOptions.map(function(o, i) { return { label: o.label, value: i } })
            onPicked: (v) => sm.sort = v
        }
        ListView {
            id: list
            anchors { fill: parent; topMargin: 227 }
            clip: true
            model: sm
            spacing: 11
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: true
            function checkMore() {
                if (page.visible && !page.project && !debounce.running && sm.canLoadMore &&
                        (!count || contentY - originY + height >= contentHeight - 210))
                    sm.loadMore()
            }
            onVisibleChanged: if (visible) Qt.callLater(checkMore)
            onHeightChanged: Qt.callLater(checkMore)
            onContentYChanged: Qt.callLater(checkMore)
            onContentHeightChanged: Qt.callLater(checkMore)
            Keys.onReturnPressed: page.openRow(currentIndex)
            Keys.onEnterPressed: page.openRow(currentIndex)
            delegate: PackCard {
                required property int index
                required property var model
                width: list.width; height: implicitHeight
                d: model
                selected: list.activeFocus && list.currentIndex === index
                onOpen: page.openRow(index)
            }
            footer: Item {
                width: list.width; height: list.count && sm.loading ? 52 : 0
                Bar { anchors.centerIn: parent; width: 180; visible: parent.height > 0 }
            }
        }
        Scroll { target: list; anchors.rightMargin: -10 }
        Column {
            anchors.centerIn: list
            width: list.width; spacing: 12
            visible: list.count === 0
            Bar { visible: sm.loading; width: 220; anchors.horizontalCenter: parent.horizontalCenter }
            T {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: sm.loading ? "Procurando modpacks..." : sm.error || "Nada encontrado com esses filtros."
                font.pixelSize: 14
                color: sm.error ? Theme.c.error : "#B1BDB7"
            }
            Btn {
                visible: !sm.loading
                anchors.horizontalCenter: parent.horizontalCenter
                text: sm.error ? "Tentar de novo" : "Limpar filtros"
                onClicked: {
                    if (!sm.error) { input.clear(); panel.clearFilters() }
                    debounce.stop()
                    sm.search()
                }
            }
        }
    }
    ProjectPage {
        id: projPage
        anchors { fill: parent; margins: 24 }
        visible: !!page.project
        project: page.project
        pal: page.project ? page.palFor(page.project.basic.name) : page.palettes[0]
        onSourcePicked: (source) => {
            const next = sm.openSource(page.project.basic.key, source)
            if (next) page.project = next
        }
        onClose: page.closeProject()
        onOpenInstance: (id) => page.openInstance(id)
        onToast: (m) => page.toast(m)
    }
}
