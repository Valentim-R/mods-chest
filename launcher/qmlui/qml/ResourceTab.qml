// Aba de lista (Mods / Shaders / Resource packs): busca, ligar/desligar, remover com confirmação, abrir pasta.
import QtQuick

Item {
    id: tab
    property var list                    // ResourceListModel (vem do InstanceData)
    property string kind: "mods"         // mods | shaders | resourcepacks
    property string noun: "mod"          // pra textos: "mod", "shader", "pack"
    property string nounPlural: "mods"
    property string emptyHint: ""
    property bool showIcons: true
    property var idata: null             // [descobrir] InstanceData (só na aba mods: atualizações)
    property var targets: []             // data packs: onde ficam (mundos / pasta global) [{label, dir}]
    property int target: -1
    signal pickTarget(int index)
    readonly property var upW: idata ? idata.updateWatcher : null
    readonly property var apW: idata ? idata.applyWatcher : null
    readonly property int updates: idata ? idata.updateCount : 0
    signal openFolder()
    signal download()
    signal checkUpdates()

    property string confirmFile: ""
    onVisibleChanged: confirmFile = ""
    onTargetChanged: confirmFile = ""

    // ------------------------------------------------ barra de ferramentas
    Flow {
        id: bar
        anchors { left: parent.left; top: parent.top; right: folder.left; rightMargin: 8 }
        spacing: 8
        Field {
            id: search
            width: tab.targets.length && bar.width < 610 ? bar.width - worldSelector.width - bar.spacing
                  : Math.min(290, Math.max(164, bar.width - (tab.targets.length ? 448 : 380)))
            placeholder: width < 194 ? "Buscar..." : "Buscar nos " + tab.nounPlural + "..."
            Component.onCompleted: if (tab.list) text = tab.list.filter
            onTextChanged: { tab.confirmFile = ""; if (tab.list) tab.list.filter = text }
            Keys.onEscapePressed: text = ""
        }
        Dropdown {
            id: worldSelector
            visible: tab.targets.length > 0
            width: 214
            label: "Mundo"
            value: tab.target
            options: tab.targets.map(function(w, i) { return { label: w.label, value: i } })
            onPicked: (v) => tab.pickTarget(v)
        }
        Btn { primary: true; icon: "criar"; text: "Baixar " + tab.nounPlural; onClicked: tab.download() }
        Btn { visible: tab.kind === "mods" && !tab.upW && !tab.apW; text: "Ver atualizações"; onClicked: tab.checkUpdates() }
        Btn {
            visible: tab.kind === "mods" && tab.updates > 0 && !tab.upW && !tab.apW
            tone: "alternate"
            text: "Atualizar tudo (" + tab.updates + ")"
            onClicked: tab.idata.updateAll()
        }
        // progresso da checagem / da atualização, na própria barra
        Rectangle {
            visible: !!(tab.upW || tab.apW)
            readonly property var w: tab.apW || tab.upW
            width: Math.min(310, bar.width)
            height: 44
            radius: 0
            color: Theme.c.surfaceContainer
            Column {
                anchors { left: parent.left; leftMargin: 12; right: upCancel.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 4
                T {
                    width: parent.width
                    font.pixelSize: 11
                    text: parent.parent.w ? (parent.parent.w.status || parent.parent.w.title) + (parent.parent.w.progress >= 0 ? "  " + Math.round(parent.parent.w.progress * 100) + "%" : "") : ""
                }
                Bar { width: parent.width; height: 4; value: parent.parent.w ? parent.parent.w.progress : -1 }
            }
            T {
                id: upCancel
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Cancelar"
                font.pixelSize: 11
                color: cma.containsMouse ? Theme.c.error : Theme.c.onSurfaceVariant
                visible: !!parent.w && parent.w.canAbort
                MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.w.abort() }
            }
        }
    }
    Row {
        id: folder
        anchors { right: parent.right; top: parent.top }
        spacing: 12
        T {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.c.onSurfaceVariant
            visible: tab.width > 970
            width: Math.min(implicitWidth, 170)
            font.pixelSize: 14
            text: !tab.list ? "" : (tab.list.filter !== "" ? tab.list.count + " de " + tab.list.total + "  ·  " : "")
                  + tab.list.total + " " + (tab.list.total === 1 ? tab.noun : tab.nounPlural)
                  + (tab.list.total - tab.list.enabledCount > 0 ? "  ·  " + (tab.list.total - tab.list.enabledCount) + " desligado" + (tab.list.total - tab.list.enabledCount === 1 ? "" : "s") : "")
                  + (tab.idata && tab.idata.updatesCheckedText ? "  ·  " + tab.idata.updatesCheckedText : "")
        }
        Btn { text: "Abrir pasta"; onClicked: tab.openFolder() }
    }

    // ------------------------------------------------ lista em 2 colunas
    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        rightMargin: 0
        clip: true
        model: tab.list
        cellWidth: Math.floor(width / (width > 1120 && tab.kind !== "mods" ? 2 : 1))
        cellHeight: 96
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true

        delegate: Item {
            id: row
            required property int index
            required property string name
            required property string version
            required property string fileName
            required property bool isEnabled
            required property string icon
            required property string issues
            required property bool activeInGame
            required property string description
            required property string authors
            required property string updateTo
            readonly property bool asking: fileName !== "" && tab.confirmFile === fileName
            width: grid.cellWidth
            height: grid.cellHeight

            PixelBox {
                id: card
                anchors { fill: parent; rightMargin: grid.cellWidth < grid.width && row.index % 2 === 0 ? 8 : 0; bottomMargin: 8 }
                tone: row.asking ? "warning" : "card"
                hot: rowMa.containsMouse

                MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true }

                PackIcon {
                    id: ic
                    visible: tab.showIcons && !row.asking
                    anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                    width: 52; height: 52
                    source: row.icon
                    name: row.name
                    opacity: row.isEnabled ? 1 : 0.45
                }
                Column {
                    visible: !row.asking
                    anchors {
                        left: tab.showIcons ? ic.right : parent.left; leftMargin: 16
                        right: tags.left; rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 2
                    T {
                        width: parent.width
                        text: row.name
                        font.pixelSize: 17; font.weight: Font.DemiBold
                        color: row.isEnabled ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                    }
                    T {
                        width: parent.width
                        font.pixelSize: 14
                        color: Theme.c.onSurfaceVariant
                        text: {
                            var p = [];
                            if (row.version) p.push(row.updateTo !== "" ? row.version + " → " + row.updateTo : row.version);
                            else if (row.updateTo !== "") p.push("nova: " + row.updateTo);
                            if (!row.isEnabled) p.push("desligado");
                            if (tab.kind === "mods" && row.authors) p.push(row.authors);
                            if (tab.kind !== "mods" && row.description) p.push(row.description);
                            if (p.length === 0) p.push(tab.kind === "shaders" ? (/\.zip$/i.test(row.fileName) ? "arquivo .zip" : "pasta") : row.fileName);
                            return p.join("  ·  ");
                        }
                    }
                }
                Row {
                    id: tags
                    visible: !row.asking
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 10
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.activeInGame && (card.width > 750 || (!row.issues && !row.updateTo))
                        text: "ativo no jogo"
                        color: Theme.c.successContainer
                        fg: Theme.c.success
                    }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !!row.issues
                        text: "incompatível?"
                        color: Theme.c.errorContainer
                        fg: Theme.c.error
                    }
                    Btn {
                        visible: !!row.updateTo && !!tab.idata
                        enabledLook: !tab.apW
                        tone: "alternate"
                        text: "Atualizar"
                        onClicked: tab.idata.updateMod(row.index)
                    }
                    Toggle {
                        Accessible.name: "Ativar " + row.name
                        on: row.isEnabled
                        onToggled: v => tab.list.setEnabled(row.index, v)
                    }
                    Btn {
                        icon: "excluir"
                        Accessible.name: "Remover " + row.name
                        onClicked: tab.confirmFile = row.fileName
                    }
                }
                T {
                    visible: row.asking
                    anchors { left: parent.left; leftMargin: 16; right: confirmation.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: "Mover “" + row.name + "” para a lixeira?"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Row {
                    id: confirmation
                    visible: row.asking
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 10
                    Btn { text: "Cancelar"; onClicked: tab.confirmFile = "" }
                    Btn {
                        text: "Remover"; danger: true
                        onClicked: { tab.confirmFile = ""; tab.list.remove(row.index) }
                    }
                }
            }
        }
    }
    Scroll { target: grid }

    // vazio
    Column {
        visible: tab.list && tab.list.count === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: bar.bottom; topMargin: 60 }
        spacing: 8
        T {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tab.list && tab.list.filter !== "" ? "Nada encontrado para \"" + tab.list.filter + "\"" : "Nenhum " + tab.noun + " aqui ainda"
            font.pixelSize: 15
        }
        T {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !(tab.list && tab.list.filter !== "")
            text: tab.emptyHint
            color: Theme.c.onSurfaceVariant
            font.pixelSize: 12
        }
    }
}
