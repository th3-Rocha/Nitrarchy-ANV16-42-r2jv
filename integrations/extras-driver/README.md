# nitrarchy_extras (não testado no hardware)

Driver pequeno, GPL-2.0-or-later, para dois ajustes que o kernel não oferece no ANV16-42:

- `usb_charging`: carregar aparelhos pela USB com o notebook desligado, até a bateria cair para 10, 20 ou 30%. `0` desliga.
- `keyboard_light_timeout`: apagar a luz do teclado após 30 segundos.

**Estado:** compila no kernel 7.3.10-6-omarchy, mas nunca foi carregado. Os valores vêm do [Linuwu-Sense](https://github.com/0x7375646F/Linuwu-Sense), onde funcionam em outros modelos. Se a BIOS responder um valor desconhecido, o driver não escreve nada.

**Secure Boot:** com ele ligado, o kernel só aceita drivers assinados junto com ele, então este não carrega. Não desligue o Secure Boot nem mexa nas chaves só por causa destes dois ajustes: eles também existem no NitroSense do Windows.

Quem já usa o notebook sem Secure Boot pode testar até reiniciar:

```bash
make
sudo install -m 644 62-nitrarchy-extras.rules /etc/udev/rules.d/ && sudo udevadm control --reload
sudo insmod nitrarchy_extras.ko
grep . /sys/bus/wmi/drivers/nitrarchy-extras/*/{usb_charging,keyboard_light_timeout}
```

Se os dois valores aparecerem, os botões do painel ficam ativos.
