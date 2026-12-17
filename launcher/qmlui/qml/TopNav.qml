// Antigo topo das telas principais. A navegação agora é a SideBar (fixa no Main); este item fica vazio
// (altura 0) só porque algumas páginas ainda o usam, com as mesmas propriedades e sinais.
import QtQuick

Item {
    id: nav
    property int current: 0
    signal goTab(int index)       // 0 Biblioteca, 1 Descobrir, 2 Skins, 3 Configurações
    signal logoClicked()
    width: 0
    height: 0
}
