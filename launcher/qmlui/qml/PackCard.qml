import QtQuick

Item {
    id: card
    required property var d
    property bool selected: false
    property bool isMod: false
    readonly property bool small: width < 760
    readonly property bool stacked: width < 920
    implicitHeight: stacked ? 172 : 140
    signal open()

    PixelBox {
        anchors.fill: parent; px: 5
        hot: mouse.containsMouse
        tone: card.selected ? "selected" : "card"
    }
    Rectangle { visible: card.selected; x: 5; y: 10; height: parent.height - 20; width: 3; color: Theme.c.primary }
    PackIcon {
        id: logo
        x: card.small ? 13 : 17
        anchors.verticalCenter: parent.verticalCenter
        width: card.small ? 72 : 106; height: width
        radius: 0
        source: card.d.icon || ""
        name: card.d.name || ""
    }
    Item {
        anchors { left: logo.right; leftMargin: card.small ? 12 : 21; right: action.left; rightMargin: 14; top: parent.top; bottom: parent.bottom }
        T {
            y: 16; width: parent.width
            text: card.d.name || ""
            font.pixelSize: card.small ? 18 : 22; font.weight: Font.DemiBold
        }
        T {
            y: 55; width: parent.width
            text: (card.d.summary || "").replace(/\s+/g, " ")
            font.pixelSize: card.small ? 14 : 16; color: Theme.c.onSurfaceVariant
        }
        Row {
            id: labels
            y: 94; spacing: 8
            readonly property real available: parent.width - Math.max(0, dateLabel.width - action.width) - 8
                                              - (card.stacked ? 0 : badges.width + 8)
            Repeater {
                model: [card.d.categories?.[0] || "", card.d.loaders?.[0] || "", card.d.mcVersions?.[0] || ""]
                Rectangle {
                    required property int index
                    required property string modelData
                    visible: !!modelData
                    height: 28
                    width: Math.min(tag.implicitWidth + 20, Math.max(1, (labels.available - 16) * (index === 0 ? 0.44 : 0.28)))
                    color: index === 1 ? Theme.c.primaryContainer : Theme.c.surfaceContainerHighest
                    T {
                        id: tag
                        anchors.centerIn: parent; width: parent.width - 6
                        text: parent.modelData; horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: card.small ? 12 : 14
                        color: parent.index === 1 ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
                    }
                }
            }
        }
    }
    Row {
        id: badges
        y: card.stacked ? 128 : 94
        // Uma única posição evita que a troca de âncoras fixe a largura da linha.
        x: card.stacked ? logo.x + logo.width + (card.small ? 12 : 21)
                        : dateLabel.x - 18 - implicitWidth
        spacing: 8
        Repeater {
            model: card.d.sources || []
            Rectangle {
                required property string modelData
                height: 28
                width: site.implicitWidth + 20
                color: Theme.c.surfaceContainerHighest
                T {
                    id: site
                    anchors.centerIn: parent
                    text: parent.modelData === "modrinth" ? "Modrinth" : "CurseForge"
                    font.pixelSize: card.small ? 12 : 14
                    color: Theme.c.onSurfaceVariant
                }
            }
        }
    }
    Item {
        id: action
        anchors { right: parent.right; rightMargin: 18 }
        y: 17; width: card.small ? 132 : 156; height: 50
        PixelBox { anchors.fill: parent; tone: card.d.installed ? "installed" : "primary"; hot: mouse.containsMouse; down: mouse.pressed }
        Row {
            anchors.centerIn: parent; spacing: 8
            PixelIcon {
                visible: !card.isMod
                name: card.d.installed ? "confirmar-branco" : "criar-branco"
                tint: card.d.installed ? Theme.c.success : Theme.c.onAction
                size: 16; anchors.verticalCenter: parent.verticalCenter
            }
            T {
                text: card.isMod ? "Ver detalhes" : card.d.installed ? "Instalado" : "Instalar"
                color: card.d.installed ? Theme.c.success : Theme.c.onAction
                font.pixelSize: 16; font.weight: Font.DemiBold
            }
        }
    }
    T {
        id: dateLabel
        anchors.right: action.right; y: 97
        text: card.d.updated ? (card.isMod ? "Atualizado " : "Atualizado em ") + card.d.updated : ""
        color: Theme.c.onSurfaceVariant; font.pixelSize: card.small ? 12 : 14
    }
    MouseArea {
        id: mouse
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: card.open()
    }
}
