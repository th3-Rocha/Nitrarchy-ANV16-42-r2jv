# TASKS — Nitrarchy

> Esta lista é do plano original, de antes do painel. O que existe e funciona hoje está no [README](README.md).

Legenda: `[ ]` a fazer · `[~]` código pronto, aguardando teste no notebook · `[x]` feito · `[-]` descartado (motivo na linha).
Quem executa: 👤 El no notebook/Windows · 🤖 Claude Code.
Regra: uma fase só começa quando a anterior está toda `[x]` ou `[-]`, exceto onde indicado.

**Fase atual: -1**

---

## Fase -1 — Windows de fábrica (antes de instalar Linux) 👤

Objetivo: deixar a BIOS atualizada (reduz o risco do bug do F2) e anotar o comportamento de referência do Windows.

- [ ] 👤 Atualizar BIOS e firmware pela página de suporte da Acer (ANV16-42). Anotar versão antes/depois em `docs/hardware-map.md`.
- [ ] 👤 Entrar na BIOS (F2) e fotografar todas as abas. Anotar: opção de MUX/GPU existe? Secure Boot? Modo do SSD (AHCI/NVMe ou RAID/VMD)? Fast Boot?
- [ ] 👤 Desligar **Fast Boot** e **Secure Boot**. Não mexer em mais nada.
- [ ] 👤 NitroSense: o MUX aparece lá? Quais modos existem (Silent/Balanced/Performance/Turbo/Eco)? Tem limite de carga 80%?
- [ ] 👤 Gerenciador de Tarefas > Desempenho > Memória: "Slots usados: X de 2".
- [ ] 👤 Gerenciador de Dispositivos: anotar Ethernet, áudio (codec Realtek ALCxxxx), touchpad, câmera, Wi-Fi.
- [ ] 👤 Com monitor externo na HDMI e depois na USB-C, abrir o Gerenciador de Tarefas > GPU (ou GPU-Z/HWiNFO) e anotar **qual GPU** controla cada porta com MUX em híbrido.
- [ ] 👤 20 min de jogo/benchmark no monitor externo, em Performance e em Turbo, com HWiNFO aberto: W da GPU (chega a ~95 W?), W da CPU, a bateria cai na tomada? Anotar.
- [ ] 👤 Decidir se o Windows fica (dual boot no 2º SSD no futuro) ou sai. Registrar em `docs/decisoes.md`.

## Fase 0 — Mapeamento no Linux (antes de qualquer código C#)

Objetivo: `docs/hardware-map.md` responder todas as perguntas da sua seção "Perguntas abertas".

- [ ] 🤖 Escrever `scripts/discover.sh` (só leitura, idempotente, gera markdown em `docs/hardware-map.generated.md`). Cobrir:
  - DMI (`product_name`, `product_sku`, `board_name`, `bios_version`), `/proc/version`, `/proc/cmdline`
  - `lspci -Dnnk`, `lsusb`, `lsmod | grep -E 'acer|linuwu|nvidia|amdgpu|mt79'`
  - mapa conector → driver: `for c in /sys/class/drm/card*-*; do ...; done`
  - `/sys/firmware/acpi/platform_profile{,_choices}`
  - `sensors -j`, lista de `/sys/class/hwmon/*/name`
  - `/proc/driver/nvidia/gpus/*/power`, `power/{control,runtime_status}` da dGPU, `/proc/driver/nvidia/params | grep -i dynamic`
  - `/sys/class/power_supply/*/` (nomes e atributos, sem escrever), `upower -d`
  - `ls /sys/class/leds/`, `ls /sys/class/backlight/`
  - `cat /sys/power/mem_sleep`, `iw dev`, `nmcli dev`, `arecord -l`, `aplay -l`, `cat /proc/asound/card*/codec#* | grep -E 'Codec|Vendor Id'`, `v4l2-ctl --list-devices`
  - `sudo dmidecode -t memory` (resumo: slots, tamanho, part number)
  - `efibootmgr` **sem argumentos** (só listar)
- [ ] 👤 Rodar `discover.sh` com: (a) sem monitor externo, (b) monitor na HDMI, (c) monitor na USB-C. Commitar as saídas.
- [ ] 👤 **Logo após instalar o Omarchy:** reiniciar sem periféricos e confirmar que **F2 abre a BIOS**. Anotar resultado. Se travar → `docs/recuperacao-bios.md`.
- [ ] 👤 Perfis: `modprobe acer_wmi` padrão e com `predator_v4=1`; anotar `platform_profile_choices` em cada caso; trocar cada perfil via `powerprofilesctl set` e ouvir/medir RPM.
- [ ] 👤 Testar `acer-wmi-battery-dkms`: compila no 7.2.x? Qual atributo expõe? Para em 80%? Persiste após reboot?
- [ ] 👤 Testar Linuwu-Sense **só depois** do item acima: compila no 7.2.x? Quais atributos em `.../nitro_sense/`? RPM aparece? `fan_speed` máx funciona? Conflita com PPD? GPU segue chegando a ~95 W?
- [ ] 👤 RTD3 em idle sem monitor externo, kernel 7.2.x: `Runtime D3 status: Enabled (fine-grained)` e `Video Memory: Off`? `runtime_status = suspended`? Sobrevive a suspend/resume?
- [ ] 👤 `AQ_DRM_DEVICES` só AMD no modo Código: sessão sobe? Algum travamento em 30 min?
- [ ] 👤 Mesa: comparar `amd-igpu:nvidia-dgpu` vs `nvidia-dgpu:amd-igpu` com monitor de jogo na porta da NVIDIA a 180 Hz (cursor, jogo, vídeo). Registrar vencedora em `docs/decisoes.md`.
- [ ] 👤 Monitor na porta da NVIDIA: dGPU não dorme (esperado). Desplugar → volta pra D3cold?
- [ ] 👤 Em jogo: `nvidia-smi -q -d POWER` → limite e consumo chegam a ~95 W? `nvidia-powerd` ativo?
- [ ] 👤 Desligar o carregador com a dGPU acordada: ela some do barramento?
- [ ] 👤 Tempo de desligar o notebook (trava ~2 min em `nv_pci_shutdown`?).
- [ ] 👤 10× `systemctl suspend` com `amdgpu.dcdebugmask=0x610`: volta sempre? Wi-Fi tem tráfego (`iperf3`/download)? BT volta? Tela a 180 Hz sem artefato?
- [ ] 👤 Drenagem: 8 h suspenso e 8 h desligado (% de bateria).
- [ ] 👤 Consumo idle no Código: `cat /sys/class/power_supply/BAT*/power_now` (média de 5 min, brilho 50%).
- [ ] 👤 Teclas: `evtest`/`wev` pra tecla NitroSense, Fn de brilho, Fn+F11/F12, mic, touchpad on/off, Copilot (se existir).
- [ ] 👤 Áudio: alto-falantes, mic interno, headset no combo-jack; câmera; touchpad.
- [ ] 👤 Carregar por USB-C PD (carregador 65–100 W).
- [ ] 👤 Tampa fechada com monitor externo, 30 min de jogo: temperaturas CPU/GPU.
- [ ] 🤖 Consolidar tudo em `docs/hardware-map.md` (curado, a partir do `.generated.md`), atualizar tabela do `docs/plano.md` §1 e fechar as perguntas abertas.

## Fase 1 — Núcleo (status, perfil, bateria, doctor) 🤖

- [ ] Solution `Nitrarchy.sln` + projetos + `Directory.Build.props` (AOT, nullable, warnings como erro).
- [ ] `ISysfs` com raiz configurável + árvore falsa nos testes, montada a partir dos valores reais do `hardware-map.md`.
- [ ] `HardwareGuard`: lê DMI, recusa escrita fora do ANV16-42 (`--force`).
- [ ] `GpuState`: BDFs (do mapa ou detectados por vendor), `runtime_status`, parse de `/proc/driver/nvidia/gpus/*/power`; `nvidia-smi` só se `active`.
- [ ] Sensores: `k10temp`, `amdgpu`, `nvme`, hwmon do `acer_wmi`/Linuwu (se existir RPM), bateria/fonte via UPower D-Bus.
- [ ] `ProfileService` via D-Bus do PPD (`org.freedesktop.UPower.PowerProfiles`); `turbo` conforme decisão da Fase 0.
- [ ] `BatteryLimitService` (atributo descoberto na Fase 0), com leitura de volta e reaplicação no boot/resume se não persistir.
- [ ] `FanService` só se Linuwu-Sense aprovado; senão `nitroctl fan` retorna erro explicativo.
- [ ] `nitrod`: socket `$XDG_RUNTIME_DIR/nitrod.sock`, JSON por linha, status em stream a cada 2 s (sem acordar dGPU).
- [ ] Notificação "bateria descarregando na tomada" (online=1 + descarregando > 60 s), via `org.freedesktop.Notifications`.
- [ ] `nitroctl status|profile|battery-limit|fan|doctor` (checklist do `CLAUDE.md`).
- [ ] `system/`: modprobe, udev (RTD3, symlinks de GPU, permissões de grupo `nitro`), `nitrod.service` (user).
- [ ] `scripts/install.sh`: `omarchy pkg add`, cria grupo `nitro`, copia `system/`, regenera initramfs, parâmetros de kernel pelo Limine do Omarchy, habilita `nvidia-powerd` e `nitrod`. Idempotente. **Sem NVRAM.**

**Pronto quando:** `status --json` < 50 ms sem acordar a dGPU; dGPU em D3cold em idle; trocar perfil muda o ruído; limite de 80% segura; jogar em Turbo com a fonte no limite gera a notificação; `doctor` todo OK.

## Fase 2 — Integração com o Omarchy 4.5 🤖

- [ ] Clonar `omarchy.clock` e documentar o formato real do manifest em `integrations/omarchy-plugin/README.md`.
- [ ] Plugin `bar-widget`: ícone do perfil, temp CPU/GPU, W do sistema, modo, estado da dGPU; vermelho se descarregando na tomada ou RTD3 quebrado. Clique = cicla perfil; botão direito = menu.
- [ ] Plugin `panel`: detalhes do `status`.
- [ ] Trecho do `omarchy-menu.jsonc`: Código, Mesa, Mesa fechado, perfis, ventoinha máx (se houver).
- [ ] `integrations/hypr/nitro.lua`: tecla NitroSense → ciclar perfil (se o `acer_wmi` já trata a tecla, decidir um dono só); Fn+F11/F12 via hwdb se não funcionarem.
- [ ] Teclado físico é **italiano**, mas o El digita em **US internacional com Caps Lock como AltGr**: configurar o layout de entrada assim no Hyprland e documentar (as teclas impressas não batem, é intencional).
- [ ] `install.sh` instala plugin (`omarchy plugin add --enable`) e mescla o menu.

**Pronto quando:** tudo da Fase 1 acessível sem terminal; `omarchy plugin validate` passa.

## Fase 3 — Modos Código / Mesa / Mesa fechado 🤖

- [ ] `nitroctl mode code|desk`: backup, mescla linha `AQ_DRM_DEVICES` no env do uwsm, grava estado, pede reboot (`--no-reboot` pra teste).
- [ ] `desk` ↔ `desk-closed` sem reboot: `disable`/`enable` do eDP por `desc:` via IPC, mover workspaces e voltar.
- [ ] Bind do switch da tampa em Lua; logind `HandleLidSwitchDocked=ignore`; conferir que o idle/lock do omarchy-shell não suspende com tampa fechada e externos ativos.
- [ ] Pós-boot: refresh da tela por modo (60/180 Hz), perfil, Wi-Fi power save via NM.
- [ ] Notificações: monitor de jogo fora da NVIDIA; Mesa na bateria (sugerir Código); Código com monitor plugado (sugerir Mesa).
- [ ] Monitores desplugados em `desk-closed` → reativar eDP primeiro.
- [ ] Failsafe: contador de boot falho → Mesa com eDP ligado.

**Pronto quando:** Código com dGPU em D3cold e idle medido (meta ≤ 7 W), mantido após suspend; Mesa com 3 telas e jogo a 180 Hz sem engasgo; tampa troca Mesa ↔ Mesa fechado em < 2 s sem suspender nem perder janelas.

## Fase 4 — Extras 🤖

- [ ] Curva de ventoinha própria (só com Linuwu-Sense), failsafe pra auto.
- [ ] Panel com gráfico de temp e W (CPU, GPU, sistema vs 135 W da fonte).
- [ ] Retroiluminação do teclado por modo (se controlável).
- [ ] Hook de resume pro MT7922 (recarregar `mt7921e`) **só** se a Fase 0 mostrar o problema.
- [ ] Avaliar `cardwire` como fallback se o RTD3 se mostrar instável.

## Futuro (sem fase)
- [ ] 👤 2º pente 16 GB DDR5-5600 SO-DIMM (~1 ano). Depois: medir ganho de FPS e atualizar `doctor`.
- [ ] 👤 Ao sair o kernel 7.3 com o patch #1512 no `nvidia-open`: testar RTD3 antes de destravar o kernel.
