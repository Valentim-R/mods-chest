// Botão Pixel. A ação principal, a secundária e a destrutiva usam tons distintos.
import QtQuick

Item {
    id: b
    property alias text: label.text
    property bool primary: false
    property bool big: false
    property bool enabledLook: true
    property string icon: ""            // nome de PixelIcon (ex.: "jogar"); a versão branca é usada sozinha
    property bool danger: false
    property string tone: danger ? "danger" : primary ? "primary" : "control"
    property string disabledTone: tone === "installed" ? "installed" : "disabled"
    readonly property bool dimmed: !enabledLook && tone !== "installed"
    readonly property color foreground: dimmed ? Theme.c.onDisabled
        : tone === "danger" ? Theme.c.onError : tone === "alternate" ? Theme.c.onPrimary
        : tone === "installed" ? Theme.c.success : tone === "primary" ? Theme.c.onAction : Theme.c.onControl
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    readonly property int gap: 8
    implicitWidth: icon && !text ? implicitHeight : row.implicitWidth + (big ? 56 : 28)
    implicitHeight: big ? 54 : 44
    activeFocusOnTab: enabledLook
    Accessible.role: Accessible.Button
    Accessible.focusable: enabledLook
    Accessible.name: text || icon
    Accessible.onPressAction: if (enabledLook) clicked()
    Keys.onReturnPressed: if (enabledLook) clicked()
    Keys.onEnterPressed: if (enabledLook) clicked()
    Keys.onSpacePressed: if (enabledLook) clicked()
    Rectangle { anchors.fill: parent; visible: b.activeFocus; z: 2; color: "transparent"; border.width: 2; border.color: Theme.c.primary }

    PixelBox {
        anchors.fill: parent
        tone: b.enabledLook ? b.tone : b.disabledTone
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
            readonly property bool redTrash: b.enabledLook && b.icon === "excluir" && b.hovered && !b.danger
            name: !b.icon ? "" : redTrash ? b.icon : b.icon + "-branco"
            tint: redTrash || b.dimmed ? "transparent" : b.foreground
            opacity: b.dimmed ? .78 : 1
            size: !b.text ? 32 : b.big ? 28 : 20
        }
        T {
            id: label
            color: b.foreground
            visible: text.length > 0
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
        cursorShape: b.enabledLook ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (b.enabledLook) b.clicked()
    }
}
