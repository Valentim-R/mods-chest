import QtQuick
import PrismFork

FocusScope {
    id: page
    signal back()
    signal toast(string msg)
    signal openSkins()

    readonly property int inset: Math.min(48, Math.round(width * .041))
    readonly property real noticeWidth: width - 2 * inset - title.implicitWidth - 16
    readonly property bool narrow: width < 910
    readonly property real room: Math.min(1, Math.max(0, (height - 620) / 280))
    readonly property int gap: 22 + Math.round(28 * room)
    readonly property int buttonH: narrow ? 52 : 60
    readonly property var current: {
        Accounts.revision
        const i = Accounts.indexOfId(Accounts.defaultId)
        return i < 0 ? null : Accounts.get(i)
    }
    readonly property bool firstVisit: Accounts.count === 0
    property string removeId: ""
    property string removeName: ""
    readonly property var pending: {
        Accounts.revision
        const i = Accounts.indexOfId(removeId)
        return i < 0 ? null : Accounts.get(i)
    }
    function openLogin() { Accounts.startLogin(); loginModal.show() }
    function askRemove(id) {
        removeId = id
        if (!pending) return
        removeName = pending.name
        removeDialog.show()
        cancelRemove.forceActiveFocus()
    }
    function confirmRemove() {
        if (!pending || pending.busy) return
        const id = removeId
        removeDialog.hide()
        Accounts.remove(id)
        if (Accounts.indexOfId(id) < 0)
            page.toast("Conta removida do Orbis.")
    }
    Keys.onEscapePressed: page.back()
    onVisibleChanged: {
        if (visible) {
            flick.contentY = 0
            forceActiveFocus()
        } else {
            options.visible = false
            removeDialog.hide()
            offlineModal.hide()
            loginModal.hide()
        }
    }
    Connections {
        target: Accounts
        function onMessage(text) { page.toast(text) }
        function onDefaultChanged() {
            options.visible = false
            flick.contentY = 0
        }
        function onLoginFinished(ok, name) {
            if (ok) { loginModal.hide(); page.toast("Conta " + name + " adicionada.") }
        }
    }

    component Action: Btn {
        Keys.onEnterPressed: if (enabledLook) clicked()
    }
    component AccountButton: Action {
        big: true
        height: page.buttonH
    }
    component Avatar: Item {
        required property var account
        height: width
        PixelBox { anchors.fill: parent; tone: "field" }
        SkinView3D {
            anchors.fill: portrait
            faceOnly: true
            visible: portrait.status !== Image.Ready || portrait.sourceSize.width <= 1
        }
        Image {
            id: portrait
            anchors.fill: parent
            anchors.margins: 7
            source: parent.account?.face || ""
            smooth: false
            cache: false
        }
    }
    component AddButtons: Row {
        spacing: 10
        AccountButton {
            width: page.narrow ? 211 : 255
            text: "Conta Microsoft"
            icon: "criar"
            primary: true
            enabledLook: Accounts.msaSupported
            onClicked: page.openLogin()
        }
        AccountButton {
            width: page.narrow ? 180 : 219
            text: "Conta offline"
            icon: "criar"
            onClicked: {
                offName.text = ""
                offErr.text = ""
                offlineModal.show()
                offName.input.forceActiveFocus()
            }
        }
    }
    T {
        id: title
        x: page.inset
        y: 22 + Math.round(16 * page.room)
        text: "Gerenciar contas"
        font.pixelSize: page.narrow ? 34 : 40
        font.weight: Font.DemiBold
    }
    Flickable {
        id: flick
        anchors {
            left: parent.left; right: parent.right; top: title.bottom; bottom: parent.bottom
            leftMargin: page.inset; rightMargin: page.inset; topMargin: 20 + 12 * page.room; bottomMargin: 20
        }
        contentWidth: width
        contentHeight: stack.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        enabled: !options.visible && !removeDialog.open && !loginModal.open && !offlineModal.open
        Column {
            id: stack
            width: flick.width
            spacing: page.gap
            PixelBox {
                id: hero
                width: stack.width
                visible: !!page.current || page.firstVisit
                height: page.firstVisit ? 326 + 80 * page.room : 226 + 92 * page.room
                px: 5
                readonly property int pad: page.narrow ? 28 : 42
                // Mantém a lua e a casa no enquadramento, inclusive em monitores largos.
                Item {
                    anchors.fill: parent
                    anchors.margins: 8
                    clip: true
                    Rectangle { anchors.fill: parent; color: "#0D0B26" }
                    Image {
                        width: scenery.x; height: parent.height
                        source: "qrc:/qmlui/pixel/ceu-orbis.png"
                        sourceClipRect: Qt.rect(0, 0, Math.max(1, Math.min(860, width)), 278)
                        smooth: false
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#600D0B26" }
                                GradientStop { position: 1; color: "#0D0B26" }
                            }
                        }
                    }
                    Image {
                        id: scenery
                        anchors.right: parent.right
                        width: Math.min(parent.width, parent.height * (page.firstVisit ? 2.05 : 2.55))
                        height: width * sourceSize.height / Math.max(1, sourceSize.width)
                        y: Math.round(parent.height * (page.firstVisit ? .47 : .5) - height * .4)
                        source: "qrc:/qmlui/pixel/ceu-orbis.png"
                        smooth: false
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#0D0B26" }
                                GradientStop { position: .57; color: "#000D0B26" }
                            }
                        }
                    }
                }
                Column {
                    visible: page.firstVisit
                    x: hero.pad
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 22
                    T { text: "Entre no Orbis"; font.pixelSize: 38; font.weight: Font.DemiBold }
                    T {
                        text: "Use a conta Microsoft com a qual você joga Minecraft\nou crie um perfil offline neste computador."
                        font.pixelSize: page.narrow ? 17 : 19
                        lineHeight: 1.4
                        color: "#EEEAFD"
                        bottomPadding: 14
                    }
                    AddButtons {}
                }
                Item {
                    id: profile
                    visible: !!page.current
                    anchors { left: parent.left; right: parent.right; margins: hero.pad; verticalCenter: parent.verticalCenter }
                    height: avatar.height + actions.height + 16 + 16 * page.room
                    Avatar {
                        id: avatar
                        width: 98 + 28 * page.room
                        account: page.current
                    }
                    Column {
                        anchors { left: avatar.right; leftMargin: 24; right: parent.right; verticalCenter: avatar.verticalCenter }
                        spacing: page.room * 6 + 4
                        Rectangle {
                            height: 34
                            width: usage.width + 58
                            color: "#392961"
                            PixelIcon { x: 5; anchors.verticalCenter: parent.verticalCenter; name: "confirmar-branco"; size: 30 }
                            T {
                                id: usage
                                x: 42; anchors.verticalCenter: parent.verticalCenter
                                text: "Conta em uso"; font.pixelSize: 16; font.weight: Font.DemiBold
                            }
                        }
                        T {
                            width: parent.width
                            text: page.current?.name || ""
                            font.pixelSize: page.narrow || page.height < 720 ? 31 : 40
                            font.weight: Font.DemiBold
                        }
                        Row {
                            spacing: 14
                            T { text: page.current?.kind === "msa" ? "Microsoft" : "Offline"; font.pixelSize: 18; color: "#EEEAFD" }
                            Rectangle {
                                visible: page.current?.kind === "msa"
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10
                                color: stateText.color
                            }
                            T {
                                id: stateText
                                visible: page.current?.kind === "msa"
                                text: page.current?.status || ""
                                font.pixelSize: 18
                                color: page.current?.busy ? "#FFDA92" : page.current?.statusOk ? "#96F1B8" : "#FFB4AB"
                            }
                        }
                    }
                    Row {
                        id: actions
                        anchors.bottom: parent.bottom
                        spacing: 10
                        AccountButton { width: page.narrow ? 190 : 220; text: "Skins e capas"; primary: true; icon: "skins"; onClicked: page.openSkins() }
                        AccountButton {
                            width: page.narrow ? 164 : 178
                            text: "Verificar"; icon: "atualizar"
                            visible: page.current?.kind === "msa"
                            enabledLook: !!page.current && !page.current.busy
                            onClicked: Accounts.refresh(page.current.accountId)
                        }
                        AccountButton {
                            id: more
                            width: height; icon: "mais"
                            Accessible.name: "Mais opções da conta"
                            onClicked: options.show()
                        }
                    }
                }
            }
            T {
                width: parent.width
                visible: !!page.current?.error && !page.current.statusOk
                text: page.current?.error || ""
                font.pixelSize: 16
                color: Theme.c.error
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Column {
                id: otherAccounts
                width: stack.width
                visible: Accounts.count > (page.current ? 1 : 0)
                spacing: 10 + 6 * page.room
                PixelTitle { text: page.current ? "Outras contas" : "Escolha uma conta" }
                Repeater {
                    model: Accounts
                    delegate: PixelBox {
                        id: account
                        required property var model
                        visible: !model.isDefault
                        width: otherAccounts.width
                        height: 92 + 28 * page.room
                        px: 5
                        Avatar {
                            id: otherAvatar
                            anchors { left: parent.left; leftMargin: page.narrow ? 18 : 26; verticalCenter: parent.verticalCenter }
                            width: 62 + 16 * page.room
                            account: account.model
                        }
                        Column {
                            anchors { left: otherAvatar.right; leftMargin: page.narrow ? 14 : 24; right: buttons.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            spacing: 6
                            T { width: parent.width; text: account.model.name; font.pixelSize: page.narrow ? 19 : 22; font.weight: Font.DemiBold }
                            T {
                                width: parent.width
                                text: account.model.kind === "msa" ? "Microsoft · " + account.model.status : "Offline"
                                color: account.model.statusOk || account.model.busy ? "#C2BBCF" : Theme.c.error
                                font.pixelSize: 16
                            }
                        }
                        Row {
                            id: buttons
                            anchors { right: parent.right; rightMargin: page.narrow ? 18 : 30; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            AccountButton {
                                width: page.narrow ? 172 : 207
                                text: "Usar esta conta"
                                onClicked: Accounts.setDefault(account.model.accountId)
                            }
                            AccountButton {
                                width: height; icon: "excluir"
                                Accessible.name: "Remover conta " + account.model.name
                                enabledLook: !account.model.busy
                                onClicked: page.askRemove(account.model.accountId)
                            }
                        }
                    }
                }
            }
            PixelBox {
                width: stack.width
                visible: !page.firstVisit
                height: 100 + 36 * page.room
                px: 5
                Column {
                    anchors { left: parent.left; leftMargin: page.narrow ? 18 : 30; verticalCenter: parent.verticalCenter; right: add.left; rightMargin: 12 }
                    spacing: 7
                    T { width: parent.width; text: "Adicionar conta"; font.pixelSize: page.narrow ? 19 : 23; font.weight: Font.DemiBold }
                    T {
                        width: parent.width
                        text: "Escolha como entrar no Orbis."
                        color: "#C2BBCF"; font.pixelSize: page.narrow ? 14 : 17
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                    }
                }
                AddButtons {
                    id: add
                    anchors { right: parent.right; rightMargin: page.narrow ? 18 : 30; verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
    Scroll { target: flick; anchors.rightMargin: -14 }
    FocusScope {
        id: options
        anchors.fill: parent
        visible: false
        function show() {
            const pos = more.mapToItem(options, 0, more.height)
            removeAction.x = Math.min(pos.x, width - removeAction.width - page.inset)
            removeAction.y = pos.y + 6
            visible = true
            removeAction.forceActiveFocus()
        }
        function dismiss() { visible = false; more.forceActiveFocus() }
        Keys.onEscapePressed: dismiss()
        onWidthChanged: if (visible) dismiss()
        onHeightChanged: if (visible) dismiss()
        MouseArea { anchors.fill: parent; onClicked: options.dismiss() }
        AccountButton {
            id: removeAction
            text: "Remover conta"
            icon: "excluir"
            danger: true
            enabledLook: !!page.current && !page.current.busy
            onClicked: {
                options.dismiss()
                page.askRemove(page.current.accountId)
            }
        }
    }
    Modal {
        id: removeDialog
        cardWidth: 540
        title: "Remover conta?"
        text: "A conta “" + page.removeName + "” será removida do Orbis neste computador. Seus mundos e instâncias serão mantidos."
        onClosed: page.removeId = ""
        buttons: [
            Action { id: cancelRemove; big: true; text: "Cancelar"; onClicked: removeDialog.hide() },
            Action {
                big: true; danger: true
                text: "Remover conta"; icon: "excluir"
                enabledLook: !!page.pending && !page.pending.busy
                onClicked: page.confirmRemove()
            }
        ]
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
