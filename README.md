# Umbra

Shell Quickshell para Hyprland em que a interface é luz nas bordas da tela. Substitui o illogical-impulse (`ii`) sem mudar nenhum atalho.

## Conceito: luz de borda

Não há barra. A tela é tratada como um objeto físico, com cantos arredondados de moldura, e o sistema se comunica por filetes de luz nas bordas:

| Borda | Luz |
|---|---|
| Topo | Um segmento por workspace do monitor: o ativo fica longo e âmbar, os ocupados acesos fracos e os vazios quase apagados. Um ponto no canto direito indica notificações não lidas (vermelho quando alguma é crítica). |
| Esquerda | Bateria, subindo da base. Respira devagar enquanto carrega fica amarela a 40% e vermelha a 20%. |
| Direita | Volume em repouso. Acende com o número quando o volume ou o brilho muda; isso substitui o OSD. |
| Base | Progresso da mídia tocando. |

- **Notificação:** um cometa sai do centro do topo e corre até os cantos, e o cartão cai logo depois.
- **Segurar Super:** as luzes ganham legendas (números dos workspaces, hora, rede, %, música). Um toque rápido em Super abre o launcher.
- **Busca (toque em Super):** o painel de cima abre com a busca no topo, já focada; digitar troca o conteúdo do painel pelos resultados. É uma busca só para apps (os mais usados aparecem primeiro), contas e conversões (`12*3+4`, `10 usd em brl`, via qalc; Enter copia), ações do sistema (bloquear, desligar, Wi-Fi, Bluetooth, não perturbe, transparência, energia, wallpaper, captura), janelas abertas, arquivos da home e pesquisa na web. `tema azul` ou `tema #ff8800` troca a cor. Setas, Tab ou Ctrl+J/K navegam; Enter abre.
- **Mouse empurrado contra o topo (ou Super+N):** a linha se estica e se desdobra no painel completo (relógio, mídia, tray, Wi-Fi, Bluetooth, Não perturbe, luz noturna, volume, microfone, brilho, saída de áudio e abas de notificações, tarefas e Docker). A aba WhatsApp é um chat completo no visual Umbra: conversas, busca, mensagens e resposta (Enter envia, Shift+Enter quebra linha). Ela usa `bridge/wa`, um cliente não oficial em Go (whatsmeow) que entra como aparelho conectado; o shell inicia o bridge sozinho, e a sessão e as mensagens ficam só em `~/.local/state/umbra/wa/`. Para compilar: `cd bridge/wa && go build -o umbra-wa .`. Fotos, figurinhas e vídeos aparecem no balão (clique abre em tela cheia), áudios tocam ali mesmo, e arquivos abrem no app padrão; a mídia baixada fica em `~/.cache/umbra/wa/`. Ao conectar, o histórico completo é sincronizado, e rolar até o topo de uma conversa busca mensagens mais antigas no celular. As conversas arquivadas ficam separadas em "Arquivadas", como no app, e cada conversa mostra a foto de perfil (guardada por três dias). O botão de carinha ao lado do campo abre as figurinhas recentes para enviar. Canais do WhatsApp ficam de fora. Mensagens novas viram notificação (exceto conversas silenciadas ou arquivadas, com Não perturbe ligado ou com a conversa aberta), e "Responder" abre a conversa no painel. A aba Docker lista os containers por projeto compose, com iniciar/parar, reiniciar, logs e shell (abrem no Kitty); ela só consulta o Docker enquanto o painel está aberto. Aberto pelo mouse, ele se recolhe logo que o mouse sai; fixado (clique dentro, Super ou Super+N), fecha ao clicar fora, com Esc ou depois de uns segundos com o mouse longe, a não ser que você esteja digitando.
- **Energia (Ctrl+Alt+Del):** palavras grandes com o filete deslizando até a opção (setas, Enter, Esc ou B/S/E/R/D).
- **Lock:** o mesmo filete aceso no topo da tela.

Paleta: grafite `#0e0f11`–`#2e3137`, tinta `#e8e2d6` / `#a39d92` / `#6b675f` e uma única luz âmbar `#d9a066`. Fonte Space Grotesk; JetBrains Mono para números e legendas.

## Estrutura

| Pasta | Papel |
|---|---|
| `edges/` | As luzes de cada monitor (`TopEdge`, `SideEdge`, `BottomEdge`), cantos, legendas (`Hud`) e o painel (`Panel`). `Light.qml` é o filamento com bloom usado em tudo. |
| `panels/` | Controles do painel, listas de Wi-Fi e Bluetooth, notificações, menu de energia e wallpaper. |
| `services/` | Estado e integração: áudio (Pipewire), rede (NetworkManager), Bluetooth, brilho, mídia (MPRIS), notificações. |
| `Shortcuts.qml` | Responde aos mesmos nomes de atalho global que o ii, então os binds do Hyprland continuam valendo. |

## Atalhos (os mesmos de antes)

Super (toque) → launcher · Super (segurar) → legendas · Super+N → painel · Ctrl+Alt+Del → energia · Super+V → clipboard · Super+. → emoji · Super+Shift+S → recorte · Ctrl+Super+T → escolher wallpaper · Ctrl+Super+Alt+T → wallpaper aleatório · Ctrl+Super+R → reiniciar o shell · Ctrl+Super+P → voltar ao ii.

## Tema

No painel, a seção **Aparência** tem oito cores prontas, um conta-gotas que abre um seletor de cor (arraste para escolher) e um campo para digitar qualquer `#rrggbb` e o interruptor **Janelas transparentes**, com um controle de transparência (0–50%). A escolha fica em `~/.local/state/umbra/theme.json`, e `scripts/theme.py` gera a partir dela as cores de Hyprland (`custom/umbra-theme.lua`), Kitty, fuzzel, hyprlock, GTK 3/4 e KDE, recarregando cada um. Pelo terminal: `python3 scripts/theme.py --accent '#7fa7d9' --blur off`.

O shell e os wallpapers Umbra seguem a cor na hora: o wallpaper é recolorido na GPU, sem regenerar a imagem. Ligado, as janelas ficam translúcidas com blur (o Kitty deixa só o fundo transparente, então o texto continua nítido; tela cheia e players de vídeo ficam opacos). Desligado, tudo fica opaco e sem blur; o blur dos elementos do shell continua.

## Wallpapers

`assets/gen-wallpapers.sh` gera os wallpapers (ImageMagick) em `assets/wallpapers/`, que não é versionado. `scripts/wallpaper.sh pick|random|set <arquivo>` grava a escolha em `~/.local/state/umbra/wallpaper`, e o shell recarrega na hora.

## Reverter

Em `~/.config/hypr/custom/variables.lua`, troque `qsConfig` para `"ii"` e reinicie o shell. O backup das configs anteriores está em `~/.local/share/umbra/backups/`.
