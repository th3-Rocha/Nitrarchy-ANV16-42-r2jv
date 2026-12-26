# CLAUDE.md — instruções para o Claude Code

Você está trabalhando no **Nitrarchy**: daemon + CLI + plugin do Omarchy para o **Acer Nitro V 16 AI ANV16-42-R2JV** (Ryzen 7 260 + Radeon 780M + RTX 5050 Laptop 95 W + MUX) no **Omarchy 4.5** (Arch, `linux-omarchy` 7.2.x, Hyprland ≥ 0.55 com config em Lua, shell Quickshell).

O dono do projeto é desenvolvedor (.NET/C#, React Native, Unity). Comunicação curta, sem perguntas de esclarecimento quando o requisito já está escrito aqui. Se o código existente estiver fundamentalmente errado, reescreva em vez de remendar.

## Antes de qualquer tarefa
1. Ler `TASKS.md` e pegar **a primeira tarefa `[ ]` da fase atual**. Não pular fase.
2. Ler `docs/hardware-map.md`. Se a tarefa precisa de um caminho sysfs, ID PCI, nome de D-Bus ou string DMI que **não está lá**, pare: a tarefa vira "descobrir isso" (Fase 0), não "chutar".
3. Ler a seção relevante do `docs/plano.md` (modos em §2, decisões em §3, arquitetura em §4).
4. Conferir `docs/decisoes.md` antes de mudar qualquer coisa listada no plano §3.

## Depois de cada tarefa
- Marcar `[x]` no `TASKS.md` com uma linha do que foi feito (e o commit, se houver).
- Se descobriu fato de hardware: atualizar `docs/hardware-map.md` (com a saída do comando que provou).
- Se tomou ou mudou decisão: nova entrada em `docs/decisoes.md` (formato ADR curto).
- Se um ⚠️/❓ do plano virou ✅ ou ❌: atualizar a tabela do plano §1.

## Regras invioláveis
- **NVRAM/UEFI:** nunca rodar nem gerar script com `efibootmgr -c/-B/-o`, `sbctl enroll-keys`, `bootctl install`, `grub-install` ou qualquer coisa que crie/altere entradas de boot. A BIOS da Acer trava no F2 quando a NVRAM muda (ver `docs/recuperacao-bios.md`). Parâmetros de kernel vão pelo mecanismo do Omarchy (Limine), nunca pela NVRAM.
- **Pacotes:** `omarchy pkg add` / `omarchy update`. **Nunca** `pacman -Syu`.
- **Kernel:** não sugerir nem automatizar upgrade pra 7.3.x (RTD3 quebrado, #1507).
- **dGPU:** nunca chamar `nvidia-smi`/NVML se `/sys/bus/pci/devices/<bdf>/power/runtime_status` for `suspended`. Consultar acorda a GPU (~2 s, ~10 W).
- **Sem root em runtime.** `nitrod` é `systemd --user`. Escrita privilegiada só pelo `install.sh` (uma vez) e por permissões de grupo `nitro` aplicadas via udev. Nada de setuid, `sudo` dentro do daemon, polkit genérico.
- **Sem EC/raw WMI:** nada de `ec_sys`, `acpi_call`, `/sys/kernel/debug`, `/dev/port`.
- **Nunca inventar caminho/ID.** Detectar em runtime ou ler do `hardware-map.md`. Exemplo: a classe PCI da dGPU (0x0300 ou 0x0302), o BDF das GPUs e o caminho do limite de carga do `acer-wmi-battery` são todos ❓ até a Fase 0.
- **Toda escrita em hardware:** validar valor → escrever → **ler de volta** → logar. Erro de firmware (EINVAL, ENODEV, EIO) = "firmware recusou", resposta clara ao usuário, sem crash.
- **Um dono por recurso.** `platform_profile`: só o PPD (ou só o `nitrod`, se a Fase 0 decidir assim). Nunca PPD + Linuwu/DAMX escrevendo ao mesmo tempo.
- **Não instalar** `supergfxctl`, DAMX, `cardwire` (salvo decisão registrada), `tlp`, `auto-cpufreq`, `tuned`.
- **Arquivos do usuário** (`~/.config/uwsm/env-hyprland`, `hyprland.lua`, `omarchy-menu.jsonc`): sempre **mesclar**, nunca sobrescrever; backup `.nitro.bak` antes da primeira edição.
- **Omarchy 3 morreu:** ignorar Waybar, Walker, Mako, hyprlang, iwd, `basecamp/omarchy`.
- **ASUS morreu:** ignorar `asusd`, `asusctl`, `asus-armoury`, `tufctl`, qualquer resto do Tufarchy.

## Convenções de código
- C# / .NET (versão do `dotnet-sdk` do Arch), **Native AOT**, zero warnings de trimming. `Nullable` habilitado, `TreatWarningsAsErrors`.
- Solution `Nitrarchy.sln`; projetos `Nitro.Core`, `Nitro.Daemon`, `Nitro.Cli`, `Nitro.Core.Tests`.
- Sem dependências pesadas. Permitidas: `Tmds.DBus.Protocol`, `System.CommandLine` (se compilar AOT), xUnit nos testes. Nada de DI container, nada de reflection-based JSON: usar `System.Text.Json` com source generators.
- Acesso a sysfs/proc **sempre** por uma abstração (`ISysfs` com raiz configurável) pra testar com árvore falsa em diretório temporário.
- Código, identificadores, logs e comentários em **inglês**. Docs (`*.md`) em **português**, menos `README.md` e `PORTING.md`, que são pra outras pessoas e ficam em **inglês**.
- Shell scripts: `bash`, `set -euo pipefail`, `shellcheck` limpo. `discover.sh` é **só leitura** (pode usar `sudo` pra ler `dmidecode`, nada de escrita).
- QML: o plugin não faz nada privilegiado; só fala com o socket ou chama `nitroctl`.
- Commits pequenos, mensagem em inglês no imperativo, uma tarefa do `TASKS.md` por commit.

## `nitroctl doctor` deve checar (cada item: OK / AVISO / ERRO + como corrigir)
- DMI é ANV16-42 (strings exatas do `hardware-map.md`)
- Kernel na série 7.2.x (AVISO se ≥ 7.3)
- `amdgpu.dcdebugmask=0x610` e `nvidia_drm.modeset=1` em `/proc/cmdline`
- `nvidia-open` carregado + versão; `NVreg_DynamicPowerManagement=0x02` ativo (`/proc/driver/nvidia/params`)
- `power/control=auto` na dGPU; RTD3 `Enabled (fine-grained)` em `/proc/driver/nvidia/gpus/*/power`
- `nvidia-powerd` ativo; se dGPU acordada e em carga, limite de potência ≈ 95 W (AVISO se ≤ 60 W)
- `linux-firmware` ≠ 20250917-2
- PPD ativo e nenhum concorrente (`tlp`, `tuned`, `auto-cpufreq`, DAMX, `supergfxd`, `cardwired`)
- módulo em uso: `acer_wmi` ou `linuwu_sense` (nunca os dois); `acer-wmi-battery` se configurado
- symlinks `/dev/dri/amd-igpu` e `/dev/dri/nvidia-dgpu` existem e apontam pro driver certo
- `AQ_DRM_DEVICES` coerente com o modo salvo
- limite de carga = config
- monitor de jogo (`desc:` da config) num conector da NVIDIA
- RAM single/dual channel (`dmidecode`, via cache gerado no install)
- quantidade de entradas de boot UEFI (`efibootmgr` **só leitura**, sem argumentos): AVISO se > 2

## Quando travar
Se a tarefa depende de teste no notebook real (a maioria da Fase 0 e as validações "Pronto quando"), escreva o código/script, diga exatamente o comando que o El tem que rodar e o que esperar, e deixe a tarefa como `[~]` (aguardando teste) no `TASKS.md`.
