// Campo de texto de uma linha no visual Pixel (caixa afundada, sem QtQuick.Controls)
import QtQuick

Item {
    id: f
    property alias text: input.text
    property string placeholder: ""
    property color placeholderColor: Theme.c.onSurfaceVariant
    property alias validator: input.validator
    property alias inputMethodHints: input.inputMethodHints
    property alias horizontalAlignment: input.horizontalAlignment
    property alias input: input
    signal accepted()
    signal edited()

    implicitWidth: 260
    implicitHeight: 44

    PixelBox { anchors.fill: parent; tone: "field"; hot: hoverMa.containsMouse && !input.activeFocus }
    // foco: linha roxa na base
    Rectangle {
        visible: input.activeFocus
        x: 6; width: parent.width - 12; y: parent.height - 3; height: 2
        color: Theme.c.primary
    }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.c.onSurface
        selectionColor: Theme.c.primaryContainer
        selectedTextColor: Theme.c.onPrimaryContainer
        font.family: Theme.font
        font.pixelSize: 14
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
        font.pixelSize: input.font.pixelSize
        color: f.placeholderColor
    }
    MouseArea {
        id: hoverMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
        acceptedButtons: Qt.NoButton
    }
}
