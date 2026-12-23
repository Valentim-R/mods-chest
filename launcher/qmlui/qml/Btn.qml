// Botão do design system Pixel: caixa com canto em degrau e bisel. Cores: controle (padrão), primary (roxo) ou danger.
import QtQuick

Item {
    id: b
    property alias text: label.text
    property bool primary: false
    property bool big: false
    property bool enabledLook: true
    property string icon: ""            // nome de PixelIcon (ex.: "jogar"); a versão branca é usada sozinha
    property bool danger: false
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    readonly property int gap: 8
    implicitWidth: row.implicitWidth + (big ? 56 : 28)
    implicitHeight: big ? 54 : 44
    activeFocusOnTab: enabledLook
    Accessible.role: Accessible.Button
    Accessible.name: text || icon
    Accessible.onPressAction: if (enabledLook) clicked()
    Keys.onReturnPressed: if (enabledLook) clicked()
    Keys.onSpacePressed: if (enabledLook) clicked()
    Rectangle { anchors.fill: parent; visible: b.activeFocus; z: 2; color: "transparent"; border.width: 2; border.color: "#BB99FF" }
    opacity: enabledLook ? 1 : 0.5

    PixelBox {
        anchors.fill: parent
        tone: b.danger ? "danger" : (b.primary ? "primary" : "control")
        hot: ma.containsMouse && b.enabledLook
        down: ma.pressed && b.enabledLook
        px: 4
    }
    Row {
        id: row
        anchors.centerIn: parent
        anchors.verticalCenterOffset: ma.pressed && b.enabledLook ? 1 : 0
        spacing: b.gap
        PixelIcon {
            visible: b.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: b.icon !== "" ? b.icon + "-branco" : ""
            size: b.big ? 28 : 20
        }
        T {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: b.big ? 17 : 15
            font.weight: Font.DemiBold
            elide: Text.ElideNone
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (b.enabledLook) b.clicked()
    }
}
