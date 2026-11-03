// Aba Configurações: memória, Java, argumentos e janela do jogo.
// Edita numa cópia e só grava no "Salvar" (nas configurações da própria instância, pelo motor).
import QtQuick

Item {
    id: tab
    property var idata
    property var orig: ({})
    property var v: ({})
    readonly property bool dirty: JSON.stringify(v) !== JSON.stringify(orig)
    readonly property int ramMiB: idata ? idata.totalRamMiB : 8192
    signal toast(string msg)

    function load() {
        if (!idata || !idata.valid) return;
        var s = idata.settings();
        orig = s;
        v = JSON.parse(JSON.stringify(s));
    }
    function setv(key, val) {
        var c = JSON.parse(JSON.stringify(v));
        c[key] = val;
        v = c;
    }
    function gb(mib) { return (mib / 1024).toFixed(mib % 1024 === 0 ? 0 : 1).replace(".", ",") + " GB"; }
    Connections { target: tab.idata; function onInstanceChanged() { tab.load() } }
    Component.onCompleted: load()
    onVisibleChanged: if (visible && !dirty) load()

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: footer.top; bottomMargin: 8 }
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: flick.width - 14

            // ------------------------------------------------ memória
            Line {
                label: "Memória (RAM)"
                hint: "Quanto o jogo pode usar. Modpack grande: 6 a 10 GB."
                Column {
                    spacing: 12
                    Segmented {
                        options: ["Padrão (" + tab.gb(tab.v.defMaxMem || 0) + ")", "Personalizada"]
                        current: tab.v.memOverride ? 1 : 0
                        onPicked: (i) => tab.setv("memOverride", i === 1)
                    }
                    Row {
                        visible: !!tab.v.memOverride
                        spacing: 14
                        Slider {
                            id: memSlider
                            anchors.verticalCenter: parent.verticalCenter
                            width: 300
                            from: 512
                            to: Math.max(1024, Math.floor(tab.ramMiB / 512) * 512)
                            step: 512
                            value: tab.v.maxMem || 4096
                            onMoved: (val) => tab.setv("maxMem", val)
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: tab.gb(tab.v.maxMem || 0); font.bold: true }
                        T {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "de " + tab.gb(tab.ramMiB) + " do PC"
                            color: (tab.v.maxMem || 0) > tab.ramMiB * 0.75 ? Theme.c.error : Theme.c.onSurfaceVariant
                            font.pixelSize: 12
                        }
                    }
                    Row {
                        visible: !!tab.v.memOverride
                        spacing: 10
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Mínima"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                        Field {
                            width: 100
                            text: String(tab.v.minMem || 512)
                            validator: IntValidator { bottom: 128; top: 1048576 }
                            onEdited: if (input.acceptableInput) tab.setv("minMem", parseInt(text))
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "MB"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                        T {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (tab.v.maxMem || 0) > tab.ramMiB * 0.75
                            text: "Cuidado: quase toda a RAM do PC"
                            color: Theme.c.error
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // ------------------------------------------------ java
            Line {
                label: "Java"
                hint: "Qual Java abre o jogo."
                Column {
                    spacing: 10
                    width: parent.width
                    Segmented {
                        options: ["Padrão do launcher", "Escolher"]
                        current: tab.v.javaOverride ? 1 : 0
                        onPicked: (i) => {
                            tab.setv("javaOverride", i === 1);
                            if (i === 1) tab.idata.loadJavas();
                        }
                    }
                    T {
                        visible: !tab.v.javaOverride
                        width: parent.width
                        text: tab.v.defJavaPath ? tab.v.defJavaPath : "automático"
                        color: Theme.c.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Column {
                        visible: !!tab.v.javaOverride
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: tab.idata ? tab.idata.javas : []
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool chosen: modelData.path === tab.v.javaPath
                                width: Math.min(parent.width, 640)
                                height: 34
                                radius: 8
                                color: chosen ? Theme.c.primaryContainer : (jma.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                                T {
                                    id: jname
                                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                    text: modelData.name
                                    font.bold: true
                                    color: chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurface
                                }
                                T {
                                    anchors { left: jname.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    text: modelData.path
                                    font.pixelSize: 11
                                    color: chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
                                }
                                MouseArea { id: jma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.setv("javaPath", modelData.path) }
                            }
                        }
                        T {
                            visible: tab.idata && tab.idata.javasLoading
                            text: "Procurando os Java instalados..."
                            color: Theme.c.onSurfaceVariant
                            font.pixelSize: 12
                        }
                        Row {
                            spacing: 8
                            topPadding: 4
                            Field {
                                id: javaField
                                width: 480
                                placeholder: "caminho do java"
                                text: tab.v.javaPath || ""
                                onEdited: tab.setv("javaPath", text)
                            }
                            Btn {
                                text: "Procurar..."
                                onClicked: { var p = tab.idata.browseJava(); if (p) tab.setv("javaPath", p); }
                            }
                        }
                    }
                }
            }

            // ------------------------------------------------ argumentos
            Line {
                label: "Argumentos do Java"
                hint: "Só mexa se souber o que está fazendo."
                Column {
                    spacing: 10
                    width: parent.width
                    Segmented {
                        options: ["Padrão do launcher", "Personalizados"]
                        current: tab.v.argsOverride ? 1 : 0
                        onPicked: (i) => tab.setv("argsOverride", i === 1)
                    }
                    T {
                        visible: !tab.v.argsOverride
                        width: parent.width
                        text: tab.v.defJvmArgs ? tab.v.defJvmArgs : "nenhum"
                        color: Theme.c.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Rectangle {
                        visible: !!tab.v.argsOverride
                        width: Math.min(parent.width, 640)
                        height: 76
                        radius: 8
                        color: Theme.c.surfaceContainer
                        border.width: 1
                        border.color: argsEdit.activeFocus ? Theme.c.primary : Theme.c.outlineVariant
                        TextEdit {
                            id: argsEdit
                            anchors { fill: parent; margins: 10 }
                            wrapMode: TextEdit.WrapAnywhere
                            color: Theme.c.onSurface
                            selectionColor: Theme.c.primaryContainer
                            selectedTextColor: Theme.c.onPrimaryContainer
                            font.family: Theme.font
                            font.pixelSize: 12
                            selectByMouse: true
                            clip: true
                            text: tab.v.jvmArgs || ""
                            onTextChanged: if (activeFocus) tab.setv("jvmArgs", text)
                        }
                        T {
                            anchors { left: parent.left; top: parent.top; margins: 10 }
                            visible: argsEdit.text === "" && argsEdit.preeditText === ""
                            text: "ex.: -XX:+UseG1GC"
                            color: Theme.c.outline
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // ------------------------------------------------ janela
            Line {
                label: "Janela do jogo"
                hint: "Tamanho quando o Minecraft abre."
                showDivider: false
                Column {
                    spacing: 12
                    Segmented {
                        options: ["Padrão (" + (tab.v.defMaximized ? "maximizada" : (tab.v.defWinWidth || 0) + " x " + (tab.v.defWinHeight || 0)) + ")", "Personalizada"]
                        current: tab.v.winOverride ? 1 : 0
                        onPicked: (i) => tab.setv("winOverride", i === 1)
                    }
                    Row {
                        visible: !!tab.v.winOverride
                        spacing: 10
                        Field {
                            width: 90
                            horizontalAlignment: TextInput.AlignHCenter
                            text: String(tab.v.winWidth || 854)
                            validator: IntValidator { bottom: 1; top: 65535 }
                            onEdited: if (input.acceptableInput) tab.setv("winWidth", parseInt(text))
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "x"; color: Theme.c.onSurfaceVariant }
                        Field {
                            width: 90
                            horizontalAlignment: TextInput.AlignHCenter
                            text: String(tab.v.winHeight || 480)
                            validator: IntValidator { bottom: 1; top: 65535 }
                            onEdited: if (input.acceptableInput) tab.setv("winHeight", parseInt(text))
                        }
                        Item { width: 10; height: 1 }
                        Toggle {
                            anchors.verticalCenter: parent.verticalCenter
                            on: !!tab.v.maximized
                            onToggled: (val) => tab.setv("maximized", val)
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Abrir maximizada"; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
    Scroll { target: flick }

    // ------------------------------------------------ rodapé: salvar só aparece se mudou algo
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 42
        Btn {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: "Mais opções (tela antiga)"
            onClicked: tab.idata.openOldPage("settings")
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            visible: tab.dirty
            T { anchors.verticalCenter: parent.verticalCenter; text: "Mudanças não salvas"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
            Btn { text: "Desfazer"; onClicked: tab.load() }
            Btn {
                primary: true
                text: "Salvar"
                onClicked: {
                    if (tab.idata.saveSettings(tab.v)) { tab.load(); tab.toast("Configurações salvas."); }
                    else tab.toast("Não deu pra salvar.");
                }
            }
        }
    }

    // linha do formulário: rótulo + dica à esquerda, conteúdo à direita
    component Line: Item {
        id: line
        property string label
        property string hint
        property bool showDivider: true
        default property alias content: box.data
        width: parent ? parent.width : 0
        height: Math.max(labelCol.implicitHeight, box.childrenRect.height) + 32
        Column {
            id: labelCol
            x: 0; y: 16
            width: 210
            spacing: 4
            T { text: line.label; font.bold: true }
            T { width: parent.width; text: line.hint; font.pixelSize: 11; color: Theme.c.onSurfaceVariant; wrapMode: Text.WordWrap; elide: Text.ElideNone }
        }
        Item {
            id: box
            x: 230; y: 16
            width: line.width - 230
            height: childrenRect.height
        }
        Rectangle {
            visible: line.showDivider
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.c.surfaceContainerHigh
        }
    }

    // controle deslizante simples (sem QtQuick.Controls)
    component Slider: Item {
        id: sl
        property real from: 0
        property real to: 100
        property real step: 1
        property real value: 0
        signal moved(real val)
        height: 20
        readonly property real pos: Math.max(0, Math.min(1, (value - from) / Math.max(1, to - from)))
        Rectangle {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 6; radius: 3
            color: Theme.c.outlineVariant
            Rectangle { width: parent.width * sl.pos; height: parent.height; radius: 3; color: Theme.c.primary }
        }
        Rectangle {
            x: sl.pos * (sl.width - width)
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            color: Theme.c.primary
            border.width: 3
            border.color: Theme.c.onPrimary
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            function at(x) {
                var p = Math.max(0, Math.min(1, (x - 6) / Math.max(1, sl.width)));
                var val = sl.from + p * (sl.to - sl.from);
                val = Math.round(val / sl.step) * sl.step;
                sl.moved(Math.max(sl.from, Math.min(sl.to, val)));
            }
            onPressed: (m) => at(m.x)
            onPositionChanged: (m) => { if (pressed) at(m.x) }
        }
    }
}
