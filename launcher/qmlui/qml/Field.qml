// Campo de texto de uma linha (sem QtQuick.Controls)
import QtQuick

Rectangle {
    id: f
    property alias text: input.text
    property string placeholder: ""
    property alias validator: input.validator
    property alias inputMethodHints: input.inputMethodHints
    property alias horizontalAlignment: input.horizontalAlignment
    property alias input: input
    signal accepted()
    signal edited()

    implicitWidth: 260
    implicitHeight: 34
    radius: 8
    color: Theme.c.surfaceContainer
    border.width: 1
    border.color: input.activeFocus ? Theme.c.primary : Theme.c.outlineVariant

    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.c.onSurface
        selectionColor: Theme.c.primaryContainer
        selectedTextColor: Theme.c.onPrimaryContainer
        font.family: Theme.font
        font.pixelSize: 13
        clip: true
        selectByMouse: true
        onAccepted: f.accepted()
        onTextEdited: f.edited()
    }
    T {
        anchors { fill: input }
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: input.horizontalAlignment
        visible: input.text === "" && input.preeditText === ""
        text: f.placeholder
        color: Theme.c.outline
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        acceptedButtons: Qt.NoButton
    }
}
