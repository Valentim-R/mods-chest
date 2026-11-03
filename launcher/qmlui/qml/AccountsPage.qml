// Tela "Conta e skin" (Opção C v2): contas (Microsoft/offline), conta padrão, login com código,
// skins guardadas, modelo clássico/slim, capas e enviar a skin pra conta.
import QtQuick
import PrismFork

FocusScope {
    id: page
    signal back()
    signal goTab(int index)
    signal toast(string msg)
    property string selKey: ""
    property string removeId: ""
    property string removeSkinKey: ""
    property alias skins: skins
    readonly property var sel: {
        skins.count;  // depende da lista
        var i = skins.indexOfKey(selKey);
        return i >= 0 ? skins.get(i) : ({});
    }
    readonly property bool canApply: skins.ready && !!sel.key
        && (sel.key !== skins.currentKey || sel.model !== skins.currentModel || (sel.capeId || "") !== (skins.currentCape || ""))

    function openLogin() { Accounts.startLogin(); loginModal.show(); }
    function pickDefaultSkin() {
        if (skins.indexOfKey(selKey) < 0) selKey = skins.currentKey || (skins.count > 0 ? skins.get(0).key : "");
    }

    Keys.onEscapePressed: page.back()
    onVisibleChanged: if (visible) { forceActiveFocus(); pickDefaultSkin(); }

    SkinsData {
        id: skins
        active: page.visible
        onMessage: (text) => page.toast(text)
        onImported: (key) => page.selKey = key
        onListChanged: page.pickDefaultSkin()
        onAccountChanged: { page.selKey = ""; page.pickDefaultSkin(); }
    }
    Connections {
        target: Accounts
        function onMessage(text) { page.toast(text) }
        function onLoginFinished(ok, name) {
            if (ok) { loginModal.hide(); page.toast("Conta " + name + " adicionada."); }
        }
    }

    TopNav { id: nav; anchors { left: parent.left; top: parent.top; leftMargin: 24; topMargin: 14 } current: 2; onLogoClicked: page.back(); onGoTab: (i) => page.goTab(i) }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 12; bottomMargin: 26 + 14 }

        // ------------------------------------------------------------ esquerda: prévia da skin
        Column {
            id: left
            width: 300
            spacing: 14

            Rectangle {
                id: skinCard
                width: parent.width
                height: 330
                radius: 14
                clip: true
                color: Theme.c.surfaceContainer
                SmoothGradient {
                    anchors.fill: parent
                    stops: [[0.0, Qt.tint(Theme.c.background, Qt.rgba(Theme.c.primaryContainer.r, Theme.c.primaryContainer.g, Theme.c.primaryContainer.b, 0.85))],
                            [1.0, Qt.tint(Theme.c.background, Qt.rgba(Theme.c.tertiaryContainer.r, Theme.c.tertiaryContainer.g, Theme.c.tertiaryContainer.b, 0.75))]]
                }
                Row {
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 26 }
                    spacing: 22
                    visible: skins.ready && !!page.sel.key
                    Column {
                        spacing: 8
                        Pixel { width: 112; height: 224; source: { skins.capes; return skins.ready && page.sel.key ? skins.viewUrl(page.sel.key, "front", page.sel.model, page.sel.capeId || "") : ""; } }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: "frente"; font.pixelSize: 10; color: Theme.c.onSurfaceVariant }
                    }
                    Column {
                        spacing: 8
                        Pixel { width: 112; height: 224; source: { skins.capes; return skins.ready && page.sel.key ? skins.viewUrl(page.sel.key, "back", page.sel.model, page.sel.capeId || "") : ""; } }
                        T { anchors.horizontalCenter: parent.horizontalCenter; text: "costas"; font.pixelSize: 10; color: Theme.c.onSurfaceVariant }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 48
                    spacing: 8
                    visible: !skins.ready
                    T {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: Accounts.count === 0 ? "Nenhuma conta ainda" : "Conta offline"
                        font.bold: true
                    }
                    T {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        font.pixelSize: 12
                        color: Theme.c.onSurfaceVariant
                        text: Accounts.count === 0 ? "Entre com a conta Microsoft que tem o Minecraft pra jogar e trocar a skin."
                                                   : "Skin e capa só dá pra trocar com conta Microsoft. Escolha uma conta Microsoft como padrão."
                    }
                }
                Column {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
                    spacing: 2
                    visible: skins.ready
                    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: skins.accountName; font.bold: true }
                    T {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 11
                        color: Theme.c.onSurfaceVariant
                        text: page.sel.key ? (page.sel.key === skins.currentKey ? "skin em uso" : "prévia: " + page.sel.key) : ""
                    }
                }
            }

            // modelo
            Column {
                visible: skins.ready && !!page.sel.key
                spacing: 6
                T { text: "MODELO"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                Segmented {
                    options: ["Clássico", "Slim (braço fino)"]
                    current: page.sel.model === "slim" ? 1 : 0
                    onPicked: (i) => skins.setSkinModel(page.sel.key, i === 1 ? "slim" : "classic")
                }
            }
            // capas
            Column {
                visible: skins.ready && !!page.sel.key
                width: parent.width
                spacing: 6
                T { text: "CAPA" + (skins.capes.length ? "" : "  ·  essa conta não tem capas"); font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [{ id: "", alias: "Sem capa", image: "" }].concat(skins.capes)
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool chosen: (page.sel.capeId || "") === modelData.id
                            width: 44; height: 60
                            radius: 8
                            color: chosen ? Theme.c.primaryContainer : (capeMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                            border.width: chosen ? 2 : 0
                            border.color: Theme.c.primary
                            Pixel { anchors.centerIn: parent; width: 30; height: 48; visible: !!modelData.image; source: modelData.image }
                            T { anchors.centerIn: parent; visible: !modelData.image; text: modelData.id === "" ? "—" : "?"; color: Theme.c.onSurfaceVariant }
                            MouseArea {
                                id: capeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: skins.setSkinCape(page.sel.key, modelData.id)
                            }
                        }
                    }
                }
                T {
                    width: parent.width
                    text: {
                        var c = (page.sel.capeId || "");
                        if (c === "") return "Sem capa";
                        for (var i = 0; i < skins.capes.length; i++) if (skins.capes[i].id === c) return "Capa: " + skins.capes[i].alias;
                        return "";
                    }
                    font.pixelSize: 11
                    color: Theme.c.onSurfaceVariant
                }
            }
        }

        // ------------------------------------------------------------ direita: contas e skins
        Flickable {
            id: flick
            anchors { left: left.right; leftMargin: 28; right: parent.right; top: parent.top; bottom: footer.top; bottomMargin: 8 }
            contentHeight: rightCol.implicitHeight + 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: rightCol
                width: flick.width - 14
                spacing: 10

                T { text: "CONTAS"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant }
                Repeater {
                    model: Accounts
                    delegate: Rectangle {
                        id: acc
                        required property string accountId
                        required property string name
                        required property string kind
                        required property string status
                        required property bool statusOk
                        required property bool isDefault
                        required property bool busy
                        required property string face
                        required property string error
                        readonly property bool confirming: page.removeId === accountId
                        width: rightCol.width
                        height: 58
                        radius: 10
                        color: accMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
                        border.width: isDefault ? 2 : 0
                        border.color: Theme.c.primary
                        MouseArea { id: accMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (!acc.isDefault) Accounts.setDefault(acc.accountId) }
                        Rectangle {
                            id: faceBox
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            width: 34; height: 34; radius: 7
                            color: Theme.c.surfaceContainerHighest
                            clip: true
                            T { anchors.centerIn: parent; visible: faceImg.status !== Image.Ready || faceImg.source == ""; text: acc.name.charAt(0).toUpperCase(); font.bold: true; color: Theme.c.onSurfaceVariant }
                            Pixel { id: faceImg; anchors.fill: parent; source: acc.kind === "msa" ? acc.face : "" }
                        }
                        Column {
                            anchors { left: faceBox.right; leftMargin: 12; verticalCenter: parent.verticalCenter; right: accBtns.left; rightMargin: 10 }
                            spacing: 2
                            T { width: parent.width; text: acc.name; font.bold: true }
                            T {
                                width: parent.width
                                font.pixelSize: 11
                                color: Theme.c.onSurfaceVariant
                                text: (acc.kind === "msa" ? "Microsoft" : "Offline · só singleplayer e servidores piratas")
                                      + (acc.isDefault ? " · padrão" : "")
                                      + (acc.error && !acc.statusOk ? " · " + acc.error : "")
                            }
                        }
                        Row {
                            id: accBtns
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            spacing: 8
                            Tag {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !acc.confirming
                                text: acc.status
                                live: acc.busy
                                color: acc.statusOk ? Theme.c.successContainer : (acc.busy ? Theme.c.secondaryContainer : Theme.c.errorContainer)
                                fg: acc.statusOk ? Theme.c.success : (acc.busy ? Theme.c.secondary : Theme.c.onErrorContainer)
                            }
                            Btn { visible: !acc.confirming && !acc.isDefault; text: "Usar esta"; onClicked: Accounts.setDefault(acc.accountId) }
                            Btn { visible: !acc.confirming && acc.kind === "msa" && !acc.busy && accMa.containsMouse || (!acc.confirming && acc.kind === "msa" && !acc.statusOk && !acc.busy); text: "Verificar"; onClicked: Accounts.refresh(acc.accountId) }
                            Btn { visible: !acc.confirming && (accMa.containsMouse || hovered); text: "Remover"; onClicked: page.removeId = acc.accountId }
                            T { visible: acc.confirming; anchors.verticalCenter: parent.verticalCenter; text: "Remover " + acc.name + "?"; font.pixelSize: 12; color: Theme.c.error }
                            Btn { visible: acc.confirming; text: "Não"; onClicked: page.removeId = "" }
                            Btn {
                                visible: acc.confirming
                                text: "Sim, remover"
                                onClicked: { page.removeId = ""; Accounts.remove(acc.accountId); page.toast("Conta removida."); }
                            }
                        }
                    }
                }
                Row {
                    spacing: 8
                    Btn { primary: Accounts.count === 0; text: "+ Conta Microsoft"; enabledLook: Accounts.msaSupported; onClicked: page.openLogin() }
                    Btn {
                        text: "+ Conta offline"
                        onClicked: {
                            if (!Accounts.anyValid) { page.toast("Primeiro entre com uma conta Microsoft que tenha o Minecraft."); return; }
                            offName.text = ""; offErr.text = ""; offlineModal.show(); offName.input.forceActiveFocus();
                        }
                    }
                }

                Item { width: 1; height: 8 }
                Row {
                    spacing: 10
                    visible: skins.ready
                    T { text: "SUAS SKINS"; font.pixelSize: 11; font.letterSpacing: 0.9; color: Theme.c.onSurfaceVariant; anchors.verticalCenter: parent.verticalCenter }
                    T { text: skins.count + (skins.count === 1 ? " guardada" : " guardadas") + "  ·  clique pra ver, depois \"Usar esta skin\""; font.pixelSize: 11; color: Theme.c.outline; anchors.verticalCenter: parent.verticalCenter }
                }
                Flow {
                    width: rightCol.width
                    spacing: 10
                    visible: skins.ready
                    Repeater {
                        model: skins
                        delegate: Rectangle {
                            id: tile
                            required property string key
                            required property string model
                            required property string capeId
                            required property bool isCurrent
                            required property int rev
                            readonly property bool chosen: page.selKey === key
                            width: 104; height: 162
                            radius: 10
                            color: tileMa.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer
                            border.width: chosen ? 2 : 0
                            border.color: Theme.c.primary
                            Pixel {
                                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 22 }
                                width: 52; height: 104
                                source: { tile.rev; return skins.viewUrl(tile.key, "front", tile.model, ""); }
                            }
                            T {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                                horizontalAlignment: Text.AlignHCenter
                                text: tile.key
                                font.pixelSize: 11
                                color: tile.chosen ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                            }
                            Tag {
                                visible: tile.isCurrent
                                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 4 }
                                text: "em uso"
                                color: Theme.c.successContainer
                                fg: Theme.c.success
                            }
                            MouseArea { id: tileMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.selKey = tile.key }
                            Rectangle {
                                visible: !tile.isCurrent && (tileMa.containsMouse || delMa.containsMouse)
                                anchors { right: parent.right; top: parent.top; margins: 6 }
                                width: 22; height: 22; radius: 6
                                color: delMa.containsMouse ? Theme.c.errorContainer : Theme.c.surfaceContainerHighest
                                T { anchors.centerIn: parent; text: "×"; color: delMa.containsMouse ? Theme.c.onErrorContainer : Theme.c.onSurfaceVariant }
                                MouseArea { id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { page.removeSkinKey = tile.key; skinDelModal.show(); } }
                            }
                        }
                    }
                }
                Row {
                    visible: skins.ready
                    spacing: 8
                    Btn { text: "+ Do computador"; onClicked: { var k = skins.browseFile(); if (k) page.selKey = k; } }
                    Field {
                        id: getField
                        width: Math.min(340, rightCol.width - 420)
                        placeholder: "link do PNG ou nome de um jogador"
                        onAccepted: getBtn.clicked()
                    }
                    Btn {
                        id: getBtn
                        text: skins.busy ? "Baixando..." : "Baixar"
                        enabledLook: !skins.busy && getField.text.trim() !== ""
                        onClicked: {
                            var t = getField.text.trim();
                            if (!t) return;
                            if (/^https?:\/\//i.test(t) || t.indexOf("/") >= 0) skins.importUrl(t); else skins.importUser(t);
                            getField.text = "";
                        }
                    }
                    Btn { text: "Pasta"; onClicked: skins.openFolder() }
                }
            }
        }
        Scroll { target: flick }

        // ------------------------------------------------------------ rodapé
        Item {
            id: footer
            anchors { left: flick.left; right: parent.right; bottom: parent.bottom }
            height: 44
            visible: skins.ready
            T {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; right: footBtns.left; rightMargin: 12 }
                font.pixelSize: 12
                color: Theme.c.onSurfaceVariant
                text: skins.busy ? skins.busyText
                      : page.canApply ? "A skin muda na conta Microsoft (vale em todo lugar onde você joga)."
                      : "Essa é a skin que você está usando."
            }
            Row {
                id: footBtns
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Btn { text: "Voltar pra skin padrão"; onClicked: resetModal.show() }
                Btn {
                    primary: true
                    text: "Usar esta skin"
                    enabledLook: page.canApply && !Tasks.running
                    onClicked: skins.apply(page.sel.key)
                }
            }
        }
    }

    // ------------------------------------------------------------ login Microsoft
    Modal {
        id: loginModal
        title: "Entrar com a Microsoft"
        cardWidth: 620
        onClosed: Accounts.cancelLogin()
        Column {
            width: parent.width
            spacing: 14
            // erro
            Column {
                width: parent.width
                spacing: 8
                visible: Accounts.loginError !== ""
                T { width: parent.width; text: "Não deu certo:"; color: Theme.c.error; font.bold: true }
                T { width: parent.width; text: Accounts.loginError; color: Theme.c.onSurfaceVariant; wrapMode: Text.WordWrap; elide: Text.ElideNone; font.pixelSize: 12 }
            }
            // esperando o código
            T {
                visible: Accounts.loginError === "" && Accounts.loginCode === ""
                text: Accounts.loginStatus || "Pedindo um código pra Microsoft..."
                color: Theme.c.onSurfaceVariant
            }
            // código
            Row {
                visible: Accounts.loginError === "" && Accounts.loginCode !== ""
                width: parent.width
                spacing: 20
                Column {
                    width: parent.width - qrBox.width - 20
                    spacing: 10
                    T { text: "1. Abra o site da Microsoft no celular ou no PC"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                    Row {
                        spacing: 8
                        Btn { primary: true; text: "Abrir " + Accounts.loginLink.replace("https://www.", ""); onClicked: Accounts.openLoginPage() }
                    }
                    T { text: "2. Digite este código (ou aponte a câmera pro QR):"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12; topPadding: 4 }
                    Row {
                        spacing: 12
                        Rectangle {
                            width: codeText.implicitWidth + 32
                            height: 54
                            radius: 10
                            color: Theme.c.surfaceContainer
                            border.width: 1
                            border.color: Theme.c.outlineVariant
                            T {
                                id: codeText
                                anchors.centerIn: parent
                                text: Accounts.loginCode
                                font.pixelSize: 28
                                font.bold: true
                                font.letterSpacing: 4
                                color: Theme.c.primary
                            }
                        }
                        Btn {
                            id: copyBtn
                            property bool copied: false
                            anchors.verticalCenter: parent.verticalCenter
                            text: copied ? "Copiado ✓" : "Copiar"
                            onClicked: { Accounts.copyText(Accounts.loginCode); copied = true; copyTimer.restart(); }
                            Timer { id: copyTimer; interval: 2000; onTriggered: copyBtn.copied = false }
                        }
                    }
                    T {
                        width: parent.width
                        text: Accounts.loginStatus
                        color: Theme.c.outline
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                    }
                }
                Rectangle {
                    id: qrBox
                    width: 168; height: 168
                    radius: 10
                    color: "white"
                    Pixel { anchors.fill: parent; anchors.margins: 6; source: Accounts.loginQr }
                }
            }
            T {
                width: parent.width
                visible: Accounts.loginError === "" && Accounts.loginBrowserUrl !== ""
                text: "Prefere o navegador deste PC? <a href=\"x\">Entrar pelo navegador</a> (ele volta sozinho pro launcher)."
                textFormat: Text.StyledText
                linkColor: Theme.c.primary
                color: Theme.c.onSurfaceVariant
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                onLinkActivated: Accounts.openBrowserLogin()
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
            }
        }
        buttons: [
            Btn { visible: Accounts.loginError !== ""; text: "Tentar de novo"; onClicked: Accounts.startLogin() },
            Btn { text: Accounts.loginError !== "" ? "Fechar" : "Cancelar"; onClicked: loginModal.hide() }
        ]
    }

    // ------------------------------------------------------------ conta offline
    Modal {
        id: offlineModal
        title: "Conta offline"
        text: "Pra jogar sozinho ou em servidor que aceita offline. O nome aparece no jogo."
        Column {
            width: parent.width
            spacing: 8
            Field { id: offName; width: parent.width; placeholder: "nome no jogo (3 a 16 letras, números ou _)"; onAccepted: offOk.clicked() }
            T { id: offErr; width: parent.width; visible: text !== ""; color: Theme.c.error; font.pixelSize: 12; wrapMode: Text.WordWrap; elide: Text.ElideNone }
        }
        buttons: [
            Btn { text: "Cancelar"; onClicked: offlineModal.hide() },
            Btn {
                id: offOk
                primary: true
                text: "Criar"
                onClicked: {
                    var err = Accounts.addOffline(offName.text);
                    if (err) offErr.text = err;
                    else { offlineModal.hide(); page.toast("Conta offline " + offName.text.trim() + " criada."); }
                }
            }
        ]
    }

    Modal {
        id: skinDelModal
        title: "Apagar a skin \"" + page.removeSkinKey + "\"?"
        text: "Vai pra lixeira. A skin da sua conta não muda."
        buttons: [
            Btn { text: "Cancelar"; onClicked: skinDelModal.hide() },
            Btn {
                text: "Apagar"
                onClicked: {
                    if (skins.removeSkin(page.removeSkinKey)) { if (page.selKey === page.removeSkinKey) page.selKey = ""; page.pickDefaultSkin(); page.toast("Skin apagada."); }
                    skinDelModal.hide();
                }
            }
        ]
    }

    Modal {
        id: resetModal
        title: "Voltar pra skin padrão?"
        text: "Sua conta volta pra skin padrão da Mojang (Steve/Alex e cia). As skins guardadas aqui continuam."
        buttons: [
            Btn { text: "Cancelar"; onClicked: resetModal.hide() },
            Btn { text: "Voltar pra padrão"; onClicked: { resetModal.hide(); skins.resetSkin(); } }
        ]
    }
}
