# Umbra

Shell Quickshell leve para Hyprland. Substitui o illogical-impulse (`ii`) sem mudar nenhum atalho.

## Identidade

- **Ideia:** grafite quente com uma única brasa. Superfícies escuras e foscas, uma cor de destaque, nenhum enfeite que não carregue informação.
- **Paleta:** `base #0e0f11` · `mantle #141518` · `surface #1b1d21` · `raised #24272c` · `line #2e3137` · texto `#e8e2d6` / `#a39d92` / `#6b675f` · destaque âmbar `#d9a066`. Vermelho `#d27a6e` e verde `#9db58a` só indicam estado.
- **Tipografia:** Space Grotesk no shell e no lock; JetBrains Mono Nerd Font no terminal; ícones Material Symbols Rounded.
- **Forma:** barra rente ao topo, com cantos côncavos que transformam a borda da tela numa moldura; raio de 16 px em janelas e painéis; bordas de 1 px.
- **Movimento:** curvas expo-out (`0.16, 1, 0.3, 1`), 140–420 ms. As animações das camadas do shell são feitas em QML; o Hyprland só aplica o blur.

## Componentes

| Arquivo | Papel |
|---|---|
| `bar/` | Barra por monitor: workspaces do monitor, título da janela, relógio, mídia, tray, status e energia. Em telas com menos de 1400 px de largura (o monitor vertical), título e mídia ficam ocultos. |
| `panels/ControlCenter.qml` | Wi-Fi (lista e senha), Bluetooth (parear/conectar), Não perturbe, luz noturna (hyprsunset), volume, microfone, brilho, saída de áudio e histórico de notificações. |
| `panels/NotificationPopups.qml` | Servidor de notificações e pop-ups no monitor em foco. |
| `panels/Osd.qml` | OSD de volume e brilho. |
| `panels/PowerMenu.qml` | Bloquear, suspender, sair, reiniciar e desligar (setas, Enter, Esc ou B/S/E/R/D). |
| `panels/Background.qml` | Wallpaper; usa `<nome>-portrait.<ext>` em telas verticais quando existir. |
| `Shortcuts.qml` | Responde aos mesmos nomes de atalho global que o ii, então os binds do Hyprland continuam valendo. |

## Atalhos (os mesmos de antes)

Super (soltar) → launcher · Super+N → centro de controle · Ctrl+Alt+Del → energia · Super+J → barra · Super+V → clipboard · Super+. → emoji · Super+Shift+S → recorte · Ctrl+Super+T → escolher wallpaper · Ctrl+Super+Alt+T → wallpaper aleatório · Ctrl+Super+R → reiniciar o shell · Ctrl+Super+P → voltar ao ii.

## Wallpapers

`assets/gen-wallpapers.sh` gera os wallpapers (ImageMagick) em `assets/wallpapers/`, que não é versionado. `scripts/wallpaper.sh pick|random|set <arquivo>` grava a escolha em `~/.local/state/umbra/wallpaper`, e o shell recarrega na hora.

## Reverter

Em `~/.config/hypr/custom/variables.lua`, troque `qsConfig` para `"ii"` e reinicie o shell. O backup das configs anteriores está em `~/.local/share/umbra/backups/`.
