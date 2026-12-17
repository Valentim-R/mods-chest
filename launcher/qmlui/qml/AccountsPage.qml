import QtQuick
import PrismFork

FocusScope {
    id: page
    signal back()
    signal toast(string msg)
    property string removeId: ""
    function openLogin() { Accounts.startLogin(); loginModal.show(); }
    Keys.onEscapePressed: page.back()
    onVisibleChanged: if (visible) forceActiveFocus()
    Connections {
        target: Accounts
        function onMessage(text) { page.toast(text) }
        function onLoginFinished(ok, name) {
            if (ok) { loginModal.hide(); page.toast("Conta " + name + " adicionada."); }
        }
    }

    component Action: Btn {
        activeFocusOnTab: enabledLook
        Keys.onReturnPressed: if (enabledLook) clicked()
        Keys.onSpacePressed: if (enabledLook) clicked()
        Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.c.primary; visible: parent.activeFocus }
    }
    Item {
        anchors.fill: parent
        anchors.margins: Math.min(48, page.width * 0.04)
        T { id: title; text: "Gerenciar contas"; font.bold: true; font.pixelSize: 34 }
        Flickable {
            id: flick
            anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: 32; bottom: parent.bottom; bottomMargin: 8 }
            contentHeight: rightCol.implicitHeight + 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: rightCol
                width: flick.width - 14
                spacing: 10

                PixelTitle { text: "Contas" }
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
                        color: "transparent"
                        PixelBox { anchors.fill: parent; hot: accMa.containsMouse; tone: acc.isDefault ? "primary" : "card" }
                        border.width: isDefault ? 2 : 0
                        border.color: Theme.c.primary
                        MouseArea { id: accMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (!acc.isDefault) Accounts.setDefault(acc.accountId) }
                        Rectangle {
                            id: faceBox
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            width: 34; height: 34; radius: 0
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
                                text: (acc.kind === "msa" ? "Microsoft" : "Offline")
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
                                visible: !acc.confirming && page.width > 870
                                text: acc.status
                                live: acc.busy
                                color: acc.statusOk ? Theme.c.successContainer : (acc.busy ? Theme.c.secondaryContainer : Theme.c.errorContainer)
                                fg: acc.statusOk ? Theme.c.success : (acc.busy ? Theme.c.secondary : Theme.c.onErrorContainer)
                            }
                            Action { visible: !acc.confirming && !acc.isDefault; text: "Usar esta"; onClicked: Accounts.setDefault(acc.accountId) }
                            Action { visible: !acc.confirming && acc.kind === "msa" && !acc.busy; text: "Verificar"; onClicked: Accounts.refresh(acc.accountId) }
                            Action { visible: !acc.confirming; text: "Remover"; onClicked: page.removeId = acc.accountId }
                            T { visible: acc.confirming; anchors.verticalCenter: parent.verticalCenter; text: "Remover " + acc.name + "?"; font.pixelSize: 12; color: Theme.c.error }
                            Action { visible: acc.confirming; text: "Não"; onClicked: page.removeId = "" }
                            Action {
                                visible: acc.confirming
                                text: "Sim, remover"
                                onClicked: { page.removeId = ""; Accounts.remove(acc.accountId); page.toast("Conta removida."); }
                            }
                        }
                    }
                }
                Row {
                    spacing: 8
                    Action { primary: Accounts.count === 0; text: "+ Conta Microsoft"; enabledLook: Accounts.msaSupported; onClicked: page.openLogin() }
                    Action {
                        text: "+ Conta offline"
                        onClicked: {
                            offName.text = ""; offErr.text = ""; offlineModal.show(); offName.input.forceActiveFocus();
                        }
                    }
                }
            }
        }
        Scroll { target: flick }
    }
    // ------------------------------------------------------------ login Microsoft
    Modal {
        id: loginModal
        title: "Entrar com a Microsoft"
        cardWidth: Math.min(620, page.width - 20)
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
                        Action { primary: true; text: "Abrir " + Accounts.loginLink.replace("https://www.", ""); onClicked: Accounts.openLoginPage() }
                    }
                    T { text: "2. Digite este código (ou aponte a câmera pro QR):"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12; topPadding: 4 }
                    Row {
                        spacing: 12
                        Rectangle {
                            width: codeText.implicitWidth + 32
                            height: 54
                            radius: 0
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
                        Action {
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
                    radius: 0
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
            Action { visible: Accounts.loginError !== ""; text: "Tentar de novo"; onClicked: Accounts.startLogin() },
            Action { text: Accounts.loginError !== "" ? "Fechar" : "Cancelar"; onClicked: loginModal.hide() }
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
            Action { text: "Cancelar"; onClicked: offlineModal.hide() },
            Action {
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
}
