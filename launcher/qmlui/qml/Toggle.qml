// Chave liga/desliga no visual Pixel: trilho quadrado e botão quadrado (liga = roxo)
import QtQuick

Item {
    id: sw
    property bool on: false
    signal toggled(bool value)
    property bool large: false
    implicitWidth: large ? 85 : 44
    implicitHeight: large ? 44 : 24
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled(!on)
    Accessible.role: Accessible.CheckBox
    Accessible.checked: on
    Accessible.onPressAction: toggled(!on)

    PixelBox { anchors.fill: parent; tone: sw.on ? "primary" : "field"; px: 3; hot: ma.containsMouse || sw.activeFocus }
    Rectangle {
        id: knob
        width: sw.large ? 32 : 12; height: width
        y: (parent.height - height) / 2
        readonly property int pad: sw.large ? 6 : 8
        x: sw.on ? parent.width - width - pad : pad
        color: sw.large ? "#B9BDBB" : sw.on ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
        Rectangle { visible: sw.large; x: 3; width: 26; height: 3; color: "#FFFFFF" }
        Rectangle { visible: sw.large; y: 3; width: 3; height: 26; color: "#FFFFFF" }
        Rectangle { visible: sw.large; x: 29; y: 3; width: 3; height: 26; color: "#787878" }
        Rectangle { visible: sw.large; x: 3; y: 29; width: 26; height: 3; color: "#787878" }
        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled(!sw.on)
    }
}
