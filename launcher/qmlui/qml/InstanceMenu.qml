// Ações do menu "⋯" da instância, cada uma numa caixinha dentro da janela.
import QtQuick

Item {
    id: im
    property string instId: ""
    property var info: ({})
    signal toast(string msg)
    function run(act, id) {
        instId = id;
        info = Actions.info(id);
        if (!info.name) return;
        if (act === "rename") { renameField.text = info.name; renameModal.show(); renameField.input.forceActiveFocus(); renameField.input.selectAll(); }
        else if (act === "icon") { iconPick.current = info.iconKey; iconPick.show(); }
        else if (act === "cover") {
            coverModal.choice = coverModal.biomes.some(b => b[0] === info.biome) ? info.biome : "";
            coverModal.show();
        }
        else if (act === "group") { groupField.text = info.group; groupModal.show(); groupField.input.forceActiveFocus(); }
        else if (act === "copy") { copyName.text = info.name + " (cópia)"; copyGroup.text = info.group; copyWorlds.on = true; copyTime.on = false; copyModal.show(); }
        else if (act === "export") exportModal.show();
        else if (act === "delete") {
            if (info.running) { toast("Feche o jogo antes de apagar."); return; }
            deleteModal.show();
        }
    }
    function report(err, okMsg) {
        if (err && err !== "-") toast(err);
        else if (!err && okMsg) toast(okMsg);
    }

    readonly property bool showing: renameModal.visible || iconPick.visible || coverModal.visible ||
                                    groupModal.visible || copyModal.visible || exportModal.visible || deleteModal.visible

    Modal {
        id: renameModal
        title: "Renomear"
        Field { id: renameField; width: parent.width; onAccepted: renameOk.clicked() }
        buttons: [
            Btn { text: "Cancelar"; onClicked: renameModal.hide() },
            Btn { id: renameOk; primary: true; text: "Salvar"; onClicked: { im.report(Actions.rename(im.instId, renameField.text), ""); renameModal.hide(); } }
        ]
    }

    IconPicker { id: iconPick; onPicked: (k) => { Actions.setIcon(im.instId, k); im.toast("Ícone trocado."); } }

    Modal {
        id: coverModal
        title: "Capa da instância"
        cardWidth: 1110
        property string choice: ""
        readonly property var biomes: [
            ["nether", "Nether"],
            ["praia", "Praia"],
            ["mar-quente", "Mar quente"],
            ["cerejeiras", "Cerejeiras"],
            ["mansao", "Mansão"]
        ]
        function applyChoice() {
            if (!choice) return
            const error = Actions.setCover(im.instId, choice)
            if (!error) hide()
            im.report(error, "Capa trocada.")
        }
        Grid {
            id: gallery
            width: parent.width
            columns: width < 760 ? 2 : coverModal.biomes.length
            spacing: 12
            Repeater {
                model: coverModal.visible ? coverModal.biomes : []
                delegate: MouseArea {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: coverModal.choice === modelData[0]
                    width: Math.floor((gallery.width + gallery.spacing) / gallery.columns) - gallery.spacing
                    readonly property int caption: width < 161 ? 51 : 39
                    height: Math.round(width * 9 / 16) + caption + 3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    activeFocusOnTab: true
                    onClicked: coverModal.choice = modelData[0]
                    Keys.onReturnPressed: clicked(null)
                    Keys.onSpacePressed: clicked(null)
                    Accessible.name: modelData[1]
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: chosen
                    Accessible.onPressAction: clicked(null)
                    PixelBox {
                        anchors.fill: parent
                        tone: swatch.chosen ? "selected" : "control"
                        hot: swatch.containsMouse
                    }
                    Image {
                        anchors { fill: parent; margins: 5; bottomMargin: swatch.caption }
                        source: "qrc:/qmlui/pixel/biomas/" + swatch.modelData[0] + ".png"
                        fillMode: Image.PreserveAspectCrop
                        smooth: false; clip: true
                    }
                    T {
                        width: parent.width - 12
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                        height: swatch.caption - 4
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: swatch.width < 140 ? 13 : swatch.width < 181 ? 14 : 15
                        font.weight: Font.DemiBold
                        text: swatch.modelData[1]
                    }
                    Rectangle {
                        visible: swatch.chosen
                        anchors { top: parent.top; right: parent.right; margins: 5 }
                        width: 28; height: 28; color: Theme.c.selectionEdge
                        PixelIcon { anchors.centerIn: parent; name: "confirmar-branco"; size: 20 }
                    }
                    Rectangle {
                        anchors.fill: parent; color: "transparent"
                        border.color: Theme.c.primary; border.width: 2
                        visible: swatch.activeFocus || swatch.chosen
                    }
                }
            }
        }
        buttons: [
            Btn {
                text: "Escolher do computador"
                onClicked: {
                    const error = Actions.setCover(im.instId)
                    if (!error) coverModal.hide()
                    im.report(error, "Capa trocada.")
                }
            },
            Btn { visible: !!im.info.customCover; text: "Restaurar padrão"; onClicked: { Actions.clearCover(im.instId); coverModal.hide(); im.toast("Capa padrão de volta.") } },
            Btn { text: "Cancelar"; onClicked: coverModal.hide() },
            Btn {
                primary: true; text: "Aplicar"; icon: "confirmar"; width: 148
                enabledLook: !!coverModal.choice && coverModal.choice !== im.info.biome
                onClicked: coverModal.applyChoice()
            }
        ]
    }

    Modal {
        id: groupModal
        title: "Mudar grupo"
        text: "Deixe vazio pra tirar do grupo."
        Column {
            width: parent.width
            spacing: 8
            Field { id: groupField; width: parent.width; placeholder: "nome do grupo"; onAccepted: groupOk.clicked() }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: Actions.groups
                    delegate: Rectangle {
                        required property string modelData
                        width: Math.min(parent.width, gl.implicitWidth + 26); height: 44; radius: 0
                        color: gma.containsMouse || groupField.text === modelData ? Theme.c.secondaryContainer : Theme.c.surfaceContainer
                        T { id: gl; width: parent.width - 26; anchors.centerIn: parent; text: modelData; font.pixelSize: 15 }
                        MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: groupField.text = modelData }
                    }
                }
            }
        }
        buttons: [
            Btn { text: "Cancelar"; onClicked: groupModal.hide() },
            Btn { id: groupOk; primary: true; text: "Salvar"; onClicked: { Actions.setGroup(im.instId, groupField.text); groupModal.hide(); } }
        ]
    }

    Modal {
        id: copyModal
        title: "Copiar \"" + (im.info.name || "") + "\""
        Column {
            width: parent.width
            spacing: 10
            Field { id: copyName; width: parent.width; placeholder: "nome da cópia" }
            Field { id: copyGroup; width: parent.width; placeholder: "grupo (opcional)" }
            Row {
                width: parent.width; spacing: 10
                T { width: parent.width - 95; text: "Copiar os mundos"; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                Toggle { id: copyWorlds; on: true; anchors.verticalCenter: parent.verticalCenter; onToggled: (v) => on = v }
            }
            Row {
                width: parent.width; spacing: 10
                T { width: parent.width - 95; text: "Manter o tempo jogado"; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                Toggle { id: copyTime; on: false; anchors.verticalCenter: parent.verticalCenter; onToggled: (v) => on = v }
            }
        }
        buttons: [
            Btn { text: "Cancelar"; onClicked: copyModal.hide() },
            Btn { primary: true; text: "Copiar"; onClicked: { copyModal.hide(); im.report(Actions.copy(im.instId, copyName.text, copyGroup.text, copyWorlds.on, copyTime.on), ""); } }
        ]
    }

    Modal {
        id: exportModal
        title: "Exportar \"" + (im.info.name || "") + "\""
        cardWidth: 520
        Column {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    { id: "zip", t: "Instância do Prism (.zip)", d: "Inclui mods, configurações e mundos." },
                    { id: "modrinth", t: "Modpack Modrinth (.mrpack)", d: "Abre as opções de exportação para o Modrinth." },
                    { id: "curseforge", t: "Modpack CurseForge (.zip)", d: "Abre as opções de exportação para o CurseForge." }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 72
                    radius: 0
                    color: "transparent"
                    PixelBox { anchors.fill: parent; tone: "control"; hot: ema.containsMouse }
                    Column {
                        anchors { left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        T { text: modelData.t; font.pixelSize: 16; font.bold: true }
                        T { width: parent.width; text: modelData.d; font.pixelSize: 14; color: Theme.c.onSurfaceVariant }
                    }
                    MouseArea {
                        id: ema
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            exportModal.hide();
                            if (modelData.id === "zip") im.report(Actions.exportZip(im.instId), "");
                            else Actions.exportPack(im.instId, modelData.id);
                        }
                    }
                }
            }
        }
        buttons: [ Btn { text: "Cancelar"; onClicked: exportModal.hide() } ]
    }

    Modal {
        id: deleteModal
        title: "Apagar \"" + (im.info.name || "") + "\"?"
        text: "Mods, mundos e configurações dessa instância vão pra lixeira do sistema (dá pra recuperar por lá)."
        buttons: [
            Btn { text: "Cancelar"; onClicked: deleteModal.hide() },
            Btn { danger: true; text: "Apagar"; onClicked: { deleteModal.hide(); im.report(Actions.remove(im.instId), ""); } }
        ]
    }
}
