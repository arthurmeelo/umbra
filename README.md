# Umbra

Shell para Hyprland feito em Quickshell. Não tem barra: as bordas da tela acendem.

- **Topo:** workspaces. O ativo fica longo, os ocupados acesos fracos e os vazios quase apagados. Um ponto no canto avisa notificação não lida.
- **Esquerda:** bateria. Fica verde carregando, amarela a 40% e vermelha a 20%.
- **Direita:** volume, ou brilho enquanto você mexe nele.
- **Base:** progresso da música.

Notificação chega como um cometa correndo pelo topo. Segurando Super, as luzes ganham legendas.

## Painel

Encoste o mouse no meio do topo, aperte Super+N ou toque em Super para abrir.

- **Busca** (já focada quando abre pelo Super): apps, contas (`12*3+4`, `10 usd em brl`), ações (`bloquear`, `wifi`, `tema azul`…), janelas abertas, arquivos e web.
- **Controles:** Wi-Fi, Bluetooth, não perturbe, luz noturna, perfil de energia (com modo automático), volume, microfone, brilho e saída de áudio.
- **Abas:**
  - **Notificações** e **Tarefas**.
  - **WhatsApp:** conversas, arquivadas, fotos, vídeos, áudios, figurinhas (receber e enviar), foto de perfil, histórico e notificação com resposta rápida.
  - **Instagram:** Direct com conversas, fotos, vídeos, publicações compartilhadas, áudios, resposta e notificação.
- **Aparência:** cor do tema e transparência das janelas.

Aberto pelo mouse, o painel fecha assim que o mouse sai dele. Aberto pelo atalho, ou fixado com um clique dentro, ele fica até você clicar fora ou apertar Esc. Com uma janela em tela cheia (Super+F ou vídeo), encostar no topo não abre nada; maximizada funciona normal.

## Painel de dev

Encoste o mouse no topo, do canto esquerdo até onde começa o painel de cima, ou aperte Super+D. Em cima ficam CPU, memória e disco; embaixo, as abas:

- **Docker:** containers por projeto, com iniciar/parar, reiniciar, logs e shell.
- **Portas:** servidores escutando, com abrir no navegador e encerrar o processo.
- **Projetos:** repositórios em `~/Projects`, com branch, arquivos alterados e commits sem push. Clicar abre no VS Code; o outro botão abre um terminal na pasta.
- **GitHub:** seu perfil com o mapa de contribuições dos últimos 6 meses, o total do ano e a sequência de dias. Embaixo:
  - **Inbox:** notificações do GitHub, que abrem e marcam como lidas. As novas chegam como notificação no desktop, mesmo com o painel fechado.
  - **Actions:** últimos workflows dos seus repos, com botão para rodar de novo o que falhou.
  - **PRs:** os seus e os que pedem sua revisão, com checks e estado da revisão.
  - **Issues:** as atribuídas a você.
  - **Repos:** os mais recentes, com estrelas, issues, PRs, linguagem e o CI da branch principal.

  Precisa do `gh` logado (`gh auth login`).
- **Processos:** os que mais usam CPU, com botão para encerrar.

Ele fecha do mesmo jeito que o painel de cima.

## Atalhos

| Atalho | Ação |
|---|---|
| Super (toque) | painel com busca |
| Super (segurar) | legendas |
| Super+N | painel |
| Super+D | painel de dev |
| Super+Shift+D | maximizar janela |
| Ctrl+Alt+Del | menu de energia |
| Super+V / Super+. | clipboard / emoji |
| Super+Shift+S | recorte |
| Ctrl+Super+T / Ctrl+Super+Alt+T | escolher / sortear wallpaper |
| Ctrl+Super+R | reiniciar o shell |
| Ctrl+Super+P | voltar ao illogical-impulse |

Os atalhos usam os mesmos nomes globais do illogical-impulse, então os binds do Hyprland não mudam. A exceção é o Super+D, que no illogical-impulse maximiza a janela; em `~/.config/hypr/custom/keybinds.lua`:

```lua
hl.unbind("SUPER + D")
hl.bind("SUPER + D", hl.dsp.global("quickshell:devPanelToggle"))
hl.bind("SUPER + SHIFT + D", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
```

## Tema

Uma cor de destaque pinta tudo: shell, wallpaper, bordas do Hyprland, Kitty, fuzzel, hyprlock, GTK e KDE (inclusive as pastas do Dolphin, num tema de ícones `Umbra` gerado a partir do Papirus). Ela pode ser escolhida no painel ou pelo terminal:

```sh
python3 scripts/theme.py --accent '#7fa7d9' --blur on --opacity 0.8
```

A escolha fica em `~/.local/state/umbra/theme.json`.

## WhatsApp

A aba usa `bridge/wa`, um cliente **não oficial** (whatsmeow) que entra como aparelho conectado, igual ao WhatsApp Web. O WhatsApp pode bloquear contas que usam clientes assim, então use por sua conta.

```sh
cd bridge/wa && go build -o umbra-wa .
```

O shell inicia o bridge sozinho, e o bridge fecha junto com ele. Na primeira vez, leia o QR code na aba (WhatsApp › Aparelhos conectados). O histórico completo vem do celular aos poucos, e rolar até o topo de uma conversa busca mensagens mais antigas.

Daqui dá para enviar texto e figurinhas; fotos e áudios só chegam. Conversas silenciadas ou arquivadas não notificam. A sessão e as mensagens ficam só no seu PC, em `~/.local/state/umbra/wa/`, e a mídia em `~/.cache/umbra/wa/`.

## Instagram

A aba usa `bridge/ig`, também **não oficial** (instagrapi). O risco é maior que no WhatsApp: o Instagram costuma pedir verificação no começo e pode bloquear ações por um tempo.

```sh
cd bridge/ig && python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
```

Entre pela aba com usuário e senha. Se a conta tiver verificação em duas etapas, ou se o Instagram mandar um código, aparece um campo para ele ali mesmo. A senha vai direto para o Instagram e não é guardada; só a sessão fica salva, em `~/.local/state/umbra/ig/`, e é reaproveitada quando o shell reinicia, sem novo login. Para sair, use "Sair de @usuário" no fim da lista.

Para diminuir o risco:
- o bridge busca mensagens a cada ~45 s (~30 s com uma conversa aberta), com um intervalo aleatório;
- se o Instagram pedir para esperar, ele para por 15 minutos e avisa na aba;
- ele não segue, não curte e não manda nada sozinho;
- use a internet de sempre, sem VPN.

Por isso as mensagens podem levar até ~45 s para aparecer. Daqui só dá para enviar texto. Fotos temporárias aparecem só como aviso, para ver no app.

## Requisitos

- **Base:** Hyprland com config em Lua, Quickshell 0.3 e illogical-impulse (atalhos e alguns scripts).
- **Fontes:** Space Grotesk, JetBrains Mono Nerd Font e Material Symbols Rounded.
- **Programas:**
  - `python3`, `brightnessctl` e `notify-send` (libnotify);
  - `qalc` (contas na busca);
  - `fuzzel` e `cliphist` (clipboard e emoji);
  - `hyprshot` (recorte);
  - ImageMagick (wallpapers);
  - `qt6-multimedia` e `qt6-imageformats` (áudios e figurinhas);
  - `docker`, `github-cli` e `code`, para o painel de dev;
  - `go`, para o WhatsApp.

## Instalação

```sh
git clone https://github.com/arthurmeelo/umbra.git ~/.config/quickshell/umbra
~/.config/quickshell/umbra/install.sh
```

O `install.sh` (só Arch) instala os programas e fontes da lista acima com pacman e yay/paru, compila o bridge do WhatsApp, cria o ambiente do Instagram e gera os wallpapers. Ele não instala o Hyprland nem o illogical-impulse.

Em `~/.config/hypr/custom/variables.lua`, coloque `hl.env("qsConfig", "umbra")` e reinicie o shell. Para voltar, troque para `"ii"`.
