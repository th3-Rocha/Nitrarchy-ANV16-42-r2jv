# Nitrarchy: plano original

> Este era o README até 26/12/2026. É o plano feito antes de o notebook chegar: o daemon `nitrod` e o `nitroctl` ainda não existem. O que funciona hoje está no [README](../README.md) e o que foi medido, no [hardware-map](hardware-map.md).

Controle de hardware e modos de uso para o **Acer Nitro V 16 AI ANV16-42-R2JV** (part number `NH.QYWET.00D`, Unieuro, teclado italiano) rodando **Omarchy 4.5** (Arch + `linux-omarchy` 7.2.x + Hyprland ≥ 0.55 + shell Quickshell).

> CLI `nitroctl`, daemon `nitrod`. Projetos .NET: `Nitro.Core`, `Nitro.Daemon`, `Nitro.Cli`.

Este plano é o **documento de produto**. Quem for implementar (humano ou IA) lê nesta ordem:
1. [`CLAUDE.md`](../CLAUDE.md): regras de trabalho e o que nunca fazer
2. este plano: objetivo, hardware, modos, decisões
3. [`TASKS.md`](../TASKS.md): o que fazer agora, fase por fase
4. [`docs/hardware-map.md`](hardware-map.md): **fonte da verdade** sobre caminhos sysfs, IDs e nomes (preenchido na Fase 0)
5. [`docs/decisoes.md`](decisoes.md): por que cada escolha foi feita
6. [`docs/recuperacao-bios.md`](recuperacao-bios.md): o que fazer se a BIOS da Acer travar no F2

> Escopo: **só este modelo** (Ryzen 7 260 + RTX 5050 Laptop 95 W + MUX). Não tentar ser genérico pra outros Nitro/Predator.
>
> Histórico: o projeto se chamou *Tufarchy* por um tempo, quando a compra ia ser o ASUS TUF FX610JH. A compra fechou no Nitro (Black Friday, 27/11/2026). Tudo que era ASUS (`asusd`, `asus-armoury`, Intel iGPU) saiu.
>
> Estado da pesquisa: **novembro/2026**. Não há relato público do ANV16-42 rodando Linux com detalhes. Tudo que vem de modelo irmão (ANV16S-41, ANV16-41, AN16-42, ANV15-41, ANV15-51) está marcado ⚠️. Pesquisa completa: [`docs/pesquisa-nitro-2026-11.md`](pesquisa-nitro-2026-11.md).

---

## 0. Ecossistema em nov/2026 (ler antes de tudo)

**Qualquer tutorial de Omarchy anterior a agosto/2026 está desatualizado.**

| Antes (Omarchy 3) | Agora (Omarchy 4.5) | Impacto |
|---|---|---|
| Waybar, Walker, Mako, SwayOSD, hyprlock, hypridle | **Um único processo Quickshell** (`omarchy-shell`) | A UI é um **plugin do omarchy-shell** (QML) |
| Menu do Walker | Paleta de comandos JSONC em `~/.config/omarchy/extensions/omarchy-menu.jsonc` | Entradas de modo vão nesse JSONC |
| `hyprland.conf` (hyprlang) | `~/.config/hypr/hyprland.lua` (Lua, `hl.*`) | Binds e regras em Lua |
| iwd | NetworkManager | Wi-Fi power save via `nmcli` |
| `basecamp/omarchy` | `omacom/omarchy` | Links |
| `pacman -Syu` | `omarchy update` / `omarchy pkg add` | **Nunca** `pacman -Syu` direto |
| Kernel `linux` | `linux-omarchy` 7.2.x (BORE) + `linux-omarchy-headers` | DKMS compila contra esses headers |
| `supergfxctl` | **Descontinuado**; sucessor `cardwire` (em desenvolvimento) | Nenhum dos dois no MVP: o modo Código usa RTD3 |

Variáveis `AQ_*` ficam em `~/.config/uwsm/env-hyprland` (`export KEY=VAL`), **não** no `hyprland.lua`, e só valem após logout/reboot. ⚠️ Confirmar o caminho no Omarchy 4.5 instalado (a pesquisa cita também `~/.config/hypr/envs.conf`, formato antigo).

Ecossistema Acer no Linux:

| Peça | O que é | Status no ANV16-42 |
|---|---|---|
| `acer_wmi` (in-tree) | Driver oficial. Com `predator_v4=1` expõe `platform_profile` em irmãos (ANV15-51). Patch de out/2026 liga a tecla de modo (0x4) à troca de perfil | ❓ sem quirk confirmado pro ANV16-42 |
| `acer-wmi-battery` (DKMS, AUR `acer-wmi-battery-dkms`) | Só o limite de carga em 80% ("health mode") | ⚠️ não testado neste modelo |
| Linuwu-Sense / `acer-wmi-linuwu` (DKMS) | **Substitui** o `acer_wmi`: ventoinhas (RPM, máx, manual), perfis, bateria, RGB | ⚠️ funciona no ANV16S-41; compilação no 7.2.x não confirmada; no ANV16-41 travou a GPU em 50 W |
| DAMX (Div-Acer-Manager-Max) | GUI + daemon em cima do Linuwu-Sense | **Não usar**: concorre com o widget |
| NitroSense | Só Windows | — |

---

## 1. Hardware alvo

Legenda: ✅ confirmado pro ANV16-42 · ⚠️ inferido de irmão ou funciona com ajuste · ❓ sem informação (Fase 0).

| Item | Valor | Driver no Linux | Status |
|---|---|---|---|
| CPU | AMD Ryzen 7 260 (Hawk Point, Zen 4, 8c/16t, até 5,1 GHz); ~53–59 W sustentados | `amd_pstate`, `k10temp`, `amd-ucode` | ✅ |
| NPU | XDNA 1, 16 TOPS | ❓ | ❓ fora do escopo |
| iGPU | Radeon 780M (RDNA3, DCN 3.1.4) | `amdgpu` | ⚠️ **obrigatório** `amdgpu.dcdebugmask=0x610` (PSR/Panel Replay: travamentos, artefatos, falha pós-s2idle) |
| dGPU | RTX 5050 Laptop 8 GB, 128-bit, **até 95 W** (Dynamic Boost incluído) | `nvidia-open` **obrigatório** (Blackwell) | ⚠️ RTD3 ok no 6.18 LTS; **não testado no 7.2**; **quebrado no 7.3** (#1507) |
| MUX | **Tem** | ❓ sem interface no Linux; não se sabe se é só na BIOS ou também no NitroSense | ❓ Fase -1 e 0 |
| Tela | 16" WUXGA 1920×1200 IPS **180 Hz** | eDP: na iGPU com MUX em híbrido; na dGPU com MUX em discreto | ✅ painel; ⚠️ ligação |
| HDMI | 1× HDMI 2.1 | ❓ ligada na AMD ou na NVIDIA em híbrido | ❓ **pergunta nº 1 da Fase 0** |
| USB-C | 1× ou 2× USB4 40 Gbps (fontes divergem), DP Alt Mode, PD até 100 W ⚠️ | ❓ idem | ❓ |
| USB-A | 3× | nativo | ✅ |
| Ethernet | Gigabit (chip não documentado) | ❓ | ❓ |
| Wi-Fi / BT | MediaTek MT7922 (RZ616) Wi-Fi 6E + BT 5.2/5.3, placa M.2 Key E trocável | `mt7921e` + `btusb` | ⚠️ regressões pós-suspend em 2026; `linux-firmware` 20250917-2 quebrado |
| Áudio | Realtek (codec ❓), DTS:X Ultra, 3 mics | `snd_hda_intel` | ❓ irmãos com mic interno/combo-jack não detectado |
| Webcam | 720p | `uvcvideo` esperado | ❓ |
| Teclado | Retroiluminado (cor/zonas ❓), tecla NitroSense/modo, layout **italiano** físico | `atkbd` / `acer_wmi` | ⚠️ irmão AN16-42 precisou de regra hwdb pra Fn+F11/F12 |
| Touchpad | Precision Touchpad (chip ❓) | `i2c-hid`/`hid-multitouch` esperado | ❓ |
| Bateria | 76 Wh (AP24A7Q) | `BAT*` via `acpi` | ✅ |
| Fonte | **135 W**; placa travada em 135 W | — | ✅ **descarrega na tomada** com picos de 150–180 W (Turbo + jogo) |
| RAM | 16 GB DDR5-5600, **1×16 GB** (single channel), 2 slots, máx. 64 GB | — | ⚠️ 1×16 visto na unidade da LaptopMedia; confirmar no R2JV. 2º pente: daqui a ~1 ano |
| SSD | 1 TB NVMe PCIe 4.0 (WD SN5000S) + **2º M.2 2280 livre** | `nvme` | ✅ |
| Firmware | BIOS Acer (fabricante do firmware ❓) | — | ⚠️ **bug conhecido**: BIOS trava no F2 depois de mexer na NVRAM com `efibootmgr`/`sbctl` (ver `docs/recuperacao-bios.md`) |

### O que o Linux já cobre e o que este projeto adiciona
1. **Perfil de energia**: `acer_wmi` (`platform_profile`) + power-profiles-daemon, se o firmware aceitar. Fallback: Linuwu-Sense.
2. **Limite de carga 80%**: `acer-wmi-battery` ou Linuwu-Sense.
3. **Ventoinha máxima / RPM**: só Linuwu-Sense. Se não compilar no 7.2, fica fora do MVP.
4. **dGPU dormindo**: RTD3 do driver NVIDIA (`NVreg_DynamicPowerManagement=0x02` + `power/control=auto`).
5. **Modos Código / Mesa / Mesa fechado**, widget, menu, notificações (bateria descarregando na tomada, monitor de jogo na porta errada, RTD3 quebrado, GPU travada abaixo de 95 W): **é isso que este projeto faz**.

---

## 2. Objetivo

Três modos de uso integrados ao Omarchy 4.5. **Jogo só em monitor externo, nunca na tela do notebook.** O notebook fica na tomada ~95% do tempo.

| | **Código** (rua) | **Mesa** (3 telas) | **Mesa fechado** (2 externos, tampa fechada) |
|---|---|---|---|
| CLI | `nitroctl mode code` | `nitroctl mode desk` | `nitroctl mode desk-closed` (ou automático ao fechar a tampa na Mesa) |
| MUX | híbrido | híbrido ⚠️ (ver "MUX" abaixo) | idem |
| dGPU | **D3cold (RTD3)** | acordada se houver monitor nela ou jogo | idem |
| `AQ_DRM_DEVICES` | `/dev/dri/amd-igpu` ⚠️ (se travar, `amd-igpu:nvidia-dgpu`) | ordem decidida na Fase 0 (ver abaixo) | igual à Mesa |
| Tela interna | ligada, 60 Hz | ligada, 180 Hz | **desligada** (`disable` no Hyprland) |
| Monitor de jogo | — | porta ligada na NVIDIA | idem |
| Perfil | `power-saver` | `balanced` pra codar, `performance` pra jogar (sem reboot) | igual à Mesa |
| Wi-Fi power save | on | off | off |
| Limite de carga | 80% | 80% | 80% |
| Tampa fechada | suspende | sem monitor externo suspende; com monitor vira Mesa fechado | não suspende |
| Meta | idle ≤ 7 W ⚠️ (Hawk Point HS com dGPU em D3cold) | 3 telas / jogo no monitor da NVIDIA | 2 telas, menos calor |

Transições:
- `code` ↔ `desk`/`desk-closed`: muda `AQ_DRM_DEVICES` → **reboot** (logout não basta com segurança).
- `desk` ↔ `desk-closed`: só `disable`/`enable` do eDP via IPC → **sem reboot**. O bind do switch da tampa faz isso sozinho.
- Desplugar os monitores em `desk-closed` → o `nitrod` reativa o eDP antes de qualquer coisa (nunca ficar sem tela).

### Ordem do `AQ_DRM_DEVICES` na Mesa
Há duas evidências em conflito:
- Hyprland #12284 / CachyOS: listar **só a AMD** trava se houver saídas na NVIDIA; com as duas, a AMD primeiro funcionou.
- Relatos de Omarchy híbrido: iGPU primária engasga cursor e quadros nas saídas da NVIDIA → NVIDIA primeiro.

Decisão: testar as duas ordens na Fase 0 com o monitor de jogo na porta da NVIDIA (180 Hz, mover o cursor, jogo rodando) e registrar a vencedora em `docs/decisoes.md`.

### MUX
- Com MUX em **híbrido**, o eDP fica na Radeon. Como não vamos jogar no eDP, a perda de cópia PRIME só importa se **nenhuma** saída externa estiver na NVIDIA.
- Se HDMI/USB4 estiverem na NVIDIA em híbrido (provável em Nitro), o jogo no monitor externo roda sem cópia: igual a ter MUX. **MUX fica em híbrido sempre.**
- Se as duas saídas estiverem na AMD em híbrido, a alternativa é MUX em discreto na Mesa. Se for só na BIOS, isso exige entrar no F2 a cada troca, o que **conflita com o bug de NVRAM da Acer**. Só considerar depois de semanas sem travamento do F2. Registrar em `docs/decisoes.md`.

---

## 3. Decisões de design (não mudar sem registrar em `docs/decisoes.md`)

- **1 núcleo + plugins finos.** Toda lógica fica no `nitrod`. UI (plugin do shell, menu JSONC, binds Lua) só chama `nitroctl` ou lê o socket.
- **Sem daemon root.** O `nitrod` é **serviço systemd de usuário**. Escrita em sysfs (perfil, limite de carga, ventoinha) acontece por:
  1. D-Bus do power-profiles-daemon (perfil), ou
  2. atributos sysfs com grupo `nitro` e modo `0664`, aplicados por **regra udev** instalada pelo `install.sh` (caminhos exatos vindos do `hardware-map.md`).
  Nada de `sudo` em runtime, nada de helper setuid.
- **Dono único do perfil: power-profiles-daemon**, porque o menu/OSD de energia do Omarchy usa o PPD. Mapeamento esperado: `power-saver` = Silent/Eco, `balanced` = Balanced, `performance` = Performance. ⚠️ O **Turbo** do NitroSense pode não ter equivalente; se existir como perfil extra do `acer_wmi`, ele fica fora do PPD e o `nitrod` escreve direto (decidir na Fase 0). Se Linuwu-Sense for instalado, ele não pode brigar com o PPD: um só escreve `platform_profile`.
- **Performance > Turbo pra jogar.** Teste no irmão ANV16S-71: Performance fica a 2–3 FPS do Turbo, esquenta menos e reduz a descarga na tomada com a fonte de 135 W.
- **Aviso de bateria descarregando na tomada.** `nitrod` lê UPower: se `online=1` e a bateria está **descarregando** por mais de 60 s → notificação ("fonte de 135 W no limite; use Performance em vez de Turbo"). Não troca perfil sozinho.
- **RTD3 configurado no install**, nos três modos:
  ```ini
  # /etc/modprobe.d/nitro-nvidia.conf
  options nvidia NVreg_DynamicPowerManagement=0x02
  options nvidia NVreg_TemporaryFilePath=/var/tmp
  ```
  ```
  # /etc/udev/rules.d/80-nitro-nvidia-pm.rules
  ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030*", ATTR{power/control}="auto"
  ```
  ⚠️ Conferir a classe PCI real (0x0300 VGA ou 0x0302 3D) no `hardware-map.md`. Regenerar initramfs depois.
- **Parâmetros de kernel** (via mecanismo do Omarchy/Limine, nunca editando NVRAM): `amdgpu.dcdebugmask=0x610 nvidia_drm.modeset=1`.
- **Kernel travado na série 7.2.x** enquanto o RTD3 estiver quebrado no 7.3 (#1507, patch #1512). `doctor` avisa.
- **`linux-firmware` ≠ 20250917-2** (quebra o MT7922). `doctor` avisa.
- **Symlinks estáveis de GPU via udev**: `/dev/dri/amd-igpu` e `/dev/dri/nvidia-dgpu`, casando `KERNELS=="0000:<bdf>"`. Nunca `card0`/`card1`; nunca `/dev/dri/by-path/...` em `AQ_DRM_DEVICES` (o `:` conflita com o separador).
- **`nitroctl mode` mescla** o arquivo de env: troca só a linha `AQ_DRM_DEVICES` e preserva as variáveis NVIDIA que o Omarchy 4.5 gera.
- **Monitores por `desc:` (EDID)**, não por conector.
- **Dynamic Boost:** `nvidia-powerd.service` habilitado. `doctor` confere o limite com `nvidia-smi -q -d POWER` **só se a dGPU estiver acordada**, e avisa se ficar perto de 50 W (bug visto no ANV16-41 com Linuwu-Sense mal configurado).
- **Não acordar a dGPU à toa.** Antes de `nvidia-smi`/NVML, ler `/sys/bus/pci/devices/<bdf>/power/runtime_status`. Se `suspended`, reportar "dormindo". Estado do RTD3 vem de `/proc/driver/nvidia/gpus/*/power` (não acorda).
- **Nunca tocar na NVRAM UEFI.** Nem `efibootmgr -c`, nem `sbctl enroll`, nem `bootctl install` por script. Uma entrada de boot só, criada pelo instalador do Omarchy. Secure Boot **desligado** no MVP.
- **Sem EC/raw WMI.** Nada de `ec_sys`, `acpi_call`, escrita em `/sys/kernel/debug`.
- **Failsafe:** se a sessão não subir após trocar de modo (contador de boot falho), volta pra Mesa com eDP ligado.
- **Escopo fechado:** ler DMI no start; recusar escrita se não for o ANV16-42 (`--force` pra teste).

---

## 4. Arquitetura

```
┌──────────────── UI (Omarchy 4.5) ─────────────────┐
│ Plugin omarchy-shell (bar-widget + panel, QML)    │
│ Menu: ~/.config/omarchy/extensions/omarchy-menu.jsonc │
│ Binds: ~/.config/hypr/nitro.lua (tecla NitroSense, tampa) │
└────────────────────────┬──────────────────────────┘
                         │ nitroctl  /  socket direto do QML
                         ▼
      Unix socket $XDG_RUNTIME_DIR/nitrod.sock (JSON lines)
                         ▼
            nitrod (systemd --user, sem root)
          ▼ D-Bus                         ▼ sysfs (grupo nitro, via udev)
 power-profiles-daemon · UPower       limite de carga · ventoinha (se Linuwu)
 · NetworkManager · Hyprland IPC
                         ▼ só leitura
 hwmon (k10temp, amdgpu, nvme, acer) · /proc/driver/nvidia/gpus/*/power
 · nvidia-smi (só se dGPU acordada)
```

- **Linguagem:** C# / .NET com **Native AOT**. CLI e daemon no mesmo solution.
- **IPC:** socket Unix, JSON por linha. O QML pode ler em stream ou chamar `nitroctl status --json`.
- **D-Bus:** `Tmds.DBus.Protocol` (AOT-friendly).
- **Config:** `~/.config/nitrod/config.json`; estado: `~/.local/state/nitrod/state.json`.

### Contrato da CLI
```
nitroctl status [--json]          # temps, RPM, W, perfil, modo, dGPU (D3cold/ativa), bateria, fonte
nitroctl profile <power-saver|balanced|performance|turbo>
nitroctl fan <auto|max>           # só se Linuwu-Sense estiver ativo; senão erro claro
nitroctl battery-limit <on|off>   # Acer só tem "health mode" 80% liga/desliga ⚠️ confirmar
nitroctl mode <code|desk|desk-closed> [--no-reboot]
nitroctl doctor                   # ver CLAUDE.md
```

---

## 5. Estrutura do repo

```
nitrarchy/
├── README.md  CLAUDE.md  TASKS.md
├── src/
│   ├── Nitro.Core/        # sysfs/hwmon, D-Bus (PPD, UPower, NM), Hyprland IPC, status NVIDIA sem acordar
│   ├── Nitro.Daemon/      # nitrod
│   └── Nitro.Cli/         # nitroctl
├── tests/Nitro.Core.Tests/  # com sysfs falso em diretório temporário
├── integrations/
│   ├── omarchy-plugin/    # manifest.json + Bar.qml + Panel.qml
│   ├── omarchy-menu/      # trecho de omarchy-menu.jsonc
│   └── hypr/              # nitro.lua (binds, tampa, monitores por desc:), env-hyprland.{code,desk}
├── system/
│   ├── modprobe/          # nitro-nvidia.conf (+ acer_wmi.conf se precisar de predator_v4=1)
│   ├── udev/              # 70-nitro-gpu-symlinks.rules, 80-nitro-nvidia-pm.rules, 90-nitro-sysfs-perms.rules
│   ├── kernel-cmdline/    # parâmetros pro Limine do Omarchy
│   └── systemd/user/      # nitrod.service
├── scripts/
│   ├── discover.sh        # Fase 0 → docs/hardware-map.md
│   └── install.sh         # omarchy pkg add; nunca pacman -Syu; nunca efibootmgr
└── docs/
    ├── hardware-map.md  decisoes.md  recuperacao-bios.md
    ├── pesquisa-nitro-2026-11.md  prompt-pesquisa-nitro.md
```

### Plugin do omarchy-shell
- `~/.config/omarchy/plugins/<id>/manifest.json` (`schemaVersion`, `id`, `name`, `kinds`, `entryPoints`) + QML.
- `kinds`: `bar-widget` (perfil, temp, W, modo; vermelho se descarregando na tomada ou RTD3 quebrado) e `panel` (detalhes).
- `omarchy plugin add <dir> --enable`, `omarchy plugin validate <dir>`, `omarchy-shell shell rescanPlugins`.
- **Antes de codar:** `omarchy plugin clone omarchy.clock` e copiar o formato exato do manifest da versão instalada.

---

## 6. Dependências

| Pacote | Origem | Para quê |
|---|---|---|
| `nvidia-open-dkms`, `nvidia-utils`, `lib32-nvidia-utils` | oficial (Omarchy 4.5 instala) | RTX 5050 |
| `linux-omarchy-headers`, `dkms` | Omarchy | DKMS |
| `amd-ucode`, `linux-firmware` (≠ 20250917-2) | oficial | CPU, MT7922 |
| `power-profiles-daemon` | oficial | dono do perfil |
| `acer-wmi-battery-dkms` | AUR | limite 80% (opção A) |
| Linuwu-Sense (`acer-wmi-linuwu`) | GitHub, DKMS | ventoinha/perfis (opção B, só se a Fase 0 aprovar) |
| `lm_sensors`, `powertop`, `nvtop`, `evtest`, `wev`, `iw`, `dmidecode`, `usbutils`, `pciutils`, `libva-utils`, `alsa-utils`, `v4l-utils` | oficial | diagnóstico |
| `dotnet-sdk` | oficial | build |

Não instalar: `supergfxctl`, DAMX, `cardwire` (só se o RTD3 falhar), qualquer coisa que mexa em NVRAM.

---

## 7. Riscos principais

| Risco | Evidência | Mitigação |
|---|---|---|
| **BIOS trava no F2 após mexer na NVRAM** | ANV15-41 (BIOS V1.51), Aspire A14-52M (2025–26), A315-56 | Atualizar BIOS no Windows antes; 1 entrada só; testar F2 logo após instalar; `docs/recuperacao-bios.md` |
| RTD3 quebrado no 7.3 / não testado no 7.2 | `open-gpu-kernel-modules` #1507 | Travar 7.2.x; validar na Fase 0; workaround unbind/bind da #1507 |
| iGPU 780M travando / s2idle falhando | Ubuntu, Framework, Fedora | `amdgpu.dcdebugmask=0x610` |
| s2idle falha | Irmão ANV16S-41 (Linux falha, Windows ok) | 10 ciclos na Fase 0; se falhar, documentar e testar `mem_sleep` |
| MT7922 sem tráfego/lento pós-suspend | Ubuntu 7.0.0-30, Fedora abr/2026, firmware 20250917-2 | firmware certo; hook de resume recarregando `mt7921e` só se precisar; placa trocável |
| Fonte de 135 W descarrega a bateria em Turbo | Comunidade Acer | Notificação; jogar em Performance |
| Linuwu-Sense não compila no 7.2 / GPU presa em 50 W | ANV16-41 | Linuwu é opcional; `doctor` mede W da GPU em jogo |
| HDMI/USB4 ligadas só na AMD em híbrido | Não documentado | Fase 0; se sim, avaliar MUX discreto na Mesa (com cuidado com o F2) |
| DX12 (vkd3d-proton) mais lento que no Windows; transbordo de VRAM ruim no driver Linux | Fórum NVIDIA até out/2026 | Fora do escopo do código; só documentar |
| Single channel de fábrica | LaptopMedia | 2º pente de 16 GB em ~1 ano |
| Mic interno / combo-jack não detectado | AN16-41, Nitro 5 (ALC287) | Testar; WirePlumber |
| Jogos com anti-cheat de kernel | — | Fora do escopo; Windows no 2º SSD se precisar |
| Omarchy muda APIs do shell/Lua | v4 é recente | Plugin fino; `omarchy plugin validate` |

---

## 8. Referências
Lista completa com links em [`docs/pesquisa-nitro-2026-11.md`](pesquisa-nitro-2026-11.md) (seção 6). As mais usadas:
- LaptopMedia, review + desmontagem do ANV16-42: https://laptopmedia.com/review/acer-nitro-v-16-ai-anv16-42-review-the-gaming-laptop-that-refuses-to-overheat/
- Acer suporte ANV16-42 (BIOS): https://www.acer.com/us-en/support/product-support/Nitro_ANV16-42/downloads
- Comunidade Acer, limite de 135 W: https://community.acer.com/en/discussion/734745/
- `open-gpu-kernel-modules` #1507: https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1507
- Hyprland #12284 (AQ_DRM_DEVICES híbrido): https://github.com/hyprwm/Hyprland/discussions/12284
- 780M `dcdebugmask=0x610`: https://discourse.ubuntu.com/t/random-freezes-on-amd-radeon-780m-dcn-3-14-resolved-by-disabling-psr-panel-replay-amdgpu-dcdebugmask-0x610/92036
- Linuwu-Sense: https://github.com/0x7375646F/Linuwu-Sense · acer-wmi-battery: https://aur.archlinux.org/packages/acer-wmi-battery-dkms
- BIOS Acer F2/NVRAM: https://community.acer.com/en/discussion/727344/
- Omarchy: https://github.com/omacom/omarchy · Hyprland Multi-GPU: https://wiki.hypr.land/Configuring/Advanced-and-Cool/Multi-GPU/
