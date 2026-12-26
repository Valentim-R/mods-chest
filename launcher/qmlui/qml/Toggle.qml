// Chave liga/desliga no visual Pixel: trilho quadrado e botão quadrado (liga = roxo)
import QtQuick

Item {
    id: sw
    property bool on: false
    signal toggled(bool value)
    implicitWidth: 85
    implicitHeight: 44
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled(!on)
    Accessible.role: Accessible.CheckBox
    Accessible.checked: on
    Accessible.onPressAction: toggled(!on)

    PixelBox { anchors.fill: parent; tone: sw.on ? "selected" : "field"; px: 3; hot: ma.containsMouse || sw.activeFocus }
    Rectangle {
        id: knob
        width: 32; height: width
        y: (parent.height - height) / 2
        readonly property int pad: 6
        x: sw.on ? parent.width - width - pad : pad
        readonly property bool sys: Theme.fromSystem
        color: sys ? Theme.c.onSurface : "#D6D1E8"
        Rectangle { x: 3; width: 26; height: 3; color: knob.sys ? Qt.lighter(knob.color, 1.25) : "#FFFFFF" }
        Rectangle { y: 3; width: 3; height: 26; color: knob.sys ? Qt.lighter(knob.color, 1.25) : "#FFFFFF" }
        Rectangle { x: 29; y: 3; width: 3; height: 26; color: knob.sys ? Qt.darker(knob.color, 1.6) : "#817792" }
        Rectangle { x: 3; y: 29; width: 26; height: 3; color: knob.sys ? Qt.darker(knob.color, 1.6) : "#817792" }
        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled(!sw.on)
    }
}
