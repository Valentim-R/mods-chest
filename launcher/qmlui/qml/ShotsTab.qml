// Aba Prints: grade das capturas de tela; clique abre grande (dentro da janela).
import QtQuick
import QtQuick.Window

Item {
    id: tab
    property var idata
    property var shots: idata ? idata.screenshots : null
    signal view(int index)

    Row {
        id: bar
        anchors { left: parent.left; top: parent.top }
        spacing: 8
        Btn { text: "Abrir pasta dos prints"; onClicked: tab.idata.openFolder("screenshots") }
    }
    T {
        anchors { right: parent.right; verticalCenter: bar.verticalCenter }
        font.pixelSize: 11
        color: Theme.c.onSurfaceVariant
        text: tab.shots ? tab.shots.count + (tab.shots.count === 1 ? " print" : " prints") + "  ·  F2 no jogo tira um print" : ""
    }

    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: bar.bottom; topMargin: 10; bottom: parent.bottom }
        clip: true
        model: tab.shots
        cellWidth: Math.floor(width / 4)
        cellHeight: Math.round((cellWidth - 10) * 9 / 16) + 10 + 20
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: cell
            required property int index
            required property string url
            required property string name
            required property string date
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                id: frame
                x: 0; y: 0
                width: parent.width - 10
                height: Math.round(width * 9 / 16)
                radius: 8
                color: Theme.c.surfaceContainer
                border.width: 2
                border.color: ma.containsMouse ? Theme.c.primary : "transparent"
                clip: true
                Image {
                    id: thumb
                    anchors { fill: parent; margins: 2 }
                    source: cell.url
                    asynchronous: true
                    // decodifica já reduzida (nítida e leve); nunca amplia
                    sourceSize.width: Math.round(width * Screen.devicePixelRatio)
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                }
                T {
                    visible: thumb.status !== Image.Ready
                    anchors.centerIn: parent
                    text: thumb.status === Image.Error ? "não abriu" : "..."
                    color: Theme.c.onSurfaceVariant
                    font.pixelSize: 11
                }
            }
            T {
                anchors { left: frame.left; right: frame.right; top: frame.bottom; topMargin: 4 }
                text: cell.date
                font.pixelSize: 11
                color: Theme.c.onSurfaceVariant
            }
            MouseArea {
                id: ma
                anchors.fill: frame
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tab.view(cell.index)
            }
        }
    }
    Scroll { target: grid }

    Column {
        visible: tab.shots && tab.shots.count === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: bar.bottom; topMargin: 60 }
        spacing: 8
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Nenhum print ainda"; font.pixelSize: 15 }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: "Aperte F2 dentro do jogo e o print aparece aqui."; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
    }
}
