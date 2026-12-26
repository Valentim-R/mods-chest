// Barra lateral fixa do design Pixel Minecraft: marca, navegação, 3 instâncias recentes, criar instância e conta.
// compact = só ícones (nome aparece ao passar o mouse). current: "home" | "discover" | "prefs" | "skins" | "new"
import QtQuick
import PrismFork

Item {
    id: bar
    required property var loaderIconFor
    property bool compact: false
    property string current: "home"
    property string currentInstance: ""        // instância aberta na página dela (fica marcada na lista)
    signal navigate(string page)
    signal openInstance(string id)
    signal openAccounts()

    readonly property bool tight: height < 720
    readonly property int rowH: tight ? 44 : 48
    readonly property int instH: tight ? 50 : 56
    width: compact ? 78 : 270
    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    readonly property int footTop: height - (tight ? 62 : 74) - (tight ? 6 : 12)
    readonly property int createGap: tight ? 2 : 6
    // quantas instâncias cabem entre o título e o "Criar instância" (até 3)
    readonly property int maxInst: Math.max(0, Math.min(3, Math.floor((footTop - 8 - rowH - createGap - (instHead.y + instHead.height)) / instH)))

    // as 3 instâncias usadas mais recentemente
    property var recent: []
    function rebuild() {
        var l = [];
        // Library já ordena por último uso. Evita consultar a arte de todas as instâncias.
        for (var i = 0; i < Library.count && l.length < 3; i++) {
            var d = Library.get(i);
            if (d.instanceId) l.push({ id: d.instanceId, name: d.displayName, loader: d.mcVersion ? d.loader : "", art: d.coverArt, iconKey: d.iconKey });
        }
        recent = l;
    }
    Component.onCompleted: rebuild()
    Connections {
        target: Library
        function onDataChanged() { bar.rebuild() }
        function onCountChanged() { bar.rebuild() }
        function onLayoutChanged() { bar.rebuild() }
        function onModelReset() { bar.rebuild() }
    }

    Rectangle { anchors.fill: parent; color: Theme.c.surfaceContainerLow }
    Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 2; color: Theme.c.outlineVariant }

    // linha de navegação (ícone + nome); em modo compacto o nome vira dica ao lado
    component NavRow: Item {
        id: row
        property string icon: ""
        property string label: ""
        property bool selected: false
        readonly property real contentOpacity: selected || ma.containsMouse ? 1 : 0.75
        signal clicked()
        x: 4
        width: bar.width - 10
        height: bar.rowH
        PixelBox { anchors.fill: parent; visible: row.selected; tone: "selected"; px: 2 }
        Rectangle { anchors.fill: parent; visible: !row.selected && ma.containsMouse; color: Theme.c.surfaceContainer }
        PixelIcon { x: 19; anchors.verticalCenter: parent.verticalCenter; name: row.icon; size: 32; opacity: row.contentOpacity }
        T {
            x: 63
            width: Math.max(0, parent.width - 70)
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            font.pixelSize: 17
            font.weight: row.selected ? Font.DemiBold : Font.Normal
            color: row.selected ? Theme.c.onSurface : Theme.c.onControl
            opacity: bar.compact ? 0 : row.contentOpacity
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.clicked() }
        Tip { shown: bar.compact && ma.containsMouse; text: row.label }
    }
    // dica ao lado do item no modo compacto
    component Tip: Item {
        id: tip
        property bool shown: false
        property alias text: tt.text
        visible: shown && text !== ""
        z: 50
        x: parent.width + 8
        anchors.verticalCenter: parent.verticalCenter
        width: tt.implicitWidth + 28
        height: 36
        PixelBox { anchors.fill: parent; tone: "control"; px: 3 }
        T { id: tt; anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: 14 }
    }
    component Divider: Rectangle {
        x: 20
        width: bar.width - 40
        height: 2
        color: Theme.c.outlineVariant
    }

    // ------------------------------------------------------------ marca
    Item {
        id: brand
        x: 4
        y: bar.tight ? 10 : 18
        width: bar.width - 10
        height: bar.tight ? 52 : 64
        clip: true

        // o logo tem letras claras: num tema claro do sistema ele ganha a própria placa escura
        Rectangle { visible: Theme.c.onSurface.hslLightness < .5; x: 4; width: parent.width - 8; height: parent.height; color: "#100E19" }
        Image {
            anchors.verticalCenter: parent.verticalCenter
            x: bar.compact ? 11 : 19
            width: bar.compact ? 48 : (bar.tight ? 164 : 191)
            height: bar.compact ? 48 : Math.round(width * 256 / 872)
            source: bar.compact ? "qrc:/io.github.modschest.ModsChest.svg" : "qrc:/qmlui/orbis.svg"
            sourceSize: bar.compact ? Qt.size(256, 256) : Qt.size(872, 256)
            fillMode: Image.PreserveAspectFit
            smooth: false
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.navigate("home")
        }
    }
    Divider { id: div1; y: brand.y + brand.height + (bar.tight ? 8 : 14) }

    // ------------------------------------------------------------ navegação
    Column {
        id: nav
        y: div1.y + 12
        spacing: bar.tight ? 2 : 6
        NavRow { icon: "inicio-branco"; label: "Início"; selected: bar.current === "home"; onClicked: bar.navigate("home") }
        NavRow { icon: "mods-branco"; label: "Mods e modpacks"; selected: bar.current === "discover"; onClicked: bar.navigate("discover") }
        NavRow { icon: "configuracoes-branco"; label: "Configurações"; selected: bar.current === "prefs"; onClicked: bar.navigate("prefs") }
        NavRow { icon: "skins-branco"; label: "Skins e capas"; selected: bar.current === "skins"; onClicked: bar.navigate("skins") }
    }
    Divider { id: div2; y: nav.y + nav.height + (bar.tight ? 10 : 14) }

    // ------------------------------------------------------------ instâncias
    Item {
        id: instHead
        x: 4; y: div2.y + 8
        width: bar.width - 10
        height: bar.tight ? 26 : 34
        clip: true
        PixelTitle {
            x: 19
            anchors.verticalCenter: parent.verticalCenter
            text: "INSTÂNCIAS"
            elide: Text.ElideNone
            font.pixelSize: 18
            font.letterSpacing: 1.8
            color: Theme.c.primary
            opacity: bar.compact ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        // compacto: um tracinho no lugar do título
        Rectangle { visible: bar.compact; anchors.centerIn: parent; width: 14; height: 2; color: Theme.c.primary }
    }
    Column {
        id: instList
        y: instHead.y + instHead.height
        Repeater {
            model: bar.recent
            delegate: Item {
                id: ir
                required property var modelData
                required property int index
                readonly property bool sel: bar.currentInstance === modelData.id
                x: 4
                width: bar.width - 10
                height: bar.instH
                visible: index < bar.maxInst   // some se não couber
                PixelBox { anchors.fill: parent; visible: ir.sel; tone: "selected"; px: 2 }
                Rectangle { anchors.fill: parent; visible: !ir.sel && irMa.containsMouse; color: Theme.c.surfaceContainer }
                Item {
                    x: bar.compact ? 8 : 16; anchors.verticalCenter: parent.verticalCenter
                    width: 52; height: bar.tight ? 42 : 48
                    clip: true
                    Rectangle { anchors.fill: parent; color: Theme.c.surfaceContainerHigh }
                    Image {
                        anchors.fill: parent
                        source: ir.visible ? ir.modelData.art || "" : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 32; height: 32
                        visible: ir.modelData.art === "" && ir.modelData.iconKey !== ""
                        source: ir.modelData.iconKey !== "" ? "image://instanceicon/" + ir.modelData.iconKey : ""
                        smooth: false; mipmap: false
                        fillMode: Image.PreserveAspectFit
                    }
                    Rectangle {
                        visible: !!ir.modelData.art && !!ir.modelData.loader
                        anchors { right: parent.right; bottom: parent.bottom; margins: 2 }
                        width: 20; height: 20
                        color: Qt.alpha(Theme.c.surfaceContainer, .92)
                        PixelIcon { anchors.centerIn: parent; name: bar.loaderIconFor(ir.modelData.loader); size: 16 }
                    }
                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 2; border.color: Theme.c.edge }
                }
                Column {
                    x: 82
                    width: Math.max(0, parent.width - 90)
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: bar.compact ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    T { width: parent.width; text: ir.modelData.name; font.pixelSize: 17; font.weight: Font.DemiBold; color: Theme.c.onSurface }
                    T { width: parent.width; text: ir.modelData.loader || "Minecraft"; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
                }
                MouseArea { id: irMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.openInstance(ir.modelData.id) }
                Tip { shown: bar.compact && irMa.containsMouse; text: ir.modelData.name }
            }
        }
    }
    NavRow {
        id: createRow
        y: instList.y + Math.min(bar.recent.length, bar.maxInst) * bar.instH + bar.createGap
        icon: "criar-branco"; label: "Criar instância"
        selected: bar.current === "new"
        onClicked: bar.navigate("new")
    }

    // ------------------------------------------------------------ conta
    Item {
        id: foot
        x: 0
        width: bar.width
        height: bar.tight ? 62 : 74
        anchors.bottom: parent.bottom
        anchors.bottomMargin: bar.tight ? 6 : 12
        Divider { y: 0 }
        Item {
            id: acct
            x: 4; y: 8
            width: bar.width - 10
            height: parent.height - 8
            Rectangle {
                anchors.fill: parent
                visible: acctMa.containsMouse || bar.current === "accounts"
                color: bar.current === "accounts" ? Theme.c.primaryContainer : Theme.c.surfaceContainer
                Rectangle { visible: bar.current === "accounts"; width: 4; height: parent.height; color: Theme.c.primary }
            }
            Item {
                x: 11; anchors.verticalCenter: parent.verticalCenter
                width: 46; height: 46
                PixelBox { anchors.fill: parent; tone: "selected"; px: 3; visible: face.status !== Image.Ready }
                PixelIcon { anchors.centerIn: parent; name: "conta-branco"; size: 32; visible: face.status !== Image.Ready }
                Pixel {
                    id: face
                    anchors.fill: parent
                    source: {
                        Accounts.revision;
                        var i = Accounts.indexOfId(Accounts.defaultId);
                        return i >= 0 ? Accounts.get(i).face : "";
                    }
                }
            }
            Column {
                x: 71
                width: Math.max(0, parent.width - 71 - 40)
                anchors.verticalCenter: parent.verticalCenter
                opacity: bar.compact ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 120 } }
                T { width: parent.width; text: Launcher.accountName || "Entrar"; font.pixelSize: 17; font.weight: Font.DemiBold; color: Theme.c.onSurface }
                T { width: parent.width; text: "Gerenciar contas"; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
            }
            PixelIcon {
                x: parent.width - 36
                anchors.verticalCenter: parent.verticalCenter
                name: "expandir-branco"; size: 32
                opacity: bar.compact ? 0 : 1
            }
            MouseArea { id: acctMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.openAccounts() }
            Tip { shown: bar.compact && acctMa.containsMouse; text: Launcher.accountName || "Entrar" }
        }
    }
}
