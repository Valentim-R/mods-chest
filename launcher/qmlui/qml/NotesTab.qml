// Aba "Notas": texto livre da instância (mesmas notas da tela antiga). Só grava no "Salvar".
import QtQuick
import PrismFork

Item {
    id: tab
    property InstanceExtras extras
    signal toast(string msg)
    readonly property bool dirty: !!extras && edit.text !== extras.notes
    Connections { target: tab.extras; function onInstanceChanged() { edit.text = tab.extras.notes } }
    Component.onCompleted: if (extras) edit.text = extras.notes

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: footer.top; bottomMargin: 8 }
        radius: 10
        color: Theme.c.surfaceContainer
        border.width: 1
        border.color: edit.activeFocus ? Theme.c.primary : Theme.c.outlineVariant
        Flickable {
            id: fl
            anchors { fill: parent; margins: 12 }
            contentHeight: edit.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: edit
                width: fl.width - 12
                wrapMode: TextEdit.Wrap
                color: Theme.c.onSurface
                selectionColor: Theme.c.primaryContainer
                selectedTextColor: Theme.c.onPrimaryContainer
                font.family: Theme.font
                font.pixelSize: 13
                selectByMouse: true
            }
        }
        Scroll { target: fl }
        T {
            anchors { left: parent.left; top: parent.top; margins: 12 }
            visible: edit.text === "" && edit.preeditText === ""
            text: "Anote o que quiser: seeds, IP de servidor, mods pra testar..."
            color: Theme.c.outline
        }
    }
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 42
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            visible: tab.dirty
            Btn { text: "Desfazer"; onClicked: edit.text = tab.extras.notes }
            Btn { primary: true; text: "Salvar"; onClicked: if (tab.extras.saveNotes(edit.text)) tab.toast("Notas salvas.") }
        }
    }
}
