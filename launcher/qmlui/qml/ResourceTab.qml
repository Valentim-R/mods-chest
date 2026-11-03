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

    property int confirmRow: -1

    // ------------------------------------------------ barra de ferramentas
    Row {
        id: bar
        anchors { left: parent.left; top: parent.top }
        spacing: 8
        Field {
            id: search
            width: 260
            placeholder: "Buscar nos " + tab.nounPlural + "..."
            onTextChanged: { tab.confirmRow = -1; if (tab.list) tab.list.filter = text }
            Keys.onEscapePressed: text = ""
        }
        Dropdown {
            visible: tab.targets.length > 0
            width: 250
            label: "Mundo"
            value: tab.target
            options: tab.targets.map(function(w, i) { return { label: w.label, value: i } })
            onPicked: (v) => tab.pickTarget(v)
        }
        Btn { text: "+ Baixar " + tab.nounPlural; onClicked: tab.download() }
        Btn { visible: tab.kind === "mods" && !tab.upW && !tab.apW; text: "Procurar atualizações"; onClicked: tab.checkUpdates() }
        Btn {
            visible: tab.kind === "mods" && tab.updates > 0 && !tab.upW && !tab.apW
            primary: true
            text: "Atualizar tudo (" + tab.updates + ")"
            onClicked: tab.idata.updateAll()
        }
        // progresso da checagem / da atualização, na própria barra
        Rectangle {
            visible: !!(tab.upW || tab.apW)
            readonly property var w: tab.apW || tab.upW
            width: 380
            height: 34
            radius: 8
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
        anchors { right: parent.right; verticalCenter: bar.verticalCenter }
        spacing: 12
        T {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.c.onSurfaceVariant
            font.pixelSize: 11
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
        cellWidth: Math.floor(width / 2)
        cellHeight: 62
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
            readonly property bool asking: tab.confirmRow === index
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                id: card
                anchors { fill: parent; rightMargin: 8; bottomMargin: 8 }
                radius: 8
                color: row.asking ? Theme.c.errorContainer : (rowMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)

                MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true }

                Toggle {
                    id: sw
                    visible: !row.asking
                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    on: row.isEnabled
                    onToggled: (v) => tab.list.setEnabled(row.index, v)
                }
                PackIcon {
                    id: ic
                    visible: tab.showIcons && !row.asking
                    anchors { left: sw.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 34; height: 34
                    source: row.icon
                    name: row.name
                    opacity: row.isEnabled ? 1 : 0.45
                }
                Column {
                    visible: !row.asking
                    anchors {
                        left: tab.showIcons ? ic.right : sw.right; leftMargin: 12
                        right: tags.left; rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 2
                    T {
                        width: parent.width
                        text: row.name
                        font.bold: true
                        color: row.isEnabled ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                    }
                    T {
                        width: parent.width
                        font.pixelSize: 11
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
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.updateTo !== "" && !rowMa.containsMouse && !delMa.containsMouse && !updMa.containsMouse
                        text: "atualização"
                        color: Theme.c.tertiaryContainer
                        fg: Theme.c.onTertiaryContainer
                    }
                    // atualizar só este: aparece com o mouse em cima
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.updateTo !== "" && !tab.apW && (rowMa.containsMouse || delMa.containsMouse || updMa.containsMouse)
                        width: updText.implicitWidth + 16
                        height: 24
                        radius: 6
                        color: updMa.containsMouse ? Theme.c.onPrimaryContainer : Theme.c.primary
                        T { id: updText; anchors.centerIn: parent; text: "Atualizar"; font.pixelSize: 11; font.bold: true; color: Theme.c.onPrimary }
                        MouseArea { id: updMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.idata.updateMod(row.index) }
                    }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.activeInGame && !rowMa.containsMouse && !delMa.containsMouse
                        text: "ativo no jogo"
                        color: Theme.c.successContainer
                        fg: Theme.c.success
                    }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.issues !== "" && !rowMa.containsMouse && !delMa.containsMouse
                        text: "incompatível?"
                        color: Theme.c.errorContainer
                        fg: Theme.c.error
                    }
                    // remover: só aparece com o mouse em cima
                    Rectangle {
                        id: del
                        anchors.verticalCenter: parent.verticalCenter
                        visible: rowMa.containsMouse || delMa.containsMouse
                        width: delText.implicitWidth + 16
                        height: 24
                        radius: 6
                        color: delMa.containsMouse ? Theme.c.errorContainer : Theme.c.surfaceContainerHighest
                        T { id: delText; anchors.centerIn: parent; text: "Remover"; font.pixelSize: 11; color: delMa.containsMouse ? Theme.c.error : Theme.c.onSurfaceVariant }
                        MouseArea { id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.confirmRow = row.index }
                    }
                }

                // confirmação na própria linha
                Row {
                    visible: row.asking
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    T { text: "Remover"; color: Theme.c.onErrorContainer; anchors.verticalCenter: parent.verticalCenter }
                    T {
                        width: Math.min(implicitWidth, card.width - 330)
                        text: row.name; font.bold: true; color: Theme.c.onErrorContainer
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    T { text: "? Vai pra lixeira."; color: Theme.c.onErrorContainer; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    visible: row.asking
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Rectangle {
                        width: yesText.implicitWidth + 18; height: 26; radius: 6
                        color: yesMa.containsMouse ? Theme.c.onErrorContainer : Theme.c.error
                        T { id: yesText; anchors.centerIn: parent; text: "Remover"; font.pixelSize: 11; font.bold: true; color: Theme.c.onError }
                        MouseArea { id: yesMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { tab.confirmRow = -1; tab.list.remove(row.index) } }
                    }
                    Rectangle {
                        width: noText.implicitWidth + 18; height: 26; radius: 6
                        color: noMa.containsMouse ? Theme.c.surfaceBright : Theme.c.surfaceContainerHighest
                        T { id: noText; anchors.centerIn: parent; text: "Cancelar"; font.pixelSize: 11 }
                        MouseArea { id: noMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.confirmRow = -1 }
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
