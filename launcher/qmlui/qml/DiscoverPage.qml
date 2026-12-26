import QtQuick
import PrismFork

FocusScope {
    id: page
    property alias search: sm
    property alias projectPage: projPage
    property var project: null          // ProjectInfo aberto (null = lista)
    signal back()
    signal createInstance()
    signal openInstance(string id)
    signal goTab(int index)
    signal toast(string msg)

    property bool filtersOpen: false
    property bool started: false

    readonly property bool isMod: sm.kind === "mod"
    // A busca global combina fontes para modpacks. Para mods, o motor aceita uma por vez.
    property string packSource: "all"
    property string modSource: "modrinth"
    function switchKind(kind) {
        if (kind === sm.kind) return
        if (isMod) modSource = sm.provider
        else packSource = sm.provider
        sm.kind = kind
        sm.provider = kind === "mod" ? modSource : packSource
        sm.sort = 0
        panel.resetScroll()
        debounce.stop()
        sm.search()
        list.positionViewAtBeginning()
        input.forceActiveFocus()
    }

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
        if (projPage.busy) return
        project = null
        sm.instanceId = ""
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
        if (project) projPage.goBack()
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
        readonly property int inset: page.Window.window?.pageInset ?? 32
        anchors { fill: parent; leftMargin: inset; rightMargin: inset + (page.filtersOpen ? panel.width : 0); bottomMargin: 16 }
        T { id: title; pageTitle: true; text: "Explorar" }
        Segmented {
            anchors { right: parent.right; verticalCenter: title.verticalCenter }
            navigation: true
            width: 310
            options: ["Modpacks", "Mods"]
            current: sm.kind === "mod" ? 1 : 0
            onPicked: i => page.switchKind(i ? "mod" : "modpack")
        }
        Row {
            id: warningRow
            y: title.y + title.height + 16
            visible: sm.warning !== ""
            spacing: 12
            T {
                anchors.verticalCenter: parent.verticalCenter
                width: browse.width - retry.width - parent.spacing
                text: sm.warning
                color: Theme.c.onSurfaceVariant
            }
            Btn { id: retry; text: "Tentar de novo"; onClicked: sm.retry() }
        }
        Item {
            id: field
            anchors { left: parent.left; right: toggle.left; rightMargin: 12 }
            y: warningRow.y + (warningRow.visible ? warningRow.height + 8 : 6); height: 56
            PixelBox { anchors.fill: parent; tone: "field"; hot: input.activeFocus }
            PixelIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "buscar-branco" }
            TextInput {
                id: input
                anchors { left: parent.left; leftMargin: 54; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                clip: true
                font.family: Theme.font; font.pixelSize: 17
                color: Theme.c.onSurface; selectionColor: Theme.c.checkFill
                onTextChanged: sm.query = text
                Keys.onDownPressed: {
                    if (list.currentIndex < 0 && list.count) list.currentIndex = 0
                    list.forceActiveFocus()
                }
            }
            T {
                anchors.fill: input; visible: !input.text
                text: page.isMod ? "Buscar mods" : "Buscar modpacks"; color: Theme.c.onSurfaceVariant; font.pixelSize: 17
            }
            TapHandler { onTapped: input.forceActiveFocus() }
        }
        MouseArea {
            id: toggle
            anchors.right: parent.right
            y: field.y; height: field.height; width: 160
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: page.filtersOpen = !page.filtersOpen
            PixelBox { anchors.fill: parent; tone: page.filtersOpen ? "primary" : "control"; hot: toggle.containsMouse; down: toggle.pressed }
            Row {
                anchors.centerIn: parent; spacing: 8
                PixelIcon { name: page.filtersOpen ? "fechar-branco" : "filtros-branco"; tint: page.filtersOpen ? Theme.c.onAction : Theme.c.onControl }
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.filtersOpen ? "Ocultar" : "Filtros"
                    color: page.filtersOpen ? Theme.c.onAction : Theme.c.onControl
                    font.pixelSize: 17; font.weight: Font.DemiBold
                }
            }
        }
        T {
            y: field.y + 79
            text: list.count === 1 ? "1 resultado" : list.count + " resultados"
            font.pixelSize: 17; font.weight: Font.DemiBold
        }
        Dropdown {
            anchors.right: parent.right
            y: field.y + 69; width: 270; height: 42
            value: sm.sort
            options: sm.sortOptions.map(function(o, i) { return { label: o.label, value: i } })
            onPicked: (v) => sm.sort = v
        }
        ListView {
            id: list
            anchors { fill: parent; topMargin: field.y + 122 }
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
                isMod: page.isMod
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
                text: sm.loading ? (page.isMod ? "Procurando mods..." : "Procurando modpacks...") : sm.error || "Nada encontrado com esses filtros."
                font.pixelSize: 14
                color: sm.error ? Theme.c.error : Theme.c.onSurfaceVariant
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
        anchors { fill: parent; leftMargin: page.width < 902 ? 16 : 32; rightMargin: anchors.leftMargin; topMargin: page.height < 748 ? 14 : 24; bottomMargin: anchors.topMargin }
        visible: !!page.project
        project: page.project
        onCreateInstance: page.createInstance()
        onSourcePicked: (source) => {
            const next = sm.openSource(page.project.basic.key, source)
            if (next) page.project = next
        }
        onClose: page.closeProject()
        onOpenInstance: (id) => page.openInstance(id)
        onToast: (m) => page.toast(m)
    }
}
