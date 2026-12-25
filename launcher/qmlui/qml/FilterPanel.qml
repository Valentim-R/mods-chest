import QtQuick

Rectangle {
    id: panel
    required property var search
    property bool expanded: false
    color: Theme.c.field
    Rectangle { width: 3; height: parent.height; color: Theme.c.outlineVariant }

    function clearFilters() {
        search.provider = search.kind === "mod" ? "modrinth" : "all"
        search.hideInstalled = false
        search.mcVersion = ""
        search.loader = ""
        search.category = ""
        resetScroll()
    }

    function resetScroll() {
        expanded = false
        scroll.fromBottom = -1
        scroll.contentY = 0
    }

    PixelTitle { x: 26; y: 31; text: "Filtros" }
    T {
        anchors { right: parent.right; rightMargin: 28 }
        y: 37
        text: "Limpar"
        font.pixelSize: 15; font.weight: Font.DemiBold
        color: Theme.c.primary
        MouseArea {
            anchors.fill: parent; anchors.margins: -10
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.clearFilters()
        }
    }
    component Heading: T {
        width: parent.width
        height: 52
        topPadding: 22
        font.pixelSize: 17; font.weight: Font.DemiBold
    }
    Flickable {
        id: scroll
        anchors { fill: parent; topMargin: 84; bottomMargin: 10; leftMargin: 26; rightMargin: 16 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: choices.height + 18
        // a Fonte fica embaixo das categorias: quando a lista muda de tamanho, ela continua no mesmo lugar da tela
        property real fromBottom: -1
        function hold() { fromBottom = contentHeight - contentY }
        function keep() {
            if (fromBottom >= 0)
                contentY = Math.max(0, Math.min(contentHeight - height, contentHeight - fromBottom))
        }
        onContentHeightChanged: Qt.callLater(keep)
        onMovementStarted: fromBottom = -1
        Column {
            id: choices
            width: scroll.width
            topPadding: 16
            FilterCheck {
                width: choices.width
                visible: panel.search.kind === "modpack"
                label: "Ocultar instalados"
                checked: panel.search.hideInstalled
                onClicked: panel.search.hideInstalled = !checked
            }
            Heading { text: "Versão do Minecraft" }
            Repeater {
                model: panel.expanded ? panel.search.mcVersions : panel.search.mcVersions.slice(0, 6)
                FilterCheck {
                    required property string modelData
                    width: choices.width
                    label: modelData
                    checked: panel.search.mcVersion === modelData
                    onClicked: panel.search.mcVersion = checked ? "" : modelData
                }
            }
            T {
                visible: panel.search.mcVersions.length > 6
                text: panel.expanded ? "Ver menos" : "Ver mais"
                leftPadding: 34; height: 32; verticalAlignment: Text.AlignVCenter
                color: Theme.c.primary; font.pixelSize: 15
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { scroll.fromBottom = -1; panel.expanded = !panel.expanded }
                }
            }
            Heading { text: "Carregador" }
            Repeater {
                model: ["Fabric", "Forge", "NeoForge", "Quilt"]
                FilterCheck {
                    required property string modelData
                    width: choices.width
                    icon: modelData.toLowerCase()
                    label: modelData
                    checked: panel.search.loader === icon
                    onClicked: panel.search.loader = checked ? "" : icon
                }
            }
            Heading { text: "Categoria" }
            Repeater {
                model: panel.search.categories
                FilterCheck {
                    required property var modelData
                    width: choices.width
                    label: modelData.label
                    checked: panel.search.category === modelData.id
                    onClicked: panel.search.category = checked ? "" : modelData.id
                }
            }
            Heading { text: "Fonte" }
            Repeater {
                model: ["Modrinth", "CurseForge"]
                FilterCheck {
                    required property string modelData
                    width: choices.width
                    label: modelData
                    readonly property string site: modelData.toLowerCase()
                    checked: panel.search.provider === "all" || panel.search.provider === site
                    onClicked: {
                        scroll.hold()
                        if (panel.search.kind === "mod") panel.search.provider = site
                        else if (!checked) panel.search.provider = "all"
                        else if (panel.search.provider === "all")
                            panel.search.provider = site === "modrinth" ? "curseforge" : "modrinth"
                    }
                }
            }
        }
    }
    Scroll { target: scroll; anchors.rightMargin: -10 }
}
