# Hardware map — ANV16-42-R2JV

**Fonte da verdade** para caminhos sysfs, IDs, nomes de D-Bus e strings DMI. Código só usa o que está aqui (ou detecta em runtime).

Cada valor preenchido leva: o comando que o provou, a data e a versão do kernel/driver. Enquanto estiver `❓`, ninguém usa.

Saída bruta do `scripts/discover.sh`: `docs/hardware-map.generated.md` (não editar à mão).

---

## Sistema
| Item | Valor | Comando | Data / kernel |
|---|---|---|---|
| `product_name` | `Nitro ANV16-42` | `cat /sys/class/dmi/id/product_name` | 24/12/2026, 7.3.10-6-omarchy |
| `product_sku` | `0000000000000000` (não serve pra identificar) | idem | 24/12/2026, 7.3.10-6-omarchy |
| `board_name` | `RX_SKF` | idem | 24/12/2026, 7.3.10-6-omarchy |
| `bios_version` (antes / depois do update) | `V1.08` / não atualizada | idem | 24/12/2026, 7.3.10-6-omarchy |
| Kernel | `7.3.10-6-omarchy` | `uname -r` | |
| Driver NVIDIA | `linux-omarchy-nvidia-open` 7.3.10-6, `nvidia-utils` 620.85.02 | `cat /proc/driver/nvidia/version` | |
| `linux-firmware` | ❓ | `pacman -Q linux-firmware` | |

## BIOS (Fase -1)
| Item | Valor |
|---|---|
| Opção de MUX na BIOS? Nome e valores | ❓ |
| MUX no NitroSense? | Sim: "GPU Operating", Optimus (atual) ou NVIDIA GPU only |
| Modo do SSD | ❓ |
| Secure Boot / Fast Boot | Secure Boot **ligado** desde 24/12/2026, com `lockdown=integrity`: só carrega módulo assinado / Fast Boot ❓ |
| F2 abre após instalar o Omarchy? | ❓ |
| Entradas UEFI após instalar (`efibootmgr`, só leitura) | ❓ |

## PCI / USB
| Dispositivo | BDF | `vendor:device` | Classe | Driver | Comando |
|---|---|---|---|---|---|
| iGPU Radeon 780M | `0000:64:00.0` | `1002:1900` | 0300 | amdgpu | `lspci -Dnnk` |
| dGPU RTX 5050 | `0000:01:00.0` | `10de:2d98` | 0300 | nvidia | |
| Wi-Fi MT7922 | ❓ | ❓ | | mt7921e | |
| Bluetooth | ❓ | ❓ | | btusb | `lsusb` |
| Ethernet | ❓ | ❓ | | ❓ | |
| Áudio (codec) | ❓ | ❓ | | snd_hda_intel | `/proc/asound/card*/codec#*` |
| Webcam | | ❓ | | uvcvideo | `lsusb` |
| Touchpad | | ❓ | | ❓ | `cat /proc/bus/input/devices` |

## Saídas de vídeo (MUX em híbrido)
| Conector físico | Conector DRM | Card / driver | Comando |
|---|---|---|---|
| eDP (tela interna) | `eDP-2` | amdgpu | `for c in /sys/class/drm/card*-*; ...` |
| HDMI 2.1 | `HDMI-A-1` | **nvidia** | |
| USB-C/USB4 (monitor ligado) | `DP-1` | amdgpu | |
| USB-C/USB4 (2ª, se existir) | ❓ | ❓ | |

## Perfis de energia
| Item | Valor |
|---|---|
| `platform_profile_choices` com `acer_wmi` padrão | `low-power balanced performance`, vindos do `amd-pmf`, não do `acer_wmi` |
| idem com `predator_v4=1` | `low-power quiet balanced balanced-performance performance`, vindos do `acer_wmi` (24/12/2026) |
| idem com Linuwu-Sense | ❓ |
| Perfis expostos pelo PPD (`powerprofilesctl list`) | `power-saver`, `balanced`, `performance` |
| Turbo alcançável? Por qual caminho? | Com `predator_v4=1`, pelo código do `acer_wmi`: `performance` = Turbo (LED rosa, visto pelo Rocha), `balanced-performance` = Performance, `quiet` = Quiet, `low-power` = Eco (LED verde, visto pelo Rocha). O PPD só alcança Eco, Balanced e Turbo |
| Tecla NitroSense: evento / o que faz por padrão | Não é tecla de teclado: o dispositivo Acer I2C HID `1025:174B` manda o relatório `04 81 ff` no hidraw (24/12/2026). `integrations/keys` abre o painel com ela |
| Botão de modo | Mesmo dispositivo, relatório `04 85 ff` (24/12/2026, confirmado com toques reais); `integrations/keys` troca o modo com ele |

## Bateria / fonte
| Item | Valor |
|---|---|
| Nome da bateria (`BAT0`/`BAT1`) | `BAT1` (fonte: `ACAD`) |
| Atributo de limite de carga (módulo e caminho) | `acer_wmi_battery`, já no kernel e assinado. O modelo não está na lista dele; com `force=1` ele oferece `charge_types` (Standard ou Long Life) na `BAT1`. Testado em 26/12/2026: para em 80% e volta a carregar (decisão 17) |
| Valores aceitos | ❓ |
| Persiste após reboot? | ❓ |
| Descarrega na tomada em Turbo + jogo? W puxados | ❓ |
| Carrega por USB-C PD? Com quantos W? | ❓ |

## Sensores / ventoinhas
| Item | hwmon `name` | Atributo | Comando |
|---|---|---|---|
| Temp CPU | `k10temp` | `temp1_input` | `sensors -j` |
| Temp iGPU | `amdgpu` | `temp1_input` | |
| Temp SSD | `nvme` | `temp1_input` | |
| RPM ventoinha CPU | 2803 a 2970 rpm em Balanced; só com `acer_wmi predator_v4=1` | hwmon `acer`, `fan1_input` | |
| RPM ventoinha GPU | 2884 a 3061 rpm, idem | hwmon `acer`, `fan2_input` | |
| Controle de ventoinha (Linuwu) | ❓ | ❓ | |

## NVIDIA RTD3
| Teste | Resultado |
|---|---|
| Idle sem monitor: `Runtime D3 status` / `Video Memory` | ❓ |
| `power/control` / `runtime_status` | ❓ |
| Após suspend/resume | ❓ |
| Com monitor na porta da NVIDIA / após desplugar | ❓ |
| Limite de potência em jogo (`nvidia-smi -q -d POWER`) | ❓ |
| Desligar carregador com dGPU acordada | ❓ |
| Tempo de desligamento | ❓ |

## Hyprland
| Teste | Resultado |
|---|---|
| Código com `AQ_DRM_DEVICES` só AMD | ❓ |
| Mesa `amd:nvidia` (cursor, 180 Hz, jogo) | ❓ |
| Mesa `nvidia:amd` (cursor, 180 Hz, jogo) | ❓ |
| Caminho real do arquivo de env no Omarchy 4.5 | ❓ |
| `desc:` do monitor de jogo e do 2º monitor | ❓ |

## Suspensão / Wi-Fi / periféricos
| Teste | Resultado |
|---|---|
| `mem_sleep` | ❓ |
| 10 ciclos de suspend (tela, Wi-Fi, BT) | ❓ |
| Drenagem 8 h suspenso / 8 h desligado | ❓ |
| Consumo idle no Código (W) | ❓ |
| Alto-falantes / mic interno / combo-jack / câmera / touchpad | ❓ |
| Teclas Fn (brilho, F11/F12, mic, touchpad) | ❓ |
| RAM (`dmidecode`): pentes, tamanho, part number | ❓ |
| Temperaturas com tampa fechada, 30 min de jogo | ❓ |

---

## Perguntas abertas (Fase 0 termina quando todas tiverem resposta)
- [x] Strings DMI exatas
- [x] BDF e IDs das duas GPUs; classe PCI da dGPU
- [x] **HDMI e USB-C em híbrido:** HDMI na NVIDIA, USB-C na AMD
- [ ] MUX: só BIOS? Valores?
- [ ] Quais perfis o firmware aceita; Turbo alcançável sem Linuwu?
- [x] Limite de 80%: `acer_wmi_battery force=1`, `charge_types` (falta ver depois de reiniciar)
- [ ] Linuwu-Sense compila no 7.2.x? Vale a pena?
- [ ] RTD3 funciona no 7.2.x e sobrevive ao suspend?
- [ ] GPU chega a 95 W no Linux?
- [ ] Ordem vencedora do `AQ_DRM_DEVICES` na Mesa
- [ ] s2idle estável com `dcdebugmask=0x610`? MT7922 volta?
- [ ] F2 continua abrindo depois da instalação?
- [ ] Áudio, câmera, touchpad, teclas Fn
- [x] RAM: 2x 8 GB, os dois slots ocupados
- [ ] Consumo idle no Código
