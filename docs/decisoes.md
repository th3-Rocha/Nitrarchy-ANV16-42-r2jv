# Decisões

Formato: uma entrada por decisão, mais nova no topo. Status: `proposta` · `aceita` · `substituída por #N`.
Mudou algo do `docs/plano.md` §3? Nova entrada aqui primeiro.

```
## #N — Título (AAAA-MM-DD) — status
Contexto: por que precisou decidir.
Decisão: o que foi escolhido.
Alternativas: o que ficou de fora e por quê.
Evidência: comando/saída, link, ou "a validar na Fase 0".
```

---

## #10 — Painel antes do daemon (2026-12-24) — proposta
Contexto: o Rocha quer ver o painel já, e o layout segue o NitroSense. O `dotnet-sdk` ainda não está instalado.
Decisão: o painel em QML lê o `nitro-status.py`, só leitura, no mesmo formato do futuro `nitroctl status --json`. O leitor roda só com o painel aberto. Quando o `nitrod` existir, troca só a fonte dos dados.
O logo 3D é desenhado com Qt Quick puro, sem instalar o Qt Quick 3D, e a forma fica em `logo.json`.
Medido: de 16 a 20% de um núcleo (de 16) na Home, 4% nas outras abas, zero com o painel fechado.

## #9 — Só módulos do próprio kernel (2026-12-24) — proposta
Contexto: Secure Boot ligado com `lockdown=integrity` barra módulo sem assinatura (Linuwu-Sense, `acer-wmi-battery-dkms`).
Decisão: usar o `acer_wmi` e o `acer_wmi_battery` que já vêm assinados no kernel do Omarchy, com `predator_v4=1` e `force=1`. Substitui a #5 e a parte de Secure Boot desligado da #7.
Evidência: `modinfo` mostra os dois assinados e com esses parâmetros. Efeito no ANV16-42 a validar.

## #8 — Turbo fora do uso diário (2026-11-27) — aceita
Contexto: a placa é travada em 135 W e picos de Turbo + jogo puxam 150–180 W, descarregando a bateria na tomada.
Decisão: jogar em `performance`. Turbo existe no `nitroctl` mas o widget avisa quando a bateria cai na tomada.
Evidência: comunidade Acer (ANV16-42); teste do ANV16S-71 (Performance 2–3 FPS abaixo do Turbo).

## #7 — Nunca tocar na NVRAM UEFI (2026-11-27) — aceita
Contexto: BIOS Acer trava no F2 após mudanças na NVRAM (ANV15-41, A14-52M, A315-56).
Decisão: nenhum script cria/apaga/reordena entradas de boot; Secure Boot desligado; uma entrada só (a do instalador do Omarchy).
Alternativas: `sbctl` com Secure Boot: descartado no MVP.

## #6 — Kernel 7.2.x travado (2026-11-27) — aceita
Contexto: RTD3 fica `Not supported` no 7.3 (#1507).
Decisão: ficar no 7.2.x até `nvidia-open` com patch #1512 e teste local.

## #5 — Limite de carga: `acer-wmi-battery` antes de Linuwu-Sense (2026-11-27) — proposta
Contexto: Linuwu-Sense substitui o `acer_wmi`, não tem build confirmado no 7.2 e travou a GPU em 50 W no ANV16-41.
Decisão: MVP usa `acer_wmi` (perfil) + `acer-wmi-battery` (80%). Linuwu só se a Fase 0 mostrar que compila, não limita a GPU e traz algo indispensável (ventoinha máx).
Evidência: a validar na Fase 0.

## #4 — Dono do perfil: power-profiles-daemon (2026-11-27) — proposta
Contexto: o menu/OSD do Omarchy usa o PPD.
Decisão: PPD escreve `platform_profile`; `nitrod` fala com o PPD por D-Bus. Turbo, se for perfil extra, é escrito pelo `nitrod` direto (decidir na Fase 0).

## #3 — MUX sempre em híbrido (2026-11-27) — proposta
Contexto: jogo só em monitor externo; trocar MUX pela BIOS esbarra no bug do F2.
Decisão: híbrido sempre. Se as saídas externas estiverem todas na AMD, reabrir esta decisão.
Evidência: a validar na Fase 0 (mapa de conectores).

## #2 — dGPU desligada por RTD3, sem supergfxctl/cardwire (2026-11-27) — aceita
Contexto: supergfxctl descontinuado; cardwire em desenvolvimento e sem teste em Acer.
Decisão: `NVreg_DynamicPowerManagement=0x02` + `power/control=auto`; Código não abre a NVIDIA no Hyprland.

## #1 — Sem daemon root (2026-11-27) — aceita
Contexto: no Tufarchy o `asusd` fazia a escrita privilegiada; no Acer não existe daemon equivalente.
Decisão: `nitrod` como serviço de usuário; atributos sysfs necessários recebem grupo `nitro` + `0664` via regra udev instalada pelo `install.sh`.
Alternativas: daemon root com socket (mais superfície de ataque); polkit + helper (mais peças).

## 11. Uma regra udev libera só o arquivo do perfil de energia

O Performance da Acer (`balanced-performance`) não existe no `power-profiles-daemon`, que conta ele como "balanced". Por isso o painel escreve esse perfil direto em `/sys/firmware/acpi/platform_profile`. A regra `integrations/power/61-nitrarchy-power.rules` dá escrita só nesse arquivo, só pro grupo `wheel`.

Limite conhecido: o menu de bateria mostra "Power-saver" no Quiet e "Balanced" no Performance. A cópia dele (`integrations/omarchy-power`) sai do Performance ao clicar em Balanced; a lista do menu principal do Omarchy não sai.

Em 2026-12-24 o Rocha preferiu ficar sem o Performance. A regra ficou opcional e não está instalada; sem ela, o painel esconde esse botão.

Em 2026-12-25 o Rocha voltou atrás e quer o painel completo como o NitroSense: na tomada, Quiet, Balanced, Performance e Turbo; na bateria, Eco e Balanced. A regra serve pro Quiet também. O botão físico pula o Performance. O Turbo segue o NitroSense: tomada e mais de 40% de bateria.

Em 2026-12-26 o Rocha decidiu: saiu da tomada, vai sozinho pro Eco, de qualquer modo. Balanced na bateria continua podendo ser escolhido na mão. Voltou pra tomada, volta o último modo usado nela. Quem cuida é o serviço `nitrarchy-keys`, mesmo com o painel fechado.

## 12. Driver das ventoinhas fixo por `modprobe.d`

O reinício de 2026-12-24 pela entrada padrão (`linux-omarchy-bee9f1d354a2`) funcionou e confirmou que `predator_v4=1` não persiste sozinho. A opção fica em `/etc/modprobe.d/nitrarchy-acer.conf` (cópia de `integrations/power/nitrarchy-acer.conf`), sem refazer a imagem de boot.

## 13. Modo foco desliga os monitores por uma flag do Omarchy (2026-12-24)

O ícone Game Focus (`integrations/omarchy-focus`, plugin `rocha.focus`) deixa ligado só o monitor onde foi clicado. Ele grava `nitrarchy-focus.lua` na pasta de toggles do Hyprland, então aguenta recarga de configuração e abrir a tampa. A flag vale só pra sessão que a criou: depois de reiniciar, tudo volta ligado. Se o monitor que ficou ligado sumir, os outros voltam sozinhos. Instalar: `scripts/install-focus.sh`.

Testado num Hyprland aninhado com monitores virtuais; falta o teste nos monitores reais.

## 14. Ventoinhas pelo driver da Acer, com volta pro Auto (2026-12-26)

O `acer_wmi` do kernel 7.3 já sabe controlar as ventoinhas, mas só libera isso em poucos modelos. `force_caps=0x1c26` em `/etc/modprobe.d/nitrarchy-acer.conf` repete os recursos que ele já achava neste notebook e soma o controle das ventoinhas (`0x1000`). A regra `integrations/power/61-nitrarchy-fans.rules` dá escrita só em `pwm1`, `pwm2` e nos dois `_enable`, só pro grupo `wheel`.

O painel tem Auto, Max e Custom, como o NitroSense. No Custom cada ventoinha vai de 10% a 100% ou fica no Auto. O `nitrarchy-keys` volta tudo pro Auto se algo passar de 90 °C com a ventoinha abaixo de 100%, e também ao sair da tomada. Reiniciar volta pro Auto.

0 RPM é leitura real: em repouso elas param e ligam sozinhas com carga (medido em 2026-12-26). Escrita testada no mesmo dia: Max 7500 RPM nas duas (igual ao NitroSense); Custom 50% 5000/5263, 30% 3947, 10% 2702/2884 (CPU/GPU). Trocar de modo não mexe na velocidade fixa.

## 15. Visual do painel refeito perto do NitroSense, com arte própria (2026-12-26)

O Rocha pediu o painel mais parecido com o do Windows e um efeito do N em cada modo. Nada da Acer entra no repositório: o fundo é um render próprio (`art/background.py`, Blender), e molduras, medidores, ícones e efeitos são desenhados em QML.

Efeitos (`ModeEffect.qml`): folhas caindo no Eco, neve no Quiet, brasas no Balanced, fogo e faíscas no Performance, raios no Turbo. O N também muda o jeito de girar. Tudo para quando a Home não está na tela.

Os medidores da aba Scenario mostram a temperatura no arco, como no NitroSense; o uso fica em número ao lado.

Fonte: o painel vem com a Saira (OFL, licença em `font-LICENSE.txt`). Se existirem `font.local.otf` e `font-bold.local.otf` na pasta do plugin, elas valem no lugar; é ali que fica a fonte original do NitroSense, só no notebook do Rocha e fora do git.

As animações usam um relógio só. Com um timer por peça, a Home gastou 43% de um núcleo numa medição no Balanced; com um relógio, 23% no Turbo. Monitoring fica em 3%.

Os cinco efeitos são shaders: `leaves`, `snow`, `embers`, `fire` e `lightning` (`.frag`). Fogo e neve partem de exemplos MIT e CC0 citados no topo de cada arquivo; os outros são nossos. O `.qsb` já vai pronto no repositório; só quem mexer no shader precisa do `qt6-shadertools` e do `scripts/build-shaders.sh`.

## 16. Ferramentas menores do NitroSense

`nitro-tools.py` cuida do Bluelight Shield, da tela em 60 Hz na bateria, do Checkup, do Quick Cleanup e do Live Update. Não usa root e guarda as escolhas em `~/.config/nitrarchy/settings.json`.

- **Quick Cleanup** só conhece a lista fixa `CACHES`: pastas que os programas recriam sozinhos. Não segue links, pula o programa que estiver aberto e só apaga depois da confirmação no painel. Lixeira, shaders e arquivos da pessoa ficam de fora.
- **60 Hz na bateria** muda só a tela do notebook, sem gravar na configuração de monitores do Omarchy. Vem desligado.
- **Bluelight Shield** usa o `hyprsunset`, o mesmo do Omarchy, com intensidade de 5500 K a 2500 K.
- **Live Update** conta as atualizações com `checkupdates`; o botão Update abre o `omarchy-update` num terminal.
- **Turbo On/Off** no botão de modo volta para o modo que estava antes. Na bateria ele não faz nada, porque o Turbo não é aceito.
- **Perfis** guardam modo e ventoinhas. O nome aparece quando o notebook está exatamente naquele estado.

## 17. Bateria, USB desligado e teclado

| Item | Como | Testado no notebook |
|---|---|---|
| Limite de 80% | Driver `acer_wmi_battery` do próprio kernel com `force=1` (`integrations/power/nitrarchy-battery.conf`), usado pelo `omarchy battery limit` | Sim, em 26/12/2026: ligado, a carga para em 80%; desligado, volta a carregar (3,4 A) |
| Calibração | Ciclo guiado: 100%, uso até 10%, 100%, e o limite volta. Não usa o modo de calibração da Acer, que o kernel não oferece. O serviço `nitrarchy-keys` avisa cada passo | Não, e o Rocha decidiu não testar |
| Sticky keys | Opção XKB própria, em `~/.config/xkb` só enquanto está ligada. O mapa é compilado antes de aplicar | Sim, pelo Rocha em 26/12/2026 |
| USB com o notebook desligado | `integrations/extras-driver` | Não: o Secure Boot bloqueia o driver |
| Luz do teclado em 30 s | `integrations/extras-driver` | Driver não: o Secure Boot bloqueia. O ajuste feito no NitroSense do Windows continua valendo no Omarchy (visto pelo Rocha em 26/12/2026) |

Logo depois de carregar o driver com `force=1` e reiniciar o `upower`, o limite apareceu desligado, embora a bateria estivesse parada em 80% antes. Então é preciso ligar uma vez em Personal Settings, no painel, ou com `omarchy battery limit on`.

Sem o driver extra, os dois últimos aparecem apagados no painel e dizem para mudar no NitroSense do Windows. Que o USB também continua valendo é o esperado, mas ainda não foi visto. O Secure Boot fica como está.

## 18. O N do Rocha vai no repositório (2026-12-26)

O N do Rocha segue o emblema Nitro da Acer e ficava só no notebook dele. Em 2026-12-26 ele decidiu usar esse N também na versão pública, porque o painel só funciona em hardware da Acer, e tirar se a Acer pedir. O README avisa que é um projeto de fã, não oficial. A fonte e os prints do NitroSense continuam fora. Isto muda a parte do N na #15.

## 19. Licença MIT (2026-12-26)

O Rocha escolheu a MIT, em nome de "Rocha (th3-Rocha)". Mantêm a licença própria: o driver extra (GPL-2.0-or-later, vem do Linuwu-Sense), a fonte Saira (OFL), a mudança no menu de bateria do Omarchy (MIT do DHH) e trechos do efeito de fogo (MIT de Tsar333 e Inigo Quilez, em `fire-LICENSE.txt`). A licença não dá direito sobre as marcas da Acer.
