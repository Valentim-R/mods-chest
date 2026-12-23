// Aba Mundos: saves com ícone, modo, última vez jogado e tamanho; fazer cópia, renomear, apagar (lixeira); abrir pasta.
import QtQuick

Item {
    id: tab
    property var idata                   // InstanceData
    property var worlds: idata ? idata.worlds : null
    signal toast(string msg)
    property int confirmRow: -1
    property int renameRow: -1
    signal openDataPacks()

    Row {
        id: bar
        anchors { left: parent.left; top: parent.top }
        spacing: 8
        Btn { text: "Abrir pasta dos mundos"; onClicked: tab.idata.openFolder("saves") }
        Btn { text: "Data packs"; onClicked: tab.openDataPacks() }
    }
    T {
        anchors { right: parent.right; verticalCenter: bar.verticalCenter }
        font.pixelSize: 13
        color: Theme.c.onSurfaceVariant
        text: tab.worlds ? tab.worlds.count + (tab.worlds.count === 1 ? " mundo" : " mundos") : ""
    }

    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        clip: true
        model: tab.worlds
        cellWidth: width >= 1220 ? Math.floor(width / 2) : width
        cellHeight: 96
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: row
            required property int index
            required property string name
            required property string mode
            required property string lastPlayed
            required property string size
            required property string icon
            required property string folder
            readonly property bool asking: tab.confirmRow === index
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors { fill: parent; rightMargin: 8; bottomMargin: 8 }
                radius: 0
                color: row.asking ? Theme.c.errorContainer : (ma.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true }

                // ícone do mundo (64x64 do jogo): mostrado em tamanho real, nítido
                Rectangle {
                    id: iconBox
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    width: 64; height: 64
                    radius: 6
                    color: Theme.c.surfaceContainerHighest
                    T {
                        visible: wimg.status !== Image.Ready
                        anchors.centerIn: parent
                        text: row.name ? row.name.charAt(0).toUpperCase() : "?"
                        font.pixelSize: 26; font.bold: true
                        color: Theme.c.onSurfaceVariant
                    }
                    Image {
                        id: wimg
                        anchors.fill: parent
                        source: row.icon
                        asynchronous: true
                        cache: false
                        fillMode: Image.PreserveAspectFit
                        smooth: false
                        visible: status === Image.Ready
                    }
                }
                Column {
                    anchors { left: iconBox.right; leftMargin: 14; right: copyBtn.hot || row.asking ? copyBtn.left : parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    T { width: parent.width; text: row.asking ? "Apagar \"" + (row.name || row.folder) + "\"? Vai pra lixeira." : (row.name || row.folder); font.bold: true; color: row.asking ? Theme.c.onErrorContainer : Theme.c.onSurface }
                    T {
                        width: parent.width
                        font.pixelSize: 13
                        color: Theme.c.onSurfaceVariant
                        text: [row.mode, row.lastPlayed ? "jogou " + row.lastPlayed : "", row.size].filter(function (s) { return !!s }).join("  ·  ")
                    }
                    T {
                        width: parent.width
                        visible: row.folder !== row.name
                        font.pixelSize: 13
                        color: Theme.c.outline
                        text: "pasta: " + row.folder
                    }
                }
                Row {
                    id: copyBtn
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    readonly property bool hot: ma.containsMouse || b1.hovered || b2.hovered || b3.hovered
                    Btn {
                        id: b1
                        visible: !row.asking
                        text: "Renomear"
                        opacity: copyBtn.hot ? 1 : 0
                        onClicked: { tab.renameRow = row.index; renField.text = row.name; renModal.show(); renField.input.selectAll(); renField.input.forceActiveFocus(); }
                    }
                    Btn {
                        id: b2
                        visible: !row.asking
                        text: "Fazer cópia"
                        opacity: copyBtn.hot ? 1 : 0
                        onClicked: {
                            var n = tab.idata.copyWorld(row.index);
                            tab.toast(n ? "Cópia criada: " + n : "Não deu pra copiar o mundo.");
                        }
                    }
                    Btn {
                        id: b3
                        visible: !row.asking
                        text: "Apagar"
                        opacity: copyBtn.hot ? 1 : 0
                        onClicked: tab.confirmRow = row.index
                    }
                    Btn { visible: row.asking; text: "Cancelar"; onClicked: tab.confirmRow = -1 }
                    Rectangle {
                        visible: row.asking
                        width: delT.implicitWidth + 28; height: 42; radius: 0
                        color: delMa.containsMouse ? Theme.c.onErrorContainer : Theme.c.error
                        T { id: delT; anchors.centerIn: parent; text: "Apagar"; font.pixelSize: 12; font.bold: true; color: Theme.c.onError }
                        MouseArea { id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tab.confirmRow = -1;
                                var err = tab.idata.trashWorld(row.index);
                                tab.toast(err === "" ? "Mundo foi pra lixeira." : err);
                            } }
                    }
                }
            }
        }
    }
    Scroll { target: grid }

    Column {
        visible: tab.worlds && tab.worlds.count === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: bar.bottom; topMargin: 60 }
        spacing: 8
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Nenhum mundo ainda"; font.pixelSize: 15 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Os mundos aparecem aqui depois que você cria um no jogo."; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
    }

    Modal {
        id: renModal
        title: "Renomear mundo"
        text: "Muda o nome que aparece no jogo. A pasta continua a mesma."
        Field { id: renField; width: parent.width; placeholder: "nome do mundo"; onAccepted: renOk.clicked() }
        buttons: [
            Btn { text: "Cancelar"; onClicked: renModal.hide() },
            Btn {
                id: renOk
                primary: true
                text: "Salvar"
                onClicked: {
                    var err = tab.idata.renameWorld(tab.renameRow, renField.text);
                    renModal.hide();
                    tab.toast(err === "" ? "Mundo renomeado." : err);
                }
            }
        ]
    }
}
