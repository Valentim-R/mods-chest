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
            width: flick.width

            // ------------------------------------------------ memória
            Line {
                label: "Memória (RAM)"
                hint: "Quanto o jogo pode usar. Modpack grande: 6 a 10 GB."
                Column {
                    width: parent.width
                    spacing: 12
                    Segmented {
                        anchors.right: parent.right
                        large: true
                        options: ["Padrão (" + tab.gb(tab.v.defMaxMem || 0) + ")", "Personalizada"]
                        current: tab.v.memOverride ? 1 : 0
                        onPicked: (i) => tab.setv("memOverride", i === 1)
                    }
                    Row {
                        anchors.right: parent.right
                        visible: !!tab.v.memOverride
                        spacing: 14
                        Slide {
                            id: memSlider
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(360, parent.parent.width - 230)
                            from: 512
                            to: Math.max(1024, Math.floor(tab.ramMiB / 512) * 512)
                            step: 512
                            value: tab.v.maxMem || 4096
                            onMoved: (val) => tab.setv("maxMem", val)
                        }
                        // Largura fixa para o valor não deslocar o trilho alinhado à direita.
                        T {
                            width: 84
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 16; font.bold: true
                            text: tab.gb(tab.v.maxMem || 0)
                        }
                        T {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "de " + tab.gb(tab.ramMiB) + " do PC"
                            color: (tab.v.maxMem || 0) > tab.ramMiB * 0.75 ? Theme.c.error : Theme.c.onSurfaceVariant
                            font.pixelSize: 14
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        visible: !!tab.v.memOverride
                        spacing: 10
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Mínima"; color: Theme.c.onSurfaceVariant; font.pixelSize: 14 }
                        Field {
                            width: 100
                            text: String(tab.v.minMem || 512)
                            validator: IntValidator { bottom: 128; top: 1048576 }
                            onEdited: if (input.acceptableInput) tab.setv("minMem", parseInt(text))
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "MB"; color: Theme.c.onSurfaceVariant; font.pixelSize: 14 }
                        T {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (tab.v.maxMem || 0) > tab.ramMiB * 0.75
                            text: "Cuidado: quase toda a RAM do PC"
                            color: Theme.c.error
                            font.pixelSize: 14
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
                        anchors.right: parent.right
                        large: true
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
                        horizontalAlignment: Text.AlignRight
                        text: tab.v.defJavaPath ? tab.v.defJavaPath : "automático"
                        color: Theme.c.onSurfaceVariant
                        font.pixelSize: 14
                    }
                    Column {
                        visible: !!tab.v.javaOverride
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: tab.idata ? tab.idata.javas : []
                            delegate: PixelBox {
                                required property var modelData
                                readonly property bool chosen: modelData.path === tab.v.javaPath
                                width: Math.min(parent.width, 640)
                                anchors.right: parent.right
                                height: 48
                                tone: chosen ? "selected" : "card"
                                hot: jma.containsMouse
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
                                    font.pixelSize: 13
                                    color: chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
                                }
                                MouseArea { id: jma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.setv("javaPath", modelData.path) }
                            }
                        }
                        T {
                            visible: tab.idata && tab.idata.javasLoading
                            text: "Procurando os Java instalados..."
                            color: Theme.c.onSurfaceVariant
                            font.pixelSize: 14
                        }
                        Row {
                            anchors.right: parent.right
                            spacing: 8
                            topPadding: 4
                            Field {
                                id: javaField
                                width: Math.min(480, parent.parent.width - 132)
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
                        anchors.right: parent.right
                        large: true
                        options: ["Padrão do launcher", "Personalizados"]
                        current: tab.v.argsOverride ? 1 : 0
                        onPicked: (i) => tab.setv("argsOverride", i === 1)
                    }
                    T {
                        visible: !tab.v.argsOverride
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        text: tab.v.defJvmArgs ? tab.v.defJvmArgs : "nenhum"
                        color: Theme.c.onSurfaceVariant
                        font.pixelSize: 14
                    }
                    Rectangle {
                        visible: !!tab.v.argsOverride
                        anchors.right: parent.right
                        width: Math.min(parent.width, 640)
                        height: 76
                        radius: 0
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
                            font.pixelSize: 14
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
                            font.pixelSize: 14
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
                    width: parent.width
                    spacing: 12
                    Segmented {
                        anchors.right: parent.right
                        large: true
                        options: ["Padrão (" + (tab.v.defMaximized ? "maximizada" : (tab.v.defWinWidth || 0) + " x " + (tab.v.defWinHeight || 0)) + ")", "Personalizada"]
                        current: tab.v.winOverride ? 1 : 0
                        onPicked: (i) => tab.setv("winOverride", i === 1)
                    }
                    Row {
                        anchors.right: parent.right
                        visible: !!tab.v.winOverride
                        spacing: 10
                        Field {
                            width: 106
                            horizontalAlignment: TextInput.AlignHCenter
                            text: String(tab.v.winWidth || 854)
                            validator: IntValidator { bottom: 1; top: 65535 }
                            onEdited: if (input.acceptableInput) tab.setv("winWidth", parseInt(text))
                        }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "x"; color: Theme.c.onSurfaceVariant }
                        Field {
                            width: 106
                            horizontalAlignment: TextInput.AlignHCenter
                            text: String(tab.v.winHeight || 480)
                            validator: IntValidator { bottom: 1; top: 65535 }
                            onEdited: if (input.acceptableInput) tab.setv("winHeight", parseInt(text))
                        }
                        Item { width: 10; height: 1 }
                        T { anchors.verticalCenter: parent.verticalCenter; text: "Abrir maximizada"; font.pixelSize: 14 }
                        Toggle {
                            anchors.verticalCenter: parent.verticalCenter
                            on: !!tab.v.maximized
                            onToggled: (val) => tab.setv("maximized", val)
                        }
                    }
                }
            }
        }
    }
    Scroll { target: flick; anchors.rightMargin: -10 }

    // ------------------------------------------------ rodapé: salvar só aparece se mudou algo
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 50
        Btn {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: "Mais opções (tela antiga)"
            onClicked: tab.idata.openOldPage("settings")
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            visible: tab.dirty
            T { visible: tab.width > 700; anchors.verticalCenter: parent.verticalCenter; text: "Mudanças não salvas"; color: Theme.c.onSurfaceVariant; font.pixelSize: 14 }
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

    component Line: FormLine { alignRight: true }
}
