// Aba Mundos: saves com ícone, modo, última vez jogado e tamanho; fazer cópia; abrir pasta.
import QtQuick

Item {
    id: tab
    property var idata                   // InstanceData
    property var worlds: idata ? idata.worlds : null
    signal toast(string msg)

    Row {
        id: bar
        anchors { left: parent.left; top: parent.top }
        spacing: 8
        Btn { text: "Abrir pasta dos mundos"; onClicked: tab.idata.openFolder("saves") }
        Btn { text: "Mais opções (tela antiga)"; onClicked: tab.idata.openOldPage("worlds") }
    }
    T {
        anchors { right: parent.right; verticalCenter: bar.verticalCenter }
        font.pixelSize: 11
        color: Theme.c.onSurfaceVariant
        text: tab.worlds ? tab.worlds.count + (tab.worlds.count === 1 ? " mundo" : " mundos") : ""
    }

    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        clip: true
        model: tab.worlds
        cellWidth: Math.floor(width / 2)
        cellHeight: 88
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
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors { fill: parent; rightMargin: 8; bottomMargin: 8 }
                radius: 8
                color: ma.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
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
                    anchors { left: iconBox.right; leftMargin: 14; right: copyBtn.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    T { width: parent.width; text: row.name || row.folder; font.bold: true }
                    T {
                        width: parent.width
                        font.pixelSize: 11
                        color: Theme.c.onSurfaceVariant
                        text: [row.mode, row.lastPlayed ? "jogou " + row.lastPlayed : "", row.size].filter(function (s) { return !!s }).join("  ·  ")
                    }
                    T {
                        width: parent.width
                        visible: row.folder !== row.name
                        font.pixelSize: 11
                        color: Theme.c.outline
                        text: "pasta: " + row.folder
                    }
                }
                Btn {
                    id: copyBtn
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "Fazer cópia"
                    opacity: ma.containsMouse || hovered ? 1 : 0
                    onClicked: {
                        var n = tab.idata.copyWorld(row.index);
                        tab.toast(n ? "Cópia criada: " + n : "Não deu pra copiar o mundo.");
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
}
