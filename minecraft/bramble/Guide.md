# Bramble
Minecraft Java 26.3 / NeoForge 26.3.0.119 / Java 25

A relaxed Vanilla+ modpack focused on building, decoration, Silent Gear progression, and co-op quality of life. Import `Bramble.mrpack` into a fresh instance and start a new world.

## Shaders

Clients download 8 Iris shaders ordered from lightweight to heavy. Pick one under Video Settings -> Shader Packs (shaders stay off by default):

- [Mellow](https://modrinth.com/shader/BUxf36AP/version/PBhzx8fG) (`3.5.1`): Ultra-lite painterly look for laptops and integrated GPUs
- [MakeUp - Ultra Fast](https://modrinth.com/shader/izsIPI7a/version/lmC9ppNR) (`9.6b`): Fast shadows, reflections, and bloom with lightweight presets
- [Complementary Shaders - Reimagined](https://modrinth.com/shader/HVnmMxH1/version/fokAwHpM) (`r5.10.1`): Vanilla+ lighting and boxy clouds with Distant Horizons support
- [Complementary Shaders - Unbound](https://modrinth.com/shader/R6NEzAwj/version/6R8q1g3h) (`r5.10.1`): Realistic water and clouds on the Complementary base
- [Solas Shader](https://modrinth.com/shader/EpQFjzrQ/version/IsqhVpb8) (`3.9`): Warm fantasy skies and colored lighting
- [Photon Shaders](https://modrinth.com/shader/lLqFfGNs/version/BnGklH5y) (`v1.4`): Semi-realistic volumetric clouds, colored light, and Distant Horizons support
- [Bliss Shaders](https://modrinth.com/shader/ZvMtQlho/version/kC2Y8q1P) (`2.1.2`): Atmospheric misty valleys, weather-reactive skies, and Distant Horizons support
- [Noble Shaders](https://modrinth.com/shader/sclYVqbt/version/5g32dX2k) (`1.9.9`): Heavy path-traced lighting and PBR eye candy for strong GPUs

## Rebuild

Run `python3 build.py` from this directory with Python 3.11 or newer. The archive contains the Modrinth download index only. The server installs JEI and MezzConfig so recipe transfer works in multiplayer.

## Server pregeneration

The dedicated server includes Chunky and seeds a one-time Overworld pregeneration task on first boot. Pregeneration runs automatically while nobody is online, pauses whenever a player joins, and resumes across restarts until the configured radius finishes.

## Version list
| Area | Mod | Version | Channel | Install |
|---|---|---|---|---|
| Building | [macaws-roofs](https://modrinth.com/mod/B8jaH3P1/version/BvcpY8hI) | 2.3.2 | release | Both |
| Building | [macaws-windows](https://modrinth.com/mod/C7I0BCni/version/bR0T8isX) | 2.4.3 | release | Both |
| Building | [macaws-furniture](https://modrinth.com/mod/dtWC90iB/version/uozKZar1) | 3.4.2 | release | Both |
| Building | [macaws-bridges](https://modrinth.com/mod/GURcjz8O/version/XYmXzoYz) | 3.1.2 | release | Both |
| Building | [macaws-doors](https://modrinth.com/mod/kNxa8z3e/version/E2VcPSnN) | 1.1.5 | release | Both |
| Building | [macaws-lights-and-lamps](https://modrinth.com/mod/w4an97C2/version/qpLnrKeQ) | 1.1.5 | release | Both |
| Building | [macaws-trapdoors](https://modrinth.com/mod/n2fvCDlM/version/H4y0vycd) | 1.1.5 | release | Both |
| Building | [macaws-fences-and-walls](https://modrinth.com/mod/GmwLse2I/version/FqeBH5BQ) | 1.2.1 | release | Both |
| Building | [macaws-stairs](https://modrinth.com/mod/iP3wH1ha/version/SxwPujmc) | 1.0.2 | release | Both |
| Building | [macaws-paths-and-pavings](https://modrinth.com/mod/VRLhWB91/version/hQ1wZDL5) | 1.1.1 | release | Both |
| Building | [macaws-paintings](https://modrinth.com/mod/okE6QVAY/version/NXlg5qRA) | 1.1.0 | release | Both |
| Building | [stoneworks](https://modrinth.com/mod/FzyTKtVF/version/5olPmMQu) | 26.3.4 | release | Both |
| Building | [rechiseled](https://modrinth.com/mod/B0g2vT6l/version/63RbtVZs) | 1.2.6a-neoforge-mc26.3 | release | Both |
| Building | [cobblefurnies](https://modrinth.com/mod/AXY1OO9m/version/yov2fVOd) | 1.2.1-26.3 | release | Both |
| Building | [diagonal-fences](https://modrinth.com/mod/IKARgflD/version/W0cmNrxC) | 26.3.0 | release | Both |
| Building | [diagonal-windows](https://modrinth.com/mod/oOi0CKes/version/gDyYJAQT) | 26.3.0 | release | Both |
| Building | [diagonal-walls](https://modrinth.com/mod/FQgc8dib/version/CAYmlgJX) | 26.3.0 | release | Both |
| Building | [block-runner](https://modrinth.com/mod/1VSGxqkt/version/e6UcN726) | 26.3.0 | release | Both |
| Building | [kleeslabs](https://modrinth.com/mod/7uh75ruZ/version/5sadeUqR) | 26.3.0.2+neoforge-26.3 | release | Both |
| Building | [visual-workbench](https://modrinth.com/mod/kfqD1JRw/version/tnYzaEz0) | 26.3.0 | release | Both |
| Building | [armor-statues](https://modrinth.com/mod/bbGCtEvb/version/RVyryuxi) | 26.3.0 | release | Both |
| Building | [cycle-paintings](https://modrinth.com/mod/c85whkNB/version/Iwcg00oJ) | 26.3.0-5.0-fabric+forge+neo | release | Both |
| Building | [catenary](https://modrinth.com/mod/zJIYJfn8/version/Dedb9Cbt) | 0.8.0+mod | release | Both |
| Building | [lanterns-bow](https://modrinth.com/mod/V1CFwy2A/version/IV38FC11) | 3.5.1+26.3-neoforge | release | Both |
| Building | [gardeners-dream](https://modrinth.com/mod/cPfmk5E3/version/C6AXp9UR) | 2.6.1+mod | release | Both |
| Building | [camera-mod](https://modrinth.com/mod/oiuNWinn/version/fYABoziv) | neoforge-1.1.11+26.3 | release | Both |
| Building | [effortless-building](https://modrinth.com/mod/DYtfQEYj/version/JblZjSyo) | 4.3 | release | Both |
| Progression | [silent-gear](https://modrinth.com/mod/73mSSnCf/version/Jen2DQWl) | 4.4.4 | release | Both |
| Progression | [silents-gems](https://modrinth.com/mod/Y036wakZ/version/m4qpZccR) | 5.3.0 | release | Both |
| Progression | [curios](https://modrinth.com/mod/vvuO3ImH/version/bSnCUKKF) | 17.0.2+26.3 | release | Both |
| Progression | [endrem](https://modrinth.com/mod/ZJTGwAND/version/Zb62iv1k) | 6.2.2 | release | Both |
| Progression | [better-archeology](https://modrinth.com/mod/zCh7omyG/version/ORCVRudw) | 26.3.x-1.3.9 | release | Both |
| Progression | [crop-and-kettle](https://modrinth.com/mod/hd2YH2vf/version/WZsjBceN) | v1.4+mod | release | Both |
| Progression | [cooking-for-blockheads](https://modrinth.com/mod/vJnhuDde/version/eSmZcLWW) | 26.3.0.4+neoforge-26.3 | release | Both |
| Progression | [farming-for-blockheads](https://modrinth.com/mod/4WJZr8JU/version/qiSkwHHx) | 26.3.0.2+neoforge-26.3 | release | Both |
| Progression | [crate-delight](https://modrinth.com/mod/9rlXSyLg/version/6BSh7ihh) | 26.09.15-26.3-neoforge | release | Both |
| Progression | [storage-delight](https://modrinth.com/mod/LTTvOp5L/version/WWon54zT) | 26.10.05-26.3-neoforge | release | Both |
| Progression | [drink-beer-refill](https://modrinth.com/mod/RZwVw5iA/version/Y7QtdxSI) | 1.4.2+neoforge | release | Both |
| Progression | [aquaculture](https://modrinth.com/mod/Vl1uNAuy/version/h4jCizmw) | 2.11.3 | release | Both |
| Progression | [stardew-fishing](https://modrinth.com/mod/Rw1Ylmn4/version/nMXkBvgo) | 3.8 | release | Both |
| Progression | [better-fishtanks](https://modrinth.com/mod/Aokk3vZE/version/2dc4YmpC) | 1.4.2-NeoForge-26.3 | release | Both |
| Progression | [little-joys](https://modrinth.com/mod/v0j2ftEp/version/wUX3oEEB) | 26.3.0.3+neoforge-26.3 | release | Both |
| Progression | [immersive-melodies](https://modrinth.com/mod/TaSmHw8V/version/g7dwO0c4) | 0.8.6+26.3 | release | Both |
| World | [naturalist](https://modrinth.com/mod/F8BQNPWX/version/UXzcxSCp) | 2.0.7+26.3-neoforge | release | Both |
| World | [ecologics](https://modrinth.com/mod/NCKpPR0Z/version/sZHbQbgI) | 2.7.5-NeoFab | release | Both |
| World | [friends-and-foes-forge](https://modrinth.com/mod/BOCJKD49/version/1tpFzaAi) | neoforge-5.0.7+mc26.3 | release | Both |
| World | [explorify](https://modrinth.com/mod/HSfsxuTo/version/oyrAnNG8) | v1.6.6 | release | Both |
| World | [dungeons-and-taverns](https://modrinth.com/mod/tpehi7ww/version/xIZY0Uqm) | 6.2.0+mod | release | Both |
| World | [geophilic](https://modrinth.com/mod/hl5OLM95/version/5kFV8CEz) | 3.7 | release | Both |
| World | [natures-compass](https://modrinth.com/mod/fPetb5Kh/version/PijZPpB6) | 26.3-3.3.1-neoforge | release | Both |
| Storage & Gathering | [storagedrawers](https://modrinth.com/mod/guitPqEi/version/AOJN7xlI) | 26.3.0.2+neoforge | release | Both |
| Storage & Gathering | [sophisticated-backpacks](https://modrinth.com/mod/TyCTlI4b/version/Hcv9im6q) | 26.3-3.26.29.2294 | release | Both |
| Storage & Gathering | [horseman](https://modrinth.com/mod/qIv5FhAA/version/W9TbRbO8) | 1.7.9 | release | Both |
| Storage & Gathering | [ore-harvester](https://modrinth.com/mod/Xiv4r347/version/X7DDD1LF) | 26.3.0-2.2-fabric+forge+neo | release | Both |
| Storage & Gathering | [tree-harvester](https://modrinth.com/mod/abooMhox/version/GCpaubja) | 26.3.0-11.1-fabric+forge+neo | release | Both |
| QoL | [trading-post](https://modrinth.com/mod/8pcjMDgj/version/unQKBEvp) | 26.3.0 | release | Both |
| QoL | [easy-magic](https://modrinth.com/mod/9hx3AbJM/version/yR6ULA9W) | 26.3.1 | release | Both |
| QoL | [easy-anvils](https://modrinth.com/mod/OZBR5JT5/version/fFfK3Llq) | 26.3.1 | release | Both |
| QoL | [crafting-tweaks](https://modrinth.com/mod/DMu0oBKf/version/jw9LDIXR) | 26.3.0.2+neoforge-26.3 | release | Both |
| QoL | [rightclickharvest](https://modrinth.com/mod/Cnejf5xM/version/HwXYd6F2) | 4.7.2+26.3.x | release | Both |
| QoL | [universal-bone-meal](https://modrinth.com/mod/66VIiT1y/version/uiF1k0NV) | 26.3.1 | release | Both |
| QoL | [double-doors](https://modrinth.com/mod/JrvR9OHr/version/KicqUZ57) | 26.3.0-7.5-fabric+forge+neo | release | Both |
| QoL | [leaves-be-gone](https://modrinth.com/mod/AVq17PqV/version/UgF18r16) | 26.3.0 | release | Both |
| QoL | [cut-through](https://modrinth.com/mod/Dk6su9JN/version/cuq9AanR) | 26.3.0 | release | Client |
| QoL | [carry-on](https://modrinth.com/mod/joEfVgkn/version/mkfNl8LX) | 2.12.2 | release | Both |
| QoL | [bl4cks-sit](https://modrinth.com/mod/VKXzIykF/version/5Ik0bXVa) | v1.5.3 | release | Both |
| QoL | [trashslot](https://modrinth.com/mod/vRYk0bv7/version/DIHm7wk2) | 26.3.0.2+neoforge-26.3 | release | Both |
| QoL | [corpse](https://modrinth.com/mod/WrpuIfhw/version/OkV9zOJe) | neoforge-1.1.22+26.3 | release | Both |
| QoL | [lootr](https://modrinth.com/mod/EltpO5cN/version/PdFGq3vT) | 1.25.42.124 | release | Both |
| QoL | [villager-names-serilum](https://modrinth.com/mod/gqRXDo8B/version/CbGDDrh8) | 26.3.0-9.0-fabric+forge+neo | release | Both |
| QoL | [animal_feeding_trough](https://modrinth.com/mod/bRFWnJ87/version/BLZ45NBU) | 1.2.1+26.3-neoforge | release | Both |
| QoL | [creeper-firework](https://modrinth.com/mod/owUiXPam/version/EXtZjMpn) | 3.0.0 | release | Both |
| QoL | [clumps](https://modrinth.com/mod/Wnxd13zP/version/kV095inH) | 26.3.2 | release | Both |
| QoL | [netherportalfix](https://modrinth.com/mod/nPZr02ET/version/t1lCNm3m) | 26.3.0.1+neoforge-26.3 | release | Both |
| Reference | [jade](https://modrinth.com/mod/nvQzSEkH/version/dVB8U7Td) | 26.3.5+neoforge | release | Both |
| Reference | [jei](https://modrinth.com/mod/u6dRKJwZ/version/Hod891eG) | 31.24.0.132 | release | Both |
| Performance | [lithium](https://modrinth.com/mod/gvQqBUqZ/version/30ONJwHt) | mc26.3-0.26.6-neoforge | release | Both |
| Performance | [ferrite-core](https://modrinth.com/mod/uXXizFIs/version/LtVvw4uS) | 9.0.0-neoforge | release | Both |
| Performance | [sodium](https://modrinth.com/mod/AANobbMI/version/oDyChBjA) | mc26.3-0.9.4-neoforge | release | Client |
| Performance | [iris](https://modrinth.com/mod/YL57xq9U/version/FXnlSFOS) | 1.12.3+26.3-neoforge | release | Client |
| Server | [spark](https://modrinth.com/mod/l6YH9Als/version/u4Ha0T7H) | 1.10.199-neoforge | release | Server |
| Server | [chunky](https://modrinth.com/mod/fALzjamp/version/6GAXXUsj) | 1.5.116 | release | Server |
| Interface | [xaeros-world-map](https://modrinth.com/mod/NcUtCpym/version/vvz6ueWO) | neoforge-26.3-1.47.3 | release | Client |
| Interface | [xaeros-minimap](https://modrinth.com/mod/1bokaNcj/version/i4pchAk0) | neoforge-26.3-26.6.3 | release | Client |
| Interface | [appleskin](https://modrinth.com/mod/EsAfCjCV/version/6vok7cLb) | 3.0.10+mc26.3 | release | Client |
| Interface | [mouse-tweaks](https://modrinth.com/mod/aC3cM3Vq/version/f4tPRGDq) | 26.3-2.31-neoforge | release | Client |
| Interface | [shulkerboxtooltip](https://modrinth.com/mod/2M01OLQq/version/mt6otkUC) | 5.4.3+26.3-neoforge | release | Client |
| Interface | [controlling](https://modrinth.com/mod/xv94TkTM/version/k8C4cEvR) | 26.3.4 | release | Client |
| Interface | [chat-heads](https://modrinth.com/mod/Wb5oqrBJ/version/2Wgzr1Bm) | 1.3.3 | release | Client |
| Interface | [not-enough-animations](https://modrinth.com/mod/MPCX6s5C/version/NmK8rXFK) | 1.12.8 | release | Client |
| Interface | [pick-up-notifier](https://modrinth.com/mod/ZX66K16c/version/YXI1Cup6) | 26.3.0 | release | Client |
| Interface | [justenoughbreeding](https://modrinth.com/mod/9Pk89J3g/version/yzEDJM6w) | 3.4.1 | release | Client |
| Atmosphere | [ambientsounds](https://modrinth.com/mod/fM515JnW/version/dCMudV9Z) | 6.3.11 | release | Client |
| Atmosphere | [particle-rain](https://modrinth.com/mod/nrikgvxm/version/7LQ75TVK) | v4.0.4+26.3-neoforge | release | Client |
| Atmosphere | [subtle-effects](https://modrinth.com/mod/4q8UOK1d/version/jrMOBGI0) | 1.15.3 | release | Client |
| Atmosphere | [advancement-plaques](https://modrinth.com/mod/9NM0dXub/version/XqQOUqXk) | 1.7.3 | release | Client |
| Atmosphere | [distanthorizons](https://modrinth.com/mod/uCdwusMi/version/IhoXrCRh) | 3.4.1-26.3 | release | Client |
| Library | [puzzles-lib](https://modrinth.com/mod/QAGBst4M/version/CgGKiu2a) | 26.3.19 | release | Both |
| Library | [supermartijn642s-config-lib](https://modrinth.com/mod/LN9BxssP/version/FWhB6iGJ) | 1.1.8-neoforge-mc26.3 | release | Both |
| Library | [fusion-connected-textures](https://modrinth.com/mod/p19vrgc2/version/fcAKqulp) | 1.3.17-neoforge-mc26.3 | release | Client |
| Library | [supermartijn642s-core-lib](https://modrinth.com/mod/rOUBggPv/version/Fbn9aCl0) | 1.1.27-neoforge-mc26.3 | release | Both |
| Library | [architectury-api](https://modrinth.com/mod/lhGA9TYQ/version/qsquQ3dx) | 22.1.7+neoforge | release | Both |
| Library | [athena-ctm](https://modrinth.com/mod/b1ZV3DIJ/version/H9DmMh8q) | 4.8.0 | release | Both |
| Library | [balm](https://modrinth.com/mod/MBAkmtvl/version/7DRZpQu0) | 26.3.0.4+neoforge-26.3 | release | Both |
| Library | [collective](https://modrinth.com/mod/e0M1UDsY/version/UIriog5t) | 26.3.0-8.96-fabric+forge+neo | release | Both |
| Library | [silent-lib](https://modrinth.com/mod/BQhuHQo4/version/cKaqvfvd) | 13.0.0 | release | Both |
| Library | [resourceful-config](https://modrinth.com/mod/M1953qlQ/version/qT3EZMil) | 6.0.2 | release | Both |
| Library | [mint-lib](https://modrinth.com/mod/dNaBx7Ep/version/iEli7nPj) | 0.5.2-NeoForge-26.3 | release | Both |
| Library | [sophisticated-core](https://modrinth.com/mod/nmoqTijg/version/8VFGxz5m) | 26.3-1.5.48.2535 | release | Both |
| Library | [jamlib](https://modrinth.com/mod/IYY9Siz8/version/jYhMgSZR) | 2.3.3+26.3.x | release | Both |
| Library | [mezzconfig](https://modrinth.com/mod/7tEfOcA7/version/NNWyl1uV) | 0.7.3 | beta | Both |
| Library | [searchables](https://modrinth.com/mod/fuuu3xnx/version/V62qRRhH) | 1.0.3 | release | Client |
| Library | [creativecore](https://modrinth.com/mod/OsZiaDHq/version/vAuq0QA4) | 2.14.25 | release | Client |
| Library | [fzzy-config](https://modrinth.com/mod/hYykXjDp/version/FS7j9uST) | 0.7.7+fix3+26.3+neoforge | release | Client |
| Library | [iceberg](https://modrinth.com/mod/5faXoLqX/version/cMrzvYxJ) | 1.4.3.2 | release | Client |
| Library | [kotlin-lang-forge](https://modrinth.com/mod/1vrSzlao/version/1rpE7ByS) | 2.20.2-k2.5.0-3.1+neoforge | release | Client |

| Graphics | [Mellow](https://modrinth.com/shader/BUxf36AP/version/PBhzx8fG) | 3.5.1 | release | Client |
| Graphics | [MakeUp - Ultra Fast](https://modrinth.com/shader/izsIPI7a/version/lmC9ppNR) | 9.6b | release | Client |
| Graphics | [Complementary Shaders - Reimagined](https://modrinth.com/shader/HVnmMxH1/version/fokAwHpM) | r5.10.1 | release | Client |
| Graphics | [Complementary Shaders - Unbound](https://modrinth.com/shader/R6NEzAwj/version/6R8q1g3h) | r5.10.1 | release | Client |
| Graphics | [Solas Shader](https://modrinth.com/shader/EpQFjzrQ/version/IsqhVpb8) | 3.9 | release | Client |
| Graphics | [Photon Shaders](https://modrinth.com/shader/lLqFfGNs/version/BnGklH5y) | v1.4 | release | Client |
| Graphics | [Bliss Shaders](https://modrinth.com/shader/ZvMtQlho/version/kC2Y8q1P) | 2.1.2 | release | Client |
| Graphics | [Noble Shaders](https://modrinth.com/shader/sclYVqbt/version/5g32dX2k) | 1.9.9 | release | Client |
