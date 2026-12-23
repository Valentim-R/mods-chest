// Aba Servidores: lista do servers.dat (a mesma do menu Multijogador do jogo).
// Entrar direto no servidor, ver quem está online, adicionar, editar, remover e mudar a ordem.
import QtQuick

Item {
    id: tab
    property var idata                   // InstanceData
    property var servers: idata ? idata.servers : null
    property int confirmRow: -1
    property int editRow: -1             // -1 = adicionando
    signal toast(string msg)

    function openEditor(row, name, address) {
        editRow = row;
        nameField.text = name || "";
        addrField.text = address || "";
        editor.show();
        addrField.input.forceActiveFocus();
    }
    function saveEditor() {
        if (addrField.text.trim() === "") { tab.toast("Falta o endereço do servidor."); return; }
        var ok = editRow < 0 ? tab.servers.add(nameField.text, addrField.text) : tab.servers.edit(editRow, nameField.text, addrField.text);
        editor.hide();
        if (!ok) tab.toast(tab.servers.locked ? "Feche o jogo antes de mexer nos servidores." : "Não deu pra salvar.");
    }

    Row {
        id: bar
        anchors { left: parent.left; top: parent.top }
        spacing: 8
        Btn {
            text: "+ Adicionar servidor"
            enabledLook: !(tab.servers && tab.servers.locked)
            onClicked: tab.openEditor(-1, "", "")
        }
        Btn {
            visible: tab.servers && tab.servers.count > 0
            text: "Ver quem está online"
            onClicked: tab.servers.ping()
        }
    }
    T {
        anchors { right: parent.right; verticalCenter: bar.verticalCenter }
        font.pixelSize: 13
        color: Theme.c.onSurfaceVariant
        text: !tab.servers ? "" : (tab.servers.locked ? "jogo aberto: lista só pra ver  ·  " : "")
              + tab.servers.count + (tab.servers.count === 1 ? " servidor" : " servidores")
    }

    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        clip: true
        model: tab.servers
        cellWidth: width >= 1220 ? Math.floor(width / 2) : width
        cellHeight: 96
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: row
            required property int index
            required property string name
            required property string address
            required property string icon
            required property int players
            required property bool pinging
            readonly property bool asking: tab.confirmRow === index
            readonly property bool hot: ma.containsMouse || joinBtn.hovered || editBtn.hovered || delBtn.hovered || upBtn.hovered || downBtn.hovered
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors { fill: parent; rightMargin: 8; bottomMargin: 8 }
                radius: 0
                color: row.asking ? Theme.c.errorContainer : (row.hot ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onDoubleClicked: if (!row.asking) joinBtn.clicked() }

                // ícone do servidor (64x64 que o próprio servidor manda), nítido no tamanho real
                Rectangle {
                    id: iconBox
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    width: 64; height: 64
                    radius: 6
                    color: Theme.c.surfaceContainerHighest
                    T {
                        visible: simg.status !== Image.Ready
                        anchors.centerIn: parent
                        text: row.name ? row.name.charAt(0).toUpperCase() : "?"
                        font.pixelSize: 26; font.bold: true
                        color: Theme.c.onSurfaceVariant
                    }
                    Image {
                        id: simg
                        anchors.fill: parent
                        source: row.icon
                        fillMode: Image.PreserveAspectFit
                        smooth: false
                        visible: status === Image.Ready
                    }
                }
                Column {
                    anchors { left: iconBox.right; leftMargin: 14; right: btns.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    T { width: parent.width; text: row.asking ? "Remover \"" + row.name + "\"?" : row.name; font.bold: true; color: row.asking ? Theme.c.onErrorContainer : Theme.c.onSurface }
                    T { width: parent.width; text: row.address; font.pixelSize: 13; color: row.asking ? Theme.c.onErrorContainer : Theme.c.onSurfaceVariant }
                    Row {
                        visible: !row.asking && (row.pinging || row.players > -2)
                        spacing: 6
                        Rectangle {
                            width: 7; height: 7; radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: row.pinging ? Theme.c.outline : row.players >= 0 ? Theme.c.success : Theme.c.error
                        }
                        T {
                            font.pixelSize: 13
                            color: Theme.c.onSurfaceVariant
                            text: row.pinging ? "perguntando..." : row.players >= 0 ? row.players + (row.players === 1 ? " jogador online" : " jogadores online") : "não respondeu"
                        }
                    }
                }
                Row {
                    id: btns
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    // modo normal: setas, editar, remover (no hover) e Entrar
                    Btn { id: upBtn; visible: !row.asking && row.hot && !tab.servers.locked && row.index > 0; text: "↑"; onClicked: tab.servers.move(row.index, -1) }
                    Btn { id: downBtn; visible: !row.asking && row.hot && !tab.servers.locked && row.index < tab.servers.count - 1; text: "↓"; onClicked: tab.servers.move(row.index, 1) }
                    Btn { id: editBtn; visible: !row.asking && row.hot && !tab.servers.locked; text: "Editar"; onClicked: tab.openEditor(row.index, row.name, row.address) }
                    Btn { id: delBtn; visible: !row.asking && row.hot && !tab.servers.locked; text: "Remover"; onClicked: tab.confirmRow = row.index }
                    Btn {
                        id: joinBtn
                        visible: !row.asking
                        primary: true
                        text: "▶ Entrar"
                        onClicked: if (!tab.servers.join(row.index)) tab.toast("Não deu pra abrir o jogo agora.")
                    }
                    // confirmação de remover, na própria linha
                    Btn {
                        visible: row.asking
                        text: "Cancelar"
                        onClicked: tab.confirmRow = -1
                    }
                    Rectangle {
                        visible: row.asking
                        width: yesT.implicitWidth + 28; height: 42; radius: 0
                        color: yesMa.containsMouse ? Theme.c.onErrorContainer : Theme.c.error
                        T { id: yesT; anchors.centerIn: parent; text: "Remover"; font.pixelSize: 12; font.bold: true; color: Theme.c.onError }
                        MouseArea { id: yesMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { tab.confirmRow = -1; tab.servers.remove(row.index); } }
                    }
                }
            }
        }
    }
    Scroll { target: grid }

    Column {
        visible: tab.servers && tab.servers.count === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: bar.bottom; topMargin: 60 }
        spacing: 8
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Nenhum servidor salvo"; font.pixelSize: 15 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Os servidores que você adicionar aqui aparecem no Multijogador do jogo."; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
    }

    Modal {
        id: editor
        title: tab.editRow < 0 ? "Adicionar servidor" : "Editar servidor"
        Column {
            width: parent.width
            spacing: 8
            T { text: "Endereço"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
            Field { id: addrField; width: parent.width; placeholder: "ex.: mc.hypixel.net ou 192.168.0.10:25565"; onAccepted: tab.saveEditor() }
            T { text: "Nome (opcional)"; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
            Field { id: nameField; width: parent.width; placeholder: "como aparece na lista"; onAccepted: tab.saveEditor() }
        }
        buttons: [
            Btn { text: "Cancelar"; onClicked: editor.hide() },
            Btn { primary: true; text: tab.editRow < 0 ? "Adicionar" : "Salvar"; onClicked: tab.saveEditor() }
        ]
    }
}
