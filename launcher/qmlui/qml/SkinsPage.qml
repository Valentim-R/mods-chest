// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import PrismFork

FocusScope {
    id: page
    signal back()
    signal toast(string msg)
    signal openAccounts()
    readonly property bool busy: skins.busy

    // A área de coleção absorve o espaço extra. Os controles têm como limite
    // as medidas da prancheta de 1440 × 900 e só encolhem em janelas estreitas.
    readonly property int inset: page.Window.window?.pageInset ?? 32
    readonly property int gap: Math.min(44, Math.round(width * .05) - 14)
    readonly property int available: width - 2 * inset - gap
    readonly property int previewWidth: Math.min(640, Math.round(Math.min(available * .43, 442 + (available - 1030) * .24)))
    readonly property int controlsWidth: Math.min(588, available - previewWidth)
    readonly property bool small: controlsWidth < 480
    readonly property int actionHeight: 56
    function room(compact, normal) {
        return Math.round(compact + (normal - compact) * Math.max(0, Math.min(1, (height - 620) / 280)))
    }
    property bool capesTab: false
    // A coleção incluída no programa é somente leitura. "Usar skin" guarda uma cópia pessoal.
    readonly property var originals: [
        ["Astra", "slim"],
        ["Cedro", "classic"],
        ["Kairo", "classic"],
        ["Brasa", "slim"],
        ["Neve", "classic"],
        ["Eco", "classic"],
        ["Vesper", "slim"],
        ["Coral", "slim"],
        ["Ravi", "classic"],
        ["Sakura", "slim"]
    ].map(pair => ({ key: "orbis/" + pair[0], title: pair[0], model: pair[1],
                     path: ":/qmlui/pixel/skins/" + pair[0] + ".png" }))
    property bool savingOriginal: false
    // Mostra a cópia pessoal primeiro, sem repetir o original depois de "Usar skin".
    readonly property var allSkins: {
        revision
        const saved = []
        const names = new Set()
        for (let i = 0; i < skins.count; ++i) {
            const skin = skins.get(i)
            saved.push(skin)
            names.add(skin.key)
        }
        return saved.concat(originals.filter(s => !names.has("Orbis - " + s.title)))
    }
    readonly property bool personal: !!selected && !standard && !usingOriginal
    readonly property int originalIndex: originals.findIndex(s => s.key === key)
    readonly property bool usingOriginal: !standard && originalIndex >= 0
    property string key: ""
    property string variant: "classic"
    property string capeId: ""
    property bool standard: false
    property bool touched: false        // a pessoa já escolheu algo: daí em diante a conta não mexe no rascunho
    readonly property bool dialogOpen: add.open || removeDialog.open || rename.open
    property var result: null
    property string notice: ""
    property string editing: ""
    property int revision: 0
    readonly property var selected: {
        revision
        if (originalIndex >= 0) return originals[originalIndex]
        const i = skins.indexOfKey(key)
        return i < 0 ? null : skins.get(i)
    }
    readonly property var cape: skins.capes.find(c => c.id === capeId)
    readonly property string displayName: standard || !key ? "Padrão" : key.startsWith("orbis/") ? key.slice(6) : key
    readonly property bool changed: standard || capeId !== skins.currentCape ||
                                    (!!selected && (key !== skins.currentKey || variant !== skins.currentModel))
    readonly property bool canApply: !skins.busy && !result && (usingOriginal ? !!skins.accountName : skins.ready && changed)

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
        key = skins.ready ? skins.currentKey : allSkins[0]?.key || ""
        variant = selected && !skins.ready ? selected.model : skins.currentModel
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
        tab(false)
        notice = ""
        skins.importUser(nick.text)
    }
    function leaveResult() {
        result = null
    }
    function revealSelected() {
        if (!visible) return
        grid.forceLayout()
        const i = capesTab ? (capeId ? skins.capes.findIndex(c => c.id === capeId) : skins.capes.length)
                           : allSkins.findIndex(s => s.key === key)
        if (i >= 0) grid.positionViewAtIndex(i,GridView.Contain)
        else grid.positionViewAtBeginning()
    }
    function tab(showCapes) {
        if (capesTab === showCapes) { leaveResult(); return }
        leaveResult()
        notice = ""
        capesTab = showCapes
        Qt.callLater(page.revealSelected)
        preview.face(showCapes ? Math.PI : 0)
    }
    Keys.onEscapePressed: back()
    Component.onCompleted: if (visible && !skins.active) enter()
    function enter() {
        skins.active = true
        restore()
        capesTab = false
        nick.text = ""
        preview.reset()
        preview.forceActiveFocus()
        Qt.callLater(page.revealSelected)
    }
    onVisibleChanged: {
        if (visible) enter()
        else {
            spin.stop()
            skins.active = false
            add.hide()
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
        onListChanged: { page.revision++; Qt.callLater(page.follow); Qt.callLater(page.revealSelected) }
        onAccountChanged: Qt.callLater(page.follow)
        onMessage: text => page.notice = text
        onImported: name => {
            const importedModel = page.result?.model || (page.savingOriginal ? page.variant : "")
            page.selectSkin(name)
            if (importedModel) page.variant = importedModel
            preview.face(0)
            Qt.callLater(page.revealSelected)
        }
        onFound: (name,path,model) => {
            if (page.visible && !page.capesTab)
                page.result = {name, path, model}
        }
        onApplied: {
            page.restore()
            page.toast("Alterações salvas.")
        }
    }

    component SkinAction: Btn {
        width: 48
        height: 48
        // Os originais são somente leitura. Mantém o trio alinhado e atenua o ícone indisponível.
        disabledTone: "control"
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
        color: Theme.c.onSurfaceVariant
        font.pixelSize: page.small ? 12 : 13
    }

    T {
        x: page.inset
        pageTitle: true
        text: "Skins e capas"
    }
    Item {
        id: card
        enabled: !page.dialogOpen
        x: page.inset; y: page.room(86, 94)
        width: page.previewWidth
        height: panel.y + panel.height - y
        Item {
            id: scene
            HoverHandler { id: hover }
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: profile.top }
            clip: true
            SkinView3D {
                id: preview
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 8
                width: parent.width
                height: Math.min(parent.height, (width - (page.small ? 78 : 110)) * 1.94, 860)
                skinPath: page.selected && !page.standard ? page.selected.path : ""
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
                NumberAnimation {
                    id: spin
                    target: preview
                    property: "yaw"
                    duration: 440
                    easing.type: Easing.InOutCubic
                    paused: running && !!page.Window.window?.renderPaused
                }
                Timer {
                    repeat: true
                    property double last: 0
                    readonly property bool fast: Math.abs(preview.vyaw-preview.target) > .01 || Math.abs(preview.vpitch) > .01 ||
                                                 (!hover.hovered && Math.abs(preview.pitch-.12) > .01)
                    interval: fast ? 16 : 32
                    running: page.visible && !page.Window.window?.renderPaused && !drag.pressed && !spin.running &&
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
                Btn {
                    required property int index
                    width: page.small ? 44 : 48; height: width
                    readonly property int inset: page.small ? 2 : 16
                    x: index ? scene.width-width-inset : inset
                    anchors.verticalCenter: parent.verticalCenter
                    tone: "support"
                    icon: index ? "avancar" : "voltar"
                    Accessible.name: index ? "Girar para a direita" : "Girar para a esquerda"
                    onClicked: preview.turn(index ? Math.PI : -Math.PI)
                }
            }
        }
        PixelBox {
            id: profile
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 440); height: page.room(86, 120)
            px: 5
            SkinView3D {
                id: faceIcon
                anchors.verticalCenter: parent.verticalCenter
                x: page.small ? 16 : 24
                width: page.small ? 40 : 56; height: width
                faceOnly: true
                skinPath: preview.skinPath
                revision: page.revision
            }
            Column {
                anchors { left: faceIcon.right; leftMargin: page.small ? 12 : 18; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 5
                Row {
                    width: parent.width; spacing: 8
                    T {
                        width: Math.min(implicitWidth, parent.width - (skins.ready ? 16 : 0))
                        text: skins.accountName || "Sem conta"
                        font.weight: Font.DemiBold; font.pixelSize: page.small ? 16 : 20
                    }
                    Rectangle {
                        visible: skins.ready
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; color: Theme.c.success
                    }
                }
                Hint { text: page.displayName + "  ·  " + (page.cape ? page.cape.alias : "Sem capa"); font.pixelSize: page.small ? 12 : 15 }
            }
        }
    }

    Item {
        id: panel
        anchors { left: card.right; leftMargin: page.gap; top: parent.top; topMargin: page.room(20, 48)
                  right: parent.right; rightMargin: page.inset; bottom: parent.bottom; bottomMargin: page.room(20, 48) }
        enabled: !skins.busy && !page.dialogOpen

        Item {
            id: searchBar
            anchors.left: parent.left
            width: page.controlsWidth; height: page.actionHeight
            Field {
                id: nick
                anchors { left: parent.left; right: searchBtn.left; rightMargin: 13 }
                height: parent.height
                placeholder: "Buscar skin por nick"
                onEdited: { page.notice = ""; page.leaveResult() }
                input.activeFocusOnTab: true
                input.anchors.leftMargin: page.small ? 36 : 52
                input.font.pixelSize: page.small ? 14 : 16
                onAccepted: page.search()
                PixelIcon { x: page.small ? 11 : 16; anchors.verticalCenter: parent.verticalCenter; name: "buscar-branco"; size: page.small ? 17 : 22 }
            }
            Btn {
                id: searchBtn
                anchors.right: parent.right
                width: page.small ? 106 : 156; height: parent.height
                text: "Buscar"; primary: true; big: true
                enabledLook: !!skins.accountName && nick.text.trim().length > 0 && !skins.busy
                onClicked: page.search()
            }
        }
        Hint {
            id: searchHint
            visible: !!page.notice
            anchors { top: searchBar.bottom; topMargin: 5; right: searchBar.right }
            width: searchBar.width
            text: page.notice; color: Theme.c.error
        }
        PixelBox {
            id: resultCard
            anchors { right: searchBar.right; top: searchBar.bottom; topMargin: page.room(10, 25) + (searchHint.visible ? 22 : 0) }
            visible: !!page.result
            width: searchBar.width; height: page.room(84, 152)
            px: 3
            SkinView3D {
                id: found
                x: page.small ? 12 : 20; anchors.verticalCenter: parent.verticalCenter
                width: Math.min(page.small ? 56 : 104, parent.height - 28); height: width
                skinPath: page.result ? page.result.path : ""
                faceOnly: true
            }
            Column {
                anchors { left: found.right; leftMargin: page.small ? 10 : 20; right: useSkin.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 6
                T { width: parent.width; text: page.result ? page.result.name : ""; font.weight: Font.DemiBold; font.pixelSize: page.small ? 16 : 20 }
                Hint { text: "Minecraft Java"; font.pixelSize: page.small ? 12 : 16 }
            }
            Btn {
                id: useSkin
                anchors { right: parent.right; rightMargin: page.small ? 12 : 23; verticalCenter: parent.verticalCenter }
                width: page.small ? 118 : 170; height: page.actionHeight
                big: true; text: "Usar skin"; primary: true
                onClicked: skins.confirmUser()
            }
        }
        Item {
            id: collectionTitle
            y: (resultCard.visible ? resultCard.y + resultCard.height + page.room(4, 28)
                                   : searchBar.height + Math.max(page.room(6, 24), searchHint.visible ? 24 : 0))
            width: page.controlsWidth; height: 48
            Heading {
                anchors.verticalCenter: parent.verticalCenter
                text: page.capesTab ? "Minhas capas" : "Minhas skins"
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                height: parent.height
                visible: !page.capesTab && !page.result
                SkinAction {
                    icon: "editar"
                    Accessible.name: "Renomear skin selecionada"
                    enabledLook: page.personal
                    onClicked: {
                        page.editing = page.key
                        newName.text = page.editing
                        rename.show()
                        newName.input.forceActiveFocus()
                    }
                }
                SkinAction {
                    icon: "excluir"
                    Accessible.name: "Remover skin selecionada"
                    enabledLook: page.personal && page.key !== skins.currentKey
                    onClicked: { page.editing = page.key; removeDialog.show() }
                }
                SkinAction {
                    icon: "criar"
                    Accessible.name: skins.accountName ? "Adicionar skin" : "Entrar para adicionar uma skin"
                    onClicked: {
                        if (!skins.accountName) { page.openAccounts(); return }
                        link.text = ""; add.show()
                    }
                }
            }
        }
        Segmented {
            id: tabs
            anchors { top: collectionTitle.bottom; topMargin: page.room(2, 12) }
            navigation: true
            height: 56
            width: page.controlsWidth
            options: ["Skins", "Capas"]
            current: page.capesTab ? 1 : 0
            onPicked: i => page.tab(i === 1)
        }
        Item {
            anchors.fill: parent
            visible: !page.capesTab
            Heading {
                id: armsTitle
                anchors { bottom: arms.top; bottomMargin: page.room(8, 16) }
                text: "Modelo dos braços"
            }
            Row {
                id: arms
                y: divider.y - height - page.room(12, 38)
                spacing: 12
                Repeater {
                    model: ["Clássico","Fino"]
                    PixelBox {
                        required property int index
                        required property string modelData
                        width: (page.controlsWidth - 12) / 2; height: 60
                        tone: check.checked ? "selected" : "card"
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
                        T { anchors { right: parent.right; rightMargin: page.small ? 12 : 40; verticalCenter: parent.verticalCenter } text: index ? "3 px" : "4 px"; color: Theme.c.onSurfaceVariant; font.pixelSize: page.small ? 12 : 15 }
                    }
                }
            }
        }
        Item {
            anchors.fill: parent; visible: page.capesTab
            Heading {
                id: selectedCape
                anchors { bottom: capeName.top; bottomMargin: 10 }
                text: "Capa selecionada"
            }
            T {
                id: capeName
                y: divider.y - height - 20; width: parent.width
                text: page.cape ? page.cape.alias : "Sem capa"
                font.pixelSize: 16; font.bold: true
            }
        }

        GridView {
            id: grid
            // Redistribui as miniaturas por fileiras sem deslocar a prévia ou o rodapé.
            readonly property int columns: Math.max(Math.min(4, Math.floor(width / 120)),
                                                     Math.ceil(width / page.room(162, 256)))
            readonly property int space: Math.max(1, (page.capesTab ? selectedCape.y : armsTitle.y) - y - page.room(6, 14))
            readonly property int preferredHeight: cellWidth + 14
            readonly property int rowsShown: Math.max(1, Math.min(Math.ceil(count / columns),
                                                                  Math.floor((space + 12) / (preferredHeight * .91))))
            y: tabs.y + tabs.height + page.room(6, 12)
            width: parent.width + 12
            cellWidth: Math.floor(width / columns)
            cellHeight: Math.min(preferredHeight, Math.floor((space + 12) / rowsShown))
            height: count ? rowsShown * cellHeight : Math.min(116, space)
            onColumnsChanged: Qt.callLater(page.revealSelected)
            onCellHeightChanged: Qt.callLater(page.revealSelected)
            onCellWidthChanged: Qt.callLater(page.revealSelected)
            onHeightChanged: Qt.callLater(page.revealSelected)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            snapMode: GridView.SnapToRow
            model: page.capesTab ? skins.capes.concat([{id:"",alias:"Sem capa",image:""}]) : page.allSkins
            delegate: Hit {
                id: tile
                required property int index
                required property var modelData
                readonly property var entry: modelData || ({})
                readonly property bool chosen: page.capesTab ? page.capeId === entry.id : !page.standard && page.key === entry.key
                width: grid.cellWidth - 12
                height: grid.cellHeight - 12
                onClicked: {
                    if (page.capesTab) { page.touched = true; page.standard = false; page.capeId = entry.id; page.notice = "" }
                    else if (entry.key) page.selectSkin(entry.key)
                }
                onActiveFocusChanged: if (activeFocus) grid.positionViewAtIndex(index,GridView.Contain)
                PixelBox { anchors.fill: parent; tone: tile.chosen ? "skin" : "card"; hot: tile.containsMouse }
                Item {
                    anchors { fill: parent; margins: 5; bottomMargin: 41 }
                    clip: true
                    Rectangle { anchors.fill: parent; color: tile.chosen ? Theme.c.secondaryContainer : Theme.c.surfaceContainerHigh }
                    SkinView3D {
                        visible: !page.capesTab; anchors.fill: parent; bust: true; yaw: -.36
                        skinPath: tile.entry.path || ""; modelName: tile.chosen ? page.variant : tile.entry.model || "classic"
                        revision: page.revision
                    }
                    Pixel { visible: page.capesTab; anchors.centerIn: parent; width: parent.width*.75; height: parent.height*.8; source: tile.entry.image || "" }
                    T { visible: page.capesTab && !tile.entry.id; anchors.centerIn: parent; text: "⊘"; font.pixelSize: 26 }
                    Rectangle {
                        visible: tile.chosen; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4; width: 24; height: 24; color: Theme.c.action
                        PixelIcon { anchors.centerIn: parent; name: "confirmar-branco"; tint: Theme.c.onAction; size: 20 }
                    }
                }
                T {
                    anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; bottom: parent.bottom; bottomMargin: 5 }
                    height: 36
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: tile.chosen ? Theme.c.onControl : Theme.c.onSurface
                    text: page.capesTab ? tile.entry.alias || "" : tile.entry.title || (tile.entry.key || "").replace(/^Orbis - /, "")
                    font.pixelSize: page.small ? 14 : 16
                    font.weight: Font.DemiBold
                }
            }
        }
        Scroll { target: grid; visible: grid.visible && grid.contentHeight > grid.height }
        Rectangle {
            id: divider
            anchors { bottom: applyBtn.top; bottomMargin: page.room(12, 24) }
            width: parent.width; height: 2; color: Theme.c.outlineVariant
        }
        Hint {
            anchors { left: parent.left; right: cancel.left; rightMargin: 12; verticalCenter: cancel.verticalCenter }
            height: cancel.height
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            text: skins.busy ? skins.busyText : !skins.accountName ? "Entre para usar uma skin."
                  : page.usingOriginal ? "Salva uma cópia pessoal."
                  : !skins.ready ? "Use uma conta Microsoft para aplicar."
                  : page.standard ? "Voltar ao padrão" : ""
        }
        Btn {
            id: cancel
            anchors { right: applyBtn.left; rightMargin: 12; bottom: parent.bottom }
            width: page.small ? 104 : 152; height: page.actionHeight; big: !page.small
            text: "Cancelar"
            onClicked: { page.restore(); page.revealSelected(); nick.text = ""; preview.face(page.capesTab ? Math.PI : 0) }
        }
        Btn {
            id: applyBtn
            anchors { right: parent.right; bottom: parent.bottom }
            width: page.small ? 128 : 208; height: page.actionHeight; big: !page.small
            text: page.usingOriginal ? "Usar skin" : "Aplicar"; icon: "confirmar"; primary: true
            enabledLook: page.canApply
            onClicked: {
                if (page.usingOriginal) {
                    page.savingOriginal = true
                    skins.importOrbis(page.selected.title, page.variant)
                    page.savingOriginal = false
                } else if (page.standard) skins.resetSkin()
                else skins.apply(page.key, page.variant, page.capeId)
            }
        }
    }
    Modal {
        id: add
        title: "Adicionar skin"
        Column {
            width: parent.width; spacing: 12
            Btn { text: "Escolher PNG do computador"; onClicked: { add.hide(); skins.browseFile() } }
            Row {
                spacing: 8
                Field { id: link; width: 310; placeholder: "Link da imagem PNG"; onAccepted: if (download.enabledLook) download.clicked() }
                Btn { id: download; text: "Baixar"; primary: true; enabledLook: !!link.text.trim(); onClicked: { add.hide(); skins.importUrl(link.text) } }
            }
        }
        buttons: [
            Btn { text: "Abrir pasta"; onClicked: skins.openFolder() },
            Btn {
                text: "Voltar à skin padrão"; visible: skins.ready
                onClicked: { add.hide(); page.restore(); page.touched = true; page.standard = true }
            },
            Btn { text: "Fechar"; onClicked: add.hide() }
        ]
    }
    Modal {
        id: rename
        title: "Renomear skin"
        Field { id: newName; width: parent.width; onAccepted: saveName.clicked() }
        buttons: [
            Btn { text: "Cancelar"; onClicked: rename.hide() },
            Btn {
                id: saveName; text: "Renomear"; primary: true
                onClicked: {
                    if (!skins.renameSkin(page.editing,newName.text)) { page.toast("Confira o nome ou escolha outro."); return }
                    if (page.key === page.editing) page.key = newName.text.trim()
                    rename.hide(); Qt.callLater(page.revealSelected)
                }
            }
        ]
    }
    Modal {
        id: removeDialog
        title: "Remover " + page.editing + "?"
        text: "A cópia pessoal será removida deste computador."
        buttons: [
            Btn { text: "Cancelar"; onClicked: removeDialog.hide() },
            Btn {
                text: "Remover"; danger: true
                onClicked: {
                    if (!skins.removeSkin(page.editing)) page.toast("Não deu pra remover.")
                    else if (page.key === page.editing) page.restore()
                    removeDialog.hide(); Qt.callLater(page.revealSelected)
                }
            }
        ]
    }
}
