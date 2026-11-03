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
        else if (act === "cover") coverModal.show();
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

    Connections { target: Actions; function onMessage(text) { im.toast(text) } }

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
        text: im.info.customCover ? "Essa instância usa uma imagem sua como capa."
                                  : "Escolha uma imagem do computador pra usar como capa na biblioteca (fica melhor em pé, tipo 4:5)."
        buttons: [
            Btn { text: "Cancelar"; onClicked: coverModal.hide() },
            Btn { visible: !!im.info.customCover; text: "Voltar pra capa padrão"; onClicked: { Actions.clearCover(im.instId); coverModal.hide(); im.toast("Capa padrão de volta."); } },
            Btn { primary: true; text: "Escolher imagem..."; onClicked: { coverModal.hide(); im.report(Actions.setCover(im.instId), "Capa trocada."); } }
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
                        width: gl.implicitWidth + 16; height: 26; radius: 6
                        color: gma.containsMouse || groupField.text === modelData ? Theme.c.secondaryContainer : Theme.c.surfaceContainer
                        T { id: gl; anchors.centerIn: parent; text: modelData; font.pixelSize: 12 }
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
            Row { spacing: 10; Toggle { id: copyWorlds; on: true; anchors.verticalCenter: parent.verticalCenter; onToggled: (v) => on = v } T { text: "Copiar os mundos"; font.pixelSize: 12 } }
            Row { spacing: 10; Toggle { id: copyTime; on: false; anchors.verticalCenter: parent.verticalCenter; onToggled: (v) => on = v } T { text: "Manter o tempo jogado"; font.pixelSize: 12 } }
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
                    { id: "zip", t: "Instância do Prism (.zip)", d: "Tudo: mods, configs, mundos. Abre em qualquer Prism/MultiMC." },
                    { id: "modrinth", t: "Modpack Modrinth (.mrpack)", d: "Leve: só a lista de mods. Abre a tela de exportar do Prism." },
                    { id: "curseforge", t: "Modpack CurseForge (.zip)", d: "Pra CurseForge. Abre a tela de exportar do Prism." }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 54
                    radius: 10
                    color: ema.containsMouse ? Theme.c.surfaceContainerHighest : Theme.c.surfaceContainer
                    Column {
                        anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        T { text: modelData.t; font.bold: true }
                        T { width: parent.width; text: modelData.d; font.pixelSize: 11; color: Theme.c.onSurfaceVariant }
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
            Btn { text: "Apagar"; onClicked: { deleteModal.hide(); im.report(Actions.remove(im.instId), ""); } }
        ]
    }
}
