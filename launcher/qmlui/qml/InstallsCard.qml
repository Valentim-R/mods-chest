// Cartão flutuante com as instalações de modpack em andamento (Installs = InstallCenter do C++).
import QtQuick
import PrismFork

Column {
    id: ic
    property bool hidden: false
    signal openInstance(string id)
    spacing: 8
    visible: !hidden && Installs.count > 0
    width: 340

    Repeater {
        model: Installs
        delegate: Rectangle {
            id: card
            required property var watcher
            required property int index
            width: ic.width
            height: col.implicitHeight + 24
            radius: 12
            color: Theme.c.surfaceContainerHigh
            border.color: Theme.c.outlineVariant
            Row {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 12
                PackIcon {
                    width: 44; height: 44
                    radius: 8
                    source: card.watcher ? card.watcher.icon : ""
                    name: card.watcher ? card.watcher.title : ""
                }
                Column {
                    width: col.width - 56
                    spacing: 5
                    Row {
                        width: parent.width
                        T {
                            width: parent.width - pct.implicitWidth
                            text: card.watcher ? card.watcher.title : ""
                            font.bold: true
                        }
                        T {
                            id: pct
                            text: !card.watcher ? "" : card.watcher.running ? (card.watcher.progress >= 0 ? Math.round(card.watcher.progress * 100) + "%" : "")
                                 : card.watcher.ok ? "pronto" : "falhou"
                            font.pixelSize: 12
                            color: card.watcher && card.watcher.done && !card.watcher.ok ? Theme.c.error : Theme.c.primary
                        }
                    }
                    Bar { width: parent.width; visible: !!card.watcher && card.watcher.running; value: card.watcher ? card.watcher.progress : -1 }
                    T {
                        width: parent.width
                        font.pixelSize: 11
                        color: Theme.c.onSurfaceVariant
                        text: !card.watcher ? "" : card.watcher.done ? (card.watcher.ok ? "Instância criada na biblioteca." : card.watcher.error) : (card.watcher.status || "Começando...")
                    }
                    Row {
                        spacing: 6
                        visible: !!card.watcher
                        Btn { visible: card.watcher && card.watcher.running && card.watcher.canAbort; text: "Cancelar"; onClicked: card.watcher.abort() }
                        Btn {
                            visible: card.watcher && card.watcher.done && card.watcher.ok && card.watcher.resultId !== ""
                            primary: true
                            text: "Ver na biblioteca"
                            onClicked: { ic.openInstance(card.watcher.resultId); Installs.dismiss(card.index); }
                        }
                        Btn { visible: card.watcher && card.watcher.done; text: "Fechar"; onClicked: Installs.dismiss(card.index) }
                    }
                }
            }
        }
    }
}
