// Perguntas que o motor faz durante uma tarefa (atualizar modpack existente?, mods opcionais, etc.).
// O motor fica esperando a resposta; fechar (Esc/clique fora) = cancelar.
import QtQuick

Modal {
    id: box
    objectName: "askBox"
    z: 40
    cardWidth: Ask.mode === "pick" ? 560 : 500
    title: Ask.title
    text: Ask.text
    property var checks: []

    Connections {
        target: Ask
        function onChanged() {
            if (Ask.open && !box.open) {
                var c = [];
                for (var i = 0; i < Ask.items.length; i++) c.push(false);
                box.checks = c;
                box.show();
            } else if (!Ask.open && box.open) {
                box.open = false;
            }
        }
    }
    onClosed: {
        if (!Ask.open) return;
        if (Ask.mode === "pick") Ask.answerPick(false, []);
        else Ask.answer(-1);
    }
    function setAll(v) { var c = []; for (var i = 0; i < Ask.items.length; i++) c.push(v); checks = c; }
    function chosenRows() { var r = []; for (var i = 0; i < checks.length; i++) if (checks[i]) r.push(i); return r; }

    // lista de marcar (modo pick)
    Column {
        visible: Ask.mode === "pick"
        width: parent.width
        height: Ask.mode === "pick" ? implicitHeight : 0
        spacing: 8
        Row {
            spacing: 8
            Btn { text: "Marcar todos"; onClicked: box.setAll(true) }
            Btn { text: "Nenhum"; onClicked: box.setAll(false) }
        }
        Rectangle {
            width: parent.width
            height: Math.min(list.contentHeight + 12, 320)
            radius: 0
            color: Theme.c.surfaceContainer
            ListView {
                id: list
                anchors { fill: parent; margins: 6 }
                clip: true
                model: Ask.mode === "pick" ? Ask.items : []
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: list.width
                    height: 60
                    radius: 0
                    color: rma.containsMouse ? Theme.c.surfaceContainerHigh : "transparent"
                    MouseArea {
                        id: rma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { var c = box.checks.slice(); c[index] = !c[index]; box.checks = c; }
                    }
                    Toggle {
                        id: tg
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        on: !!box.checks[index]
                        onToggled: (v) => { var c = box.checks.slice(); c[index] = v; box.checks = c; }
                    }
                    Column {
                        anchors { left: parent.left; leftMargin: 8; right: tg.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        T { width: parent.width; text: modelData.label; font.pixelSize: 15 }
                        T { width: parent.width; visible: !!modelData.detail; text: modelData.detail || ""; font.pixelSize: 13; color: Theme.c.onSurfaceVariant }
                    }
                }
            }
            Scroll { target: list }
        }
    }

    buttons: [
        // modo ask: um botão por resposta (o último é o principal)
        Repeater {
            model: Ask.mode === "ask" ? Ask.buttons : []
            delegate: Btn {
                required property var modelData
                required property int index
                text: modelData
                primary: index === Ask.buttons.length - 1
                onClicked: { box.open = false; Ask.answer(index); }
            }
        },
        Btn { visible: Ask.mode === "pick"; text: "Cancelar instalação"; onClicked: box.hide() },
        Btn {
            visible: Ask.mode === "pick"
            primary: true
            text: "Continuar"
            onClicked: { var r = box.chosenRows(); box.open = false; Ask.answerPick(true, r); }
        }
    ]
}
