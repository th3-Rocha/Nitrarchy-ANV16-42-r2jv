# Prompt usado na pesquisa (nov/2026)

Gerou `pesquisa-nitro-2026-11.md`. Reaproveitar quando sair kernel/driver/Omarchy novo, trocando a data de referência.

```
Research everything about the Acer Nitro V 16 AI ANV16-42-R2JV laptop (sold in Italy by Unieuro, Italian keyboard, Windows 11 Home) on two fronts: (A) Linux compatibility, specifically Omarchy 4.5 (Arch Linux, linux-omarchy 7.2.x kernel with BORE, Hyprland ≥ 0.55 on Wayland, Quickshell shell, nvidia-open driver), and (B) real-world gaming and general performance, on both Windows and Linux. Reference date: November 2026. Prioritize 2025–2026 information. Always separate what is confirmed on the ANV16-42 from what comes from sibling models (ANV16-41, ANV15-41, ANV15-51, AN16-41, Nitro V 16S, Nitro V 16 AI with RTX 5060/5070), and label that difference.

Expected hardware (confirm or correct every item, including this SKU's NH.xxxxx.xxx part number):
- CPU AMD Ryzen 7 260 (Hawk Point / Zen 4, 8c/16t), 1st-gen XDNA NPU ~16 TOPS
- iGPU Radeon 780M (RDNA3)
- dGPU NVIDIA RTX 5050 Laptop 8GB GDDR7 (Blackwell), ~95W (80W + 15W Dynamic Boost)
- MUX switch (confirm it exists and whether it is BIOS-only or also in NitroSense)
- 16" WUXGA 1920x1200 180Hz IPS display
- 16GB DDR5-5600 (1x16GB or 2x8GB?), 2 SO-DIMM slots, maximum supported
- 1TB NVMe PCIe 4.0 SSD + 2nd M.2 slot (free? 2280?)
- Wi-Fi 6E MediaTek RZ616 / MT7922 + Bluetooth
- Ports: USB4 (or USB-C), HDMI 2.1, USB-A, RJ45, 3.5mm combo jack; USB-C charging (up to how many W?)
- 76Wh battery, 135W power adapter
- Backlit keyboard (color? zones?), NitroSense key, Copilot key, numpad
- Webcam, microphones, speakers, touchpad

PART A — Linux / Omarchy

For EACH component: exact chip (PCI/USB ID if found), kernel module, status on kernels 6.18–7.2 (✅ works / ⚠️ works with tweaks / ❌ doesn't work / ❓ no information), required tweak, known bugs, and source.

Specific questions:
- NitroSense control on Linux: does the in-kernel acer-wmi have a quirk for the ANV16-42? Current state (Nov 2026) of acer-wmi-linuwu, Linuwu-Sense, DAMX/Div-Acer-Manager-Max and acer-wmi-battery: what works on this model (platform_profile and which profiles the firmware actually accepts, fan RPM readings, fan_speed / max fan, 80% charge limit, NitroSense key, keyboard backlight)? Do they build on kernel 7.2? Do they conflict with power-profiles-daemon?
- MUX: is there a Linux interface or is it BIOS-only? With the MUX off, are HDMI and USB4/USB-C wired to the Radeon 780M or to the RTX 5050?
- RTX 5050 Laptop + Radeon 780M on Linux: is nvidia-open mandatory, minimum driver version, does RTD3/D3cold work on AMD + NVIDIA on kernel 7.2 (NVreg_DynamicPowerManagement=0x02)? RTD3 regression on kernel 7.3? Does nvidia-powerd/Dynamic Boost reach 95W? supergfxctl is deprecated: does its successor (cardwire) work on Acer? Hyprland multi-GPU (AQ_DRM_DEVICES, NVIDIA as primary renderer for external monitors), HDMI hotplug (driver 610 regression on AMD+NVIDIA PRIME).
- Radeon 780M: PSR/Panel Replay bugs (flicker, frozen screen after s2idle), amdgpu.dcdebugmask parameter, VA-API.
- Acer BIOS freezing (F2 / Boot tab / Save & Exit) after installing Linux because of the EFI boot entry: does it still happen on the ANV16-42? Current workaround? Update the BIOS from Windows first?
- MT7922 Wi-Fi/BT: does it fail to come back after suspend? Current status.
- Audio: codec, internal mic and combo-jack mic (sibling models have reports of undetected mics), speakers.
- Suspend (s2idle), battery drain while suspended and while powered off, lid closed with an external monitor.
- Idle power draw and battery life on Linux using only the 780M (dGPU off or in D3cold), compared with Windows.
- User reports running Arch, CachyOS, Fedora, Bazzite, Ubuntu or Omarchy on this model or close siblings.

PART B — Performance and use cases

1. Gaming FPS at 1080p/1200p, stating the preset, whether DLSS/frame generation was used, and whether it was Windows or Linux (Proton version): Cyberpunk 2077, Deadlock, Counter-Strike 2, Baldur's Gate 3, Elden Ring / Nightreign, Red Dead Redemption 2, GTA V Enhanced, Marvel Rivals, Black Myth: Wukong, Forza Horizon 5, Hogwarts Legacy, Minecraft (Java with shaders), and any major 2025–2026 game tested on this laptop or another one with an RTX 5050 Laptop at ~95W. Include reviews (Notebookcheck, LaptopMedia, Jarrod'sTech, Hardware Canucks, PC Gamer, etc.) and compare against RTX 4060 Laptop, RTX 5060 Laptop and PS5.
2. FPS loss or gain on Linux vs Windows with RTX 50 (vkd3d-proton/DX12 on NVIDIA, DXVK), and which of these games do NOT run on Linux due to anti-cheat (e.g. Valorant, Fortnite, Apex, GTA Online, Battlefield 6).
3. 8GB VRAM limit: which current games already force lower textures at 1080p? What is expected for GTA VI on PC.
4. FPS difference between NitroSense modes (Silent/Balanced/Performance/Turbo), and whether the battery drains while plugged in during heavy gaming with the 135W adapter.
5. Temperatures, noise and throttling in long sessions; with the lid closed using only an external monitor.
6. Gain from going 16GB single channel to 32GB dual channel (if it ships as 1x16GB) in games with this CPU/GPU.
7. Other uses: software development (.NET/C#, Unity, React Native / Android Studio with emulator), local AI (which LLMs fit in 8GB VRAM and tokens/s; Stable Diffusion/Flux), emulation (Switch via Ryujinx/forks, PS3 via RPCS3, PS2, Wii U) with FPS if available, video editing/streaming (NVENC on Linux), and whether the XDNA 1 NPU has any real use on Linux.

Answer format:
1. Linux compatibility table: component | chip | module | status | tweak | source.
2. Concrete Arch/Omarchy tweaks in code blocks (packages, DKMS, /etc/modprobe.d, udev, kernel parameters, BIOS settings).
3. FPS table: game | resolution/preset | DLSS/FG | Windows FPS | Linux FPS | source.
4. List of risks and of tests to run on the real laptop.
5. One-page summary: what works well, what needs tweaking, and what doesn't work.
6. Sources with a link for every claim. Do not invent sysfs paths, IDs or FPS numbers: if you can't find something, say so.
```
