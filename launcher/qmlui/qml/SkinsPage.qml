// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: page
    signal back()
    signal toast(string msg)
    readonly property real unit: height / 900
    readonly property real margin: Math.min(50, width * .043)
    readonly property bool small: width < 830
    property bool capesTab: false
    property string key: ""
    property string variant: "classic"
    property string capeId: ""
    property bool standard: false
    property bool touched: false        // a pessoa já escolheu algo: daí em diante a conta não mexe no rascunho
    readonly property bool dialogOpen: add.open || menu.open || removeDialog.open || rename.open
    property var result: null
    property string previousVariant: "classic"
    property string notice: ""
    property string editing: ""
    property int revision: 0
    readonly property var selected: {
        revision
        const i = skins.indexOfKey(key)
        return i < 0 ? null : skins.get(i)
    }
    readonly property var cape: skins.capes.find(c => c.id === capeId)
    readonly property string displayName: result ? result.name : standard || !key ? "Padrão" : key
    readonly property bool changed: standard || capeId !== skins.currentCape ||
                                    (!!selected && (key !== skins.currentKey || variant !== skins.currentModel))
    readonly property bool canApply: skins.ready && !skins.busy && !result && changed

    // a conta terminou de atualizar (ou mudou em outro lugar) e ninguém escolheu nada ainda: acompanha
    function follow() {
        if (visible && !touched && !result && !skins.busy) {
            const text = notice
            restore()
            notice = text
        }
    }
    function restore() {
        touched = false
        result = null
        standard = false
        key = skins.currentKey
        variant = skins.currentModel
        capeId = skins.currentCape
        notice = ""
    }
    function selectSkin(name) {
        touched = true
        result = null
        standard = false
        key = name
        variant = selected ? selected.model : "classic"
        notice = ""
    }
    function search() {
        if (!searchBtn.enabledLook) return
        notice = ""
        leaveResult()
        skins.importUser(nick.text)
    }
    function leaveResult() {
        if (!result) return
        result = null
        variant = previousVariant
    }
    function revealSelected() {
        if (!visible) return
        const i = capesTab ? skins.capes.findIndex(c => c.id === capeId) : skins.indexOfKey(key)
        if (i >= 0) grid.positionViewAtIndex(i,GridView.Contain)
        else grid.positionViewAtBeginning()
    }
    function tab(showCapes) {
        if (capesTab === showCapes) return
        leaveResult()
        capesTab = showCapes
        Qt.callLater(page.revealSelected)
        preview.face(showCapes ? Math.PI : 0)
    }
    Keys.onEscapePressed: back()
    onVisibleChanged: {
        if (visible) {
            skins.active = true
            restore()
            capesTab = false
            nick.text = ""
            preview.reset()
            preview.forceActiveFocus()
            Qt.callLater(page.revealSelected)
        } else {
            spin.stop()
            skins.active = false
            add.hide()
            menu.hide()
            removeDialog.hide()
            rename.hide()
        }
    }
    Connections {
        target: Accounts
        function onDefaultChanged() {
            if (page.visible && page.owner !== Accounts.defaultId) {
                page.owner = Accounts.defaultId
                skins.reload()
                page.restore()
            }
        }
    }
    property string owner: ""
    SkinsData {
        id: skins
        onActiveChanged: if (active) page.owner = Accounts.defaultId
        onListChanged: { page.revision++; Qt.callLater(page.follow) }
        onAccountChanged: Qt.callLater(page.follow)
        onMessage: text => page.notice = text
        onImported: name => {
            const chosenModel = page.variant
            const fromSearch = !!page.result
            page.selectSkin(name)
            if (fromSearch) page.variant = chosenModel
            grid.positionViewAtIndex(skins.indexOfKey(name),GridView.Contain)
        }
        onFound: (name,path,model) => {
            if (!page.visible) return
            page.previousVariant = page.variant
            page.result = {name:name, path:path, model:model}
            page.standard = false
            page.variant = model
            preview.face(0)
        }
        onApplied: {
            page.restore()
            page.toast("Alterações salvas.")
        }
    }

    component Action: Btn {
        activeFocusOnTab: enabledLook
        Keys.onReturnPressed: if (enabledLook) clicked()
        Keys.onSpacePressed: if (enabledLook) clicked()
        Rectangle { anchors.fill: parent; visible: parent.activeFocus; color: "transparent"; border.color: Theme.c.primary }
    }
    component Hit: MouseArea {
        activeFocusOnTab: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Keys.onReturnPressed: clicked(null)
        Keys.onSpacePressed: clicked(null)
        Rectangle { anchors.fill: parent; z: 5; visible: parent.activeFocus; color: "transparent"; border.color: Theme.c.primary }
    }
    component Heading: PixelTitle {
        font.pixelSize: page.small ? 17 : 22
    }
    component Hint: T {
        width: parent.width
        color: "#B6BAB5"
        font.pixelSize: page.small ? 11 : 13
    }

    T {
        x: page.margin; y: 41 * page.unit
        text: "Skins e capas"
        font.pixelSize: Math.min(40, 43 * page.unit)
        font.bold: true
    }
    PixelBox {
        id: card
        enabled: !page.dialogOpen
        x: page.margin; y: 130 * page.unit
        width: Math.min(page.width * (page.small ? .357 : .376), page.height * .6)
        height: 714 * page.unit
        Item {
            id: scene
            HoverHandler { id: hover }
            anchors { fill: parent; margins: 7; bottomMargin: 119 * page.unit }
            clip: true
            Image { anchors.fill: parent; source: "pixel/cenario.png"; fillMode: Image.PreserveAspectCrop; smooth: false }
            Rectangle { anchors.fill: parent; color: "#730B0B18" }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * .875; width: parent.width * .43; height: parent.height * .05
                radius: width; color: "#65000000"
            }
            SkinView3D {
                id: preview
                anchors.fill: parent
                skinPath: page.result ? page.result.path : page.selected && !page.standard ? page.selected.path : ""
                revision: page.revision
                modelName: page.variant
                capePath: page.cape ? page.cape.path : ""
                activeFocusOnTab: true
                Keys.onLeftPressed: turn(-Math.PI)
                Keys.onRightPressed: turn(Math.PI)
                Keys.onUpPressed: pitch = Math.max(-.6, pitch - .1)
                Keys.onDownPressed: pitch = Math.min(.6, pitch + .1)
                property real vyaw: .25
                property real vpitch: 0
                readonly property real target: hover.hovered ? 0 : .25
                function reset() {
                    spin.stop()
                    yaw = -.48
                    pitch = .12
                    vyaw = target
                    vpitch = 0
                }
                function turn(delta) {
                    spin.stop()
                    vyaw = vpitch = 0
                    spin.to = yaw + delta
                    spin.start()
                }
                function face(angle) {
                    turn(Math.atan2(Math.sin(angle-yaw), Math.cos(angle-yaw)))
                    pitch = .12
                }
                NumberAnimation { id: spin; target: preview; property: "yaw"; duration: 440; easing.type: Easing.InOutCubic }
                Timer {
                    repeat: true
                    property double last: 0
                    readonly property bool fast: Math.abs(preview.vyaw-preview.target) > .01 || Math.abs(preview.vpitch) > .01 ||
                                                 (!hover.hovered && Math.abs(preview.pitch-.12) > .01)
                    interval: fast ? 16 : 32
                    running: page.visible && page.Window.visibility !== Window.Minimized && page.Window.visibility !== Window.Hidden && !drag.pressed && !spin.running &&
                             (!hover.hovered || preview.vyaw !== 0 || preview.vpitch !== 0)
                    onRunningChanged: last = Date.now()
                    onTriggered: {
                        const now = Date.now()
                        const dt = Math.min(.05, (now-last)/1000)
                        last = now
                        preview.vyaw += (preview.target-preview.vyaw)*(1-Math.exp(-dt/(hover.hovered ? .35 : 1.2)))
                        if (hover.hovered && Math.abs(preview.vyaw)<.002) preview.vyaw = 0
                        preview.vpitch *= Math.exp(-dt/.6)
                        if (Math.abs(preview.vpitch)<.002) preview.vpitch = 0
                        if (!hover.hovered && Math.abs(preview.vpitch)<.05)
                            preview.pitch += (.12-preview.pitch)*(1-Math.exp(-dt/2.5))
                        preview.yaw += preview.vyaw*dt
                        preview.pitch = Math.max(-.6,Math.min(.6,preview.pitch+preview.vpitch*dt))
                    }
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real lx
                    property real ly
                    property double lt
                    onPressed: m => {
                        preview.forceActiveFocus()
                        spin.stop()
                        preview.vyaw = preview.vpitch = 0
                        lx = m.x; ly = m.y; lt = Date.now()
                    }
                    onPositionChanged: m => {
                        if (!pressed) return
                        const now = Date.now(), dt = Math.max(.008,(now-lt)/1000)
                        const dy = (m.x-lx)*.008, dp = (m.y-ly)*.008
                        preview.yaw += dy
                        preview.pitch = Math.max(-.6,Math.min(.6,preview.pitch+dp))
                        preview.vyaw = preview.vyaw*.6+dy/dt*.4
                        preview.vpitch = preview.vpitch*.6+dp/dt*.4
                        lx = m.x; ly = m.y; lt = now
                    }
                    function releaseSpin() {
                        if (Date.now()-lt>80) {
                            preview.vyaw = preview.target
                            preview.vpitch = 0
                        }
                        preview.vyaw = Math.max(-6,Math.min(6,preview.vyaw))
                        preview.vpitch = Math.max(-4,Math.min(4,preview.vpitch))
                    }
                    onReleased: releaseSpin()
                    onCanceled: releaseSpin()
                    onDoubleClicked: preview.face(0)
                }
            }
            Repeater {
                model: 2
                Action {
                    required property int index
                    width: page.small ? 32 : 46; height: width
                    x: index ? scene.width-width-10 : 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: index ? "❯" : "❮"
                    onClicked: preview.turn(index ? Math.PI : -Math.PI)
                }
            }
        }
        Row {
            x: page.small ? 14 : 25
            y: scene.y + scene.height + (card.height-scene.y-scene.height-height)/2
            spacing: 15
            SkinView3D {
                id: faceIcon
                width: page.small ? 36 : 50; height: width
                bust: true
                skinPath: preview.skinPath
                modelName: page.variant
                revision: page.revision
            }
            Column {
                width: card.width-2*parent.x-faceIcon.width-15
                spacing: 5
                T { width: parent.width; text: skins.accountName || "Sem conta"; font.bold: true; font.pixelSize: page.small ? 16 : 19 }
                Hint { text: page.displayName + "  ·  " + (page.cape ? page.cape.alias : "Sem capa") }
            }
        }
    }

    Item {
        id: panel
        anchors { left: card.right; leftMargin: page.width*.0376; right: parent.right; rightMargin: page.margin; top: card.top; bottom: card.bottom }
        enabled: !skins.busy && !page.dialogOpen
        Row {
            width: parent.width
            Repeater {
                model: ["Skins","Capas"]
                Hit {
                    required property int index
                    required property string modelData
                    readonly property bool chosen: page.capesTab === (index === 1)
                    width: panel.width/2; height: 55*page.unit
                    Rectangle { anchors.fill: parent; color: parent.chosen ? "#28213D" : parent.containsMouse ? "#242424" : "#181818" }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 3; color: parent.chosen ? "#B997FF" : "#333333" }
                    T { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 16; font.bold: parent.chosen }
                    onClicked: page.tab(index === 1)
                }
            }
        }
        Item {
            anchors.fill: parent
            visible: !page.capesTab
            Heading { y: 90*page.unit; text: "Buscar skin por nick" }
            Field {
                id: nick
                y: 138*page.unit; height: 58*page.unit; width: panel.width-searchBtn.width-14
                placeholder: "Nick do jogador"
                onEdited: { page.notice = ""; page.leaveResult() }
                input.activeFocusOnTab: true
                input.anchors.leftMargin: 40
                onAccepted: page.search()
                PixelIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: "buscar-branco"; size: 18 }
            }
            Action {
                id: searchBtn
                anchors.right: parent.right
                y: nick.y; width: Math.max(88,panel.width*.26); height: nick.height
                text: "Buscar"; primary: true
                enabledLook: !!skins.accountName && nick.text.trim().length > 0 && !skins.busy
                onClicked: page.search()
            }
            Hint {
                y: 208*page.unit
                text: page.notice || (page.result ? "Voltar às minhas skins" : "Digite o nick usado no Minecraft Java.")
                color: page.notice ? Theme.c.error : page.result ? Theme.c.primary : "#B6BAB5"
                Hit { anchors.fill: parent; visible: !!page.result; onClicked: { page.leaveResult() } }
            }
            Heading { y: 268*page.unit; text: page.result ? "Skin encontrada" : "Minhas skins" }
            Hit {
                anchors.right: parent.right
                y: 263*page.unit; width: 104; height: 34
                visible: !page.result && !!skins.accountName
                T { anchors.centerIn: parent; text: "+ Adicionar"; color: parent.containsMouse ? "white" : Theme.c.primary; font.bold: true }
                onClicked: { link.text = ""; add.show() }
            }
            PixelBox {
                visible: !!page.result
                y: 320*page.unit; width: parent.width; height: 152*page.unit
                SkinView3D { id: found; x: 15; anchors.verticalCenter: parent.verticalCenter; width: parent.height*.62; height: width; skinPath: preview.skinPath; modelName: page.variant; bust: true }
                Column {
                    x: found.x+found.width+12; width: parent.width-x-130
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    T { width: parent.width; text: page.result ? page.result.name : ""; font.bold: true; font.pixelSize: 17 }
                    Hint { text: "Minecraft Java" }
                }
                Action { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: "Usar skin"; primary: true; onClicked: skins.confirmUser() }
            }
            Heading { y: 511*page.unit; text: "Modelo dos braços" }
            Row {
                y: 558*page.unit; spacing: 12
                Repeater {
                    model: ["Clássico","Fino"]
                    PixelBox {
                        required property int index
                        required property string modelData
                        width: (panel.width-12)/2; height: 60*page.unit
                        tone: check.checked ? "primary" : "control"
                        hot: check.containsMouse
                        FilterCheck {
                            id: check
                            anchors { fill: parent; leftMargin: page.small ? 9 : 17 }
                            checked: page.variant === (index ? "slim" : "classic")
                            label: modelData
                            activeFocusOnTab: true
                            Keys.onReturnPressed: clicked(null)
                            Keys.onSpacePressed: clicked(null)
                            onClicked: { page.touched = true; page.standard = false; page.variant = index ? "slim" : "classic" }
                            Rectangle { anchors.fill: parent; visible: check.activeFocus; border.color: Theme.c.primary; color: "transparent" }
                        }
                        T { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: index ? "3 px" : "4 px"; color: "#C1BDCB"; font.pixelSize: 12 }
                    }
                }
            }
        }
        Item {
            anchors.fill: parent; visible: page.capesTab
            Heading { y: 101*page.unit; text: "Minhas capas" }
            Hint { y: 148*page.unit; text: "Escolha uma capa da sua conta ou use a skin sem capa." }
            Heading { y: 480*page.unit; text: "Capa selecionada" }
            T { y: 525*page.unit; width: parent.width; text: page.cape ? page.cape.alias : "Sem capa"; font.bold: true }
        }

        GridView {
            id: grid
            visible: page.capesTab || !page.result
            y: (page.capesTab ? 210 : 320)*page.unit
            width: parent.width
            height: (page.capesTab ? 216 : 158)*page.unit
            cellWidth: width/4
            cellHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            snapMode: GridView.SnapToRow
            model: page.capesTab ? skins.capes.concat([{id:"",alias:"Sem capa",image:""}]) : skins
            delegate: Hit {
                id: tile
                required property int index
                readonly property var entry: {
                    page.revision
                    return page.capesTab ? (skins.capes[index] || {id:"",alias:"Sem capa",image:""}) : skins.get(index)
                }
                readonly property bool chosen: page.capesTab ? page.capeId === entry.id : !page.standard && page.key === entry.key
                width: grid.cellWidth-8
                height: grid.cellHeight-5
                onClicked: {
                    if (page.capesTab) { page.touched = true; page.standard = false; page.capeId = entry.id; page.notice = "" }
                    else page.selectSkin(entry.key)
                }
                onActiveFocusChanged: if (activeFocus) grid.positionViewAtIndex(index,GridView.Contain)
                PixelBox { anchors.fill: parent; tone: tile.chosen ? "primary" : "card"; hot: tile.containsMouse }
                Item {
                    anchors { fill: parent; margins: 5; bottomMargin: page.small ? 26 : 35 }
                    clip: true
                    Rectangle { anchors.fill: parent; color: tile.chosen ? "#272239" : "#272727" }
                    SkinView3D {
                        visible: !page.capesTab; anchors.fill: parent; bust: true; yaw: -.36
                        skinPath: tile.entry.path || ""; modelName: tile.chosen ? page.variant : tile.entry.model || "classic"
                        revision: page.revision
                    }
                    Pixel { visible: page.capesTab; anchors.centerIn: parent; width: parent.width*.75; height: parent.height*.8; source: tile.entry.image || "" }
                    T { visible: page.capesTab && !tile.entry.id; anchors.centerIn: parent; text: "⊘"; font.pixelSize: 26 }
                    Rectangle {
                        visible: tile.chosen; anchors.right: parent.right; width: 22; height: 22; color: "#443471"
                        PixelIcon { anchors.centerIn: parent; name: "confirmar-branco"; size: 16 }
                    }
                }
                T {
                    anchors { left: parent.left; leftMargin: 6; right: parent.right; rightMargin: page.capesTab ? 6 : 24; bottom: parent.bottom; bottomMargin: page.small ? 7 : 10 }
                    horizontalAlignment: Text.AlignHCenter
                    text: (page.capesTab ? tile.entry.alias : tile.entry.key) || ""
                    font.pixelSize: page.small ? 11 : 13
                }
                Hit {
                    visible: !page.capesTab
                    anchors { right: parent.right; bottom: parent.bottom }
                    width: 26; height: page.small ? 26 : 34
                    T { anchors.centerIn: parent; text: "⋯"; font.pixelSize: 17; color: parent.containsMouse ? Theme.c.primary : "white" }
                    onClicked: { page.editing = tile.entry.key; menu.show() }
                }
            }
        }
        Scroll { target: grid; visible: grid.visible && grid.contentHeight > grid.height }
        Hint {
            visible: !page.capesTab && !page.result && skins.count === 0
            y: 378*page.unit
            text: skins.accountName ? "Adicione uma skin do computador ou por link." : "Entre em Gerenciar contas para começar."
        }
        Rectangle { y: 644*page.unit; width: parent.width; height: 2; color: "#303030" }
        Hint {
            y: 653*page.unit; height: 70*page.unit
            width: panel.width-cancel.width-applyBtn.width-20
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            text: skins.busy ? skins.busyText : page.capesTab && page.notice ? page.notice :
                  !skins.ready ? "Use uma conta Microsoft para aplicar." : page.standard ? "Voltar ao padrão" : ""
        }
        Action {
            id: cancel
            anchors { right: applyBtn.left; rightMargin: 10 }
            y: 668*page.unit; width: panel.width*.26; height: 55*page.unit
            text: "Cancelar"
            onClicked: { page.restore(); page.revealSelected(); nick.text = ""; preview.face(page.capesTab ? Math.PI : 0) }
        }
        Action {
            id: applyBtn
            anchors.right: parent.right
            y: cancel.y; width: Math.max(119,panel.width*.35); height: cancel.height
            text: "Aplicar"; icon: "confirmar"; primary: true
            enabledLook: page.canApply
            onClicked: page.standard ? skins.resetSkin() : skins.apply(page.key,page.variant,page.capeId)
        }
    }
    Modal {
        id: add
        title: "Adicionar skin"
        Column {
            width: parent.width; spacing: 12
            Action { text: "Escolher PNG do computador"; onClicked: { add.hide(); skins.browseFile() } }
            Row {
                spacing: 8
                Field { id: link; width: 310; placeholder: "Link da imagem PNG"; onAccepted: if (download.enabledLook) download.clicked() }
                Action { id: download; text: "Baixar"; primary: true; enabledLook: !!link.text.trim(); onClicked: { add.hide(); skins.importUrl(link.text) } }
            }
        }
        buttons: [
            Action { text: "Abrir pasta"; onClicked: skins.openFolder() },
            Action {
                text: "Voltar à skin padrão"; visible: skins.ready
                onClicked: { add.hide(); page.restore(); page.touched = true; page.standard = true }
            },
            Action { text: "Fechar"; onClicked: add.hide() }
        ]
    }
    Modal {
        id: menu
        title: page.editing
        buttons: [
            Action { text: "Renomear"; onClicked: { menu.hide(); newName.text = page.editing; rename.show(); newName.input.forceActiveFocus() } },
            Action { text: "Remover"; danger: true; enabledLook: page.editing !== skins.currentKey; onClicked: { menu.hide(); removeDialog.show() } },
            Action { text: "Fechar"; onClicked: menu.hide() }
        ]
    }
    Modal {
        id: rename
        title: "Renomear skin"
        Field { id: newName; width: parent.width; onAccepted: saveName.clicked() }
        buttons: [
            Action { text: "Cancelar"; onClicked: rename.hide() },
            Action {
                id: saveName; text: "Renomear"; primary: true
                onClicked: {
                    if (!skins.renameSkin(page.editing,newName.text)) { page.toast("Confira o nome ou escolha outro."); return }
                    if (page.key === page.editing) page.key = newName.text.trim()
                    rename.hide()
                }
            }
        ]
    }
    Modal {
        id: removeDialog
        title: "Remover " + page.editing + "?"
        text: "Essa skin vai sair da coleção."
        buttons: [
            Action { text: "Cancelar"; onClicked: removeDialog.hide() },
            Action {
                text: "Remover"; danger: true
                onClicked: {
                    if (!skins.removeSkin(page.editing)) page.toast("Não deu pra remover.")
                    else if (page.key === page.editing) page.restore()
                    removeDialog.hide()
                }
            }
        ]
    }
}
