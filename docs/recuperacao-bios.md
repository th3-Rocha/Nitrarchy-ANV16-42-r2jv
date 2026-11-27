# BIOS Acer travando no F2 — prevenção e recuperação

Sintoma: ao apertar F2 o notebook congela no logo da Acer. F12 (menu de boot) e o sistema continuam funcionando.
Causa provável: entradas UEFI Linux criadas/alteradas na NVRAM (`efibootmgr`, `sbctl`, instaladores de bootloader).
Visto em: Nitro V 15 ANV15-41 (BIOS V1.51), Aspire A14-52M (BIOS 1.32, nov/2025, CachyOS + Limine), Aspire A315-56. **Sem relato direto no ANV16-42**, mas é o mesmo fabricante de firmware.

## Prevenção
1. Atualizar a BIOS pelo Windows **antes** de instalar o Linux (não elimina o risco).
2. Desligar Fast Boot e Secure Boot. Não ativar Secure Boot com `sbctl` no MVP.
3. Deixar o instalador do Omarchy criar **uma** entrada. Não rodar `efibootmgr` com argumentos de escrita, nem reinstalar bootloader "pra testar".
4. Antes de entrar na BIOS: tirar pendrives, cartões e monitores externos.
5. Logo após instalar: reiniciar e testar F2. Anotar em `docs/hardware-map.md`.

## Recuperação (do mais leve ao mais pesado)
1. Desligar tudo que estiver em USB/HDMI/USB-C e tentar F2 de novo, inclusive com o carregador desligado.
2. Pelo Linux, listar e apagar só a entrada problemática (anotar antes o número da entrada do Omarchy e do Windows):
   ```bash
   efibootmgr            # só listar
   sudo efibootmgr -B -b XXXX   # apagar a entrada XXXX — passo manual, nunca em script
   ```
   Reiniciar e testar F2. Depois disso o boot do Linux pode precisar ser recriado: **parar e decidir com calma** (ver abaixo).
3. Pelo Windows (se ainda houver): montar a ESP e renomear o `.efi` do carregador Linux para `.bak`, forçando o firmware a descartar a entrada no próximo boot:
   ```bat
   mountvol S: /S
   rem renomear o .efi do Limine/Linux em S:\EFI\... para .bak
   ```
   Reiniciar, testar F2, depois desfazer o rename.
4. Se nada resolver: suporte Acer.

## Depois de recuperar
- Registrar no `docs/hardware-map.md` (versão da BIOS, o que causou, o que resolveu).
- Se for preciso recriar a entrada de boot, fazer **uma vez**, à mão, e testar F2 imediatamente.

Fontes: ver `docs/pesquisa-nitro-2026-11.md`, seção "Bloqueio da BIOS Acer".
