# Milltown • Foundry & Freight
Minecraft Java 26.3 / NeoForge 26.3.0.119 / Java 25

Import Milltown.mrpack into a fresh instance. Start a new world for the pilot. Pick up a crafting table and open Advancements → Milltown. Each player tracks their own discoveries. The branch layout suggests an order. Trading works too. Picking up an item counts even if someone else crafted it. The game checks for items in your inventory. Building suggestions are optional.

## Shaders

The launcher downloads [Solas Shader 3.9](https://modrinth.com/shader/solas-shader/version/IsqhVpb8) on clients only. Select it in Iris under Video Settings → Shader Packs. The pack leaves shaders off by default. If you want Vulkan, select it in video settings, restart and verify the backend in F3.

## Rebuild

Run `python3 build.py` from this directory with Python 3.11 or newer. The archive contains the download index and the data-only Milltown Projects module. Version 0.2.1 adds Solas to the client and keeps the 0.2.0 server content.

## First evening together
Settle within a short walk of the river. Choose the station site before you build the first houses. One player can open a tackle shop and kitchen, another can scout a crossing and lay tracks, and someone else can make the first shipment of glass. Start with a furnace and chests before automating every step.

## Seven recipe changes
* Express belts, vertical belts, underground belts and splitters use a pressed steel plate in each diamond slot. Outputs stay at eight, two, two and one respectively. A splitter takes two plates. Normal and fast logistics keep their original recipes.
* Tom’s wireless terminal takes a tempered battery in the glowstone slot. The wired terminal stays available at its original cost.
* For 32 rails, use the standard rail pattern with six steel ingots instead of iron. Iron rails still work.
* For four advanced CC monitors, put a normal monitor in the middle and a plastic sheet on each side in a plus sign. The gold recipe remains available.

## Town projects
Each line lists qualifying items. Any one is enough. These are personal goals. The power district has three optional side projects in addition to the drill.


### Market day

- **Market day** — Set up a seed market beside the town square.  ‘market’
- **Table for two** — Build a kitchen around a cooking table.  ‘cooking table’
- **Under glass** — Grow a crop indoors in a glass cloche.  ‘glass cloche’
- **Press the harvest** — Make an oil press for your farm.  ‘oil press’
- **From field to fuel** — Fill a bucket with biodiesel for the town grid.  ‘biodiesel bucket’

### Down by the river

- **Down by the river** — Take a fishing rod to the waterfront.  ‘fishing rod’
- **The bait shop** — Open a tackle shop with a tackle box.  ‘tackle box’
- **Open mic night** — Bring an instrument to the inn.  ‘lute’, ‘flute’, ‘piano’, ‘tiny drum’
- **The summer festival** — Make a jukebox for the dance floor.  ‘jukebox’

### The survey office

- **The survey office** — Pack a compass and scout a route through the valley.  ‘compass’
- **Breaking ground** — Make a modular excavator or hammer for site work.  ‘excavator’, ‘hammer’
- **Across the ravine** — Make a bridge section for a crossing.  ‘oak rail bridge’, ‘andesite bridge’
- **The goods yard** — Prepare a chest minecart for the first delivery.  ‘chest minecart’
- **Signal box** — Hang a monitor to show departures or stock levels.  ‘monitor normal’, ‘monitor advanced’

### An engineer arrives

- **An engineer arrives** — Combine a book and a copper ingot for the handbook.  ‘engineers handbook’
- **First pour** — Turn iron and coke into steel. Six ingots and a stick also make 32 rails.  ‘steel ingot’
- **Rolling mill** — Press steel into plates for express conveyors.  ‘steel plate’
- **Choose your grid** — Try geothermal, solar or combustion power.  ‘geothermal plant’, ‘solar collector’, ‘combustion plant’
- **Above the rooftops** — Make a jetpack to inspect the skyline.  ‘tempered jetpack’, ‘hardened jetpack’, ‘arcforged jetpack’

### First shift

- **First shift** — Connect two workshops with a short belt.  ‘conveyor belt’
- **The sorting hall** — Build a splitter to divide a shipment.  ‘splitter’
- **Factory floor** — Make an autocrafter or a conveyor smelter.  ‘autocrafter’, ‘conveyor smelter’
- **Express freight** — Upgrade fast belts with a steel plate from the mill.  ‘express conveyor belt’
- **Stores department** — Install a wired storage terminal at the depot.  ‘storage terminal’
- **Stock on the move** — Power a wireless terminal with a tempered battery.  ‘wireless terminal’

### Local network

- **Local network** — Craft a computer for the workshop.  ‘computer normal’, ‘computer advanced’
- **A helping hand** — Program a turtle for a repeated building task.  ‘turtle normal’, ‘turtle advanced’
- **Prospecting** — Prepare a pumpjack controller for the oil field.  ‘pumpjack controller’
- **Factory plastics** — Make plastic sheets to upgrade a basic monitor.  ‘plastic sheet’
- **Command center** — Bring an advanced monitor to the control room.  ‘monitor advanced’

### New address

- **New address** — Build a sample wall with an oak window or blinds.  ‘oak four window’, ‘oak blinds’
- **Room in the rafters** — Leave an attic for the next expansion.  ‘oak attic roof’, ‘oak planks attic roof’
- **Pull up a chair** — Furnish a common room in the village.  ‘oak chair’, ‘oak bookshelf’
- **Shop window** — Put a crate of apples on display.  ‘apple crate’
- **After dark** — Light the walk from the inn to the station.  ‘black lamp’, ‘blue lamp’, ‘black paper lamp’, ‘lantern’

### Save the surplus

- **Save the surplus** — Build an energy cell for your first power station.  ‘wrought energy cell’, ‘tempered energy cell’
- **Portable power** — Prepare a tempered battery for a wireless terminal.  ‘tempered battery’
- **District heating** — Choose a project for the power district.  ‘solar thermal array controller’, ‘diesel generator controller’, ‘steam generator controller’
- **Quarry crew** — Take a powered drill to the quarry.  ‘tempered arc drill’, ‘hardened arc drill’, ‘arcforged arc drill’
- **Mirror field** — Set aside land for a solar thermal array.  ‘solar thermal array controller’
- **Backup power** — Build a diesel generator for a remote site.  ‘diesel generator controller’
- **Research campus** — Choose a long-term power project for the town.  ‘reactor controller’, ‘fusion reactor controller’

## Installation details
The index pins 61 downloads. The local Milltown Projects JAR contains recipes, advancements and metadata only. It belongs on both sides. A server-aware importer must install common overrides and honor the side flags. No credentials, EULA file, world, remote access or host configuration is included. Check the Vulkan backend in F3 on each client before trying shaders.

## Server test
A new temporary loopback world reached startup, ran seven automated crafting tests, saved and exited cleanly. The 47 server files matched the pack. The tests supplied ingredients directly. Survival balance, player joins, graphics and train behavior still need hands-on testing.

Terralith failed during terrain generation in the original combination. This build uses vanilla terrain with Explorify structures and Naturalist wildlife. The bundled Milltown module corrects the 26.3 rider predicate for Improvement Minecarts 1.3.0. Recheck that override before upgrading the mod. Silent Gear logged startup warnings and the minecart update checker failed. Neither blocked this run.

Observed barrel contents after crafting

- 8 × conveyorandautomation:express_conveyor_belt
- 2 × conveyorandautomation:express_vertical_conveyor_belt
- 2 × conveyorandautomation:express_underground_belt
- 1 × conveyorandautomation:express_splitter
- 1 × toms_storage:wireless_terminal
- 32 × minecraft:rail
- 4 × computercraft:monitor_advanced

## Version list
| Area | Mod | Version | Channel | Install |
|---|---|---|---|---|
| Workshop | [silent-gear](https://modrinth.com/mod/73mSSnCf/version/Jen2DQWl) | 4.4.4 | release | Both |
| Workshop | [silent-lib](https://modrinth.com/mod/BQhuHQo4/version/cKaqvfvd) | 13.0.0 | release | Both |
| Workshop | [arcforge](https://modrinth.com/mod/PtKWXzEG/version/xw0AaYs0) | 2.11.0+26.3 | release | Both |
| Workshop | [curios](https://modrinth.com/mod/vvuO3ImH/version/bSnCUKKF) | 17.0.2+26.3 | release | Both |
| Workshop | [conveyors-automation](https://modrinth.com/mod/Nb2sM0VE/version/eUUJNTV1) | 0.2.3 | beta | Both |
| Village | [macaws-roofs](https://modrinth.com/mod/B8jaH3P1/version/BvcpY8hI) | 2.3.2 | release | Both |
| Village | [macaws-windows](https://modrinth.com/mod/C7I0BCni/version/bR0T8isX) | 2.4.3 | release | Both |
| Village | [macaws-furniture](https://modrinth.com/mod/dtWC90iB/version/uozKZar1) | 3.4.2 | release | Both |
| Village | [stoneworks](https://modrinth.com/mod/FzyTKtVF/version/5olPmMQu) | 26.3.4 | release | Both |
| Village | [puzzles-lib](https://modrinth.com/mod/QAGBst4M/version/CgGKiu2a) | 26.3.19 | release | Both |
| Village | [effortless-building](https://modrinth.com/mod/DYtfQEYj/version/JblZjSyo) | 4.3 | release | Both |
| Village | [crop-and-kettle](https://modrinth.com/mod/hd2YH2vf/version/WZsjBceN) | v1.4+mod | release | Both |
| Freight | [improvement-minecarts](https://modrinth.com/mod/JZ088I7v/version/KUXSx0ww) | 1.3.0 | beta | Both |
| Freight | [storagedrawers](https://modrinth.com/mod/guitPqEi/version/AOJN7xlI) | 26.3.0.2+neoforge | release | Both |
| Freight | [sophisticated-backpacks](https://modrinth.com/mod/TyCTlI4b/version/Hcv9im6q) | 26.3-3.26.29.2294 | release | Both |
| Freight | [sophisticated-core](https://modrinth.com/mod/nmoqTijg/version/8VFGxz5m) | 26.3-1.5.48.2535 | release | Both |
| Reference | [jade](https://modrinth.com/mod/nvQzSEkH/version/dVB8U7Td) | 26.3.5+neoforge | release | Both |
| Reference | [jei](https://modrinth.com/mod/u6dRKJwZ/version/h0ChCCm1) | 31.25.0.136 | beta | Client |
| Reference | [MezzConfig](https://modrinth.com/mod/7tEfOcA7/version/NNWyl1uV) | 0.7.3 | beta | Client |
| Performance | [lithium](https://modrinth.com/mod/gvQqBUqZ/version/30ONJwHt) | mc26.3-0.26.6-neoforge | release | Both |
| Performance | [ferrite-core](https://modrinth.com/mod/uXXizFIs/version/LtVvw4uS) | 9.0.0-neoforge | release | Both |
| Performance | [sodium](https://modrinth.com/mod/AANobbMI/version/oDyChBjA) | mc26.3-0.9.4-neoforge | release | Client |
| Performance | [iris](https://modrinth.com/mod/YL57xq9U/version/FXnlSFOS) | 1.12.3+26.3-neoforge | release | Client |
| Server tools | [spark](https://modrinth.com/mod/l6YH9Als/version/u4Ha0T7H) | 1.10.199-neoforge | release | Server |
| Server tools | [chunky](https://modrinth.com/mod/fALzjamp/version/6GAXXUsj) | 1.5.116 | release | Server |
| Outdoors | [aquaculture](https://modrinth.com/mod/Vl1uNAuy/version/h4jCizmw) | 2.11.3 | release | Both |
| Outdoors | [naturalist](https://modrinth.com/mod/F8BQNPWX/version/UXzcxSCp) | 2.0.7+26.3-neoforge | release | Both |
| Outdoors | [explorify](https://modrinth.com/mod/HSfsxuTo/version/oyrAnNG8) | v1.6.6 | release | Both |
| Outdoors | [natures-compass](https://modrinth.com/mod/fPetb5Kh/version/PijZPpB6) | 26.3-3.3.1-neoforge | release | Both |
| Social | [immersive-melodies](https://modrinth.com/mod/TaSmHw8V/version/g7dwO0c4) | 0.8.6+26.3 | release | Both |
| Social | [villager-names-serilum](https://modrinth.com/mod/gqRXDo8B/version/CbGDDrh8) | 26.3.0-9.0-fabric+forge+neo | release | Both |
| Social | [collective](https://modrinth.com/mod/e0M1UDsY/version/UIriog5t) | 26.3.0-8.96-fabric+forge+neo | release | Both |
| Trades | [macaws-bridges](https://modrinth.com/mod/GURcjz8O/version/XYmXzoYz) | 3.1.2 | release | Both |
| Trades | [macaws-doors](https://modrinth.com/mod/kNxa8z3e/version/E2VcPSnN) | 1.1.5 | release | Both |
| Trades | [macaws-lights-and-lamps](https://modrinth.com/mod/w4an97C2/version/qpLnrKeQ) | 1.1.5 | release | Both |
| Trades | [macaws-trapdoors](https://modrinth.com/mod/n2fvCDlM/version/H4y0vycd) | 1.1.5 | release | Both |
| Trades | [macaws-fences-and-walls](https://modrinth.com/mod/GmwLse2I/version/FqeBH5BQ) | 1.2.1 | release | Both |
| Trades | [cooking-for-blockheads](https://modrinth.com/mod/vJnhuDde/version/eSmZcLWW) | 26.3.0.4+neoforge-26.3 | release | Both |
| Trades | [farming-for-blockheads](https://modrinth.com/mod/4WJZr8JU/version/qiSkwHHx) | 26.3.0.2+neoforge-26.3 | release | Both |
| Trades | [balm](https://modrinth.com/mod/MBAkmtvl/version/7DRZpQu0) | 26.3.0.4+neoforge-26.3 | release | Both |
| Trades | [crate-delight](https://modrinth.com/mod/9rlXSyLg/version/6BSh7ihh) | 26.09.15-26.3-neoforge | release | Both |
| Trades | [storage-delight](https://modrinth.com/mod/LTTvOp5L/version/WWon54zT) | 26.10.05-26.3-neoforge | release | Both |
| Industrial | [cc-tweaked](https://modrinth.com/mod/gu7yAYhd/version/dNPuF2s9) | 1.122.0 | beta | Both |
| Industrial | [toms-storage](https://modrinth.com/mod/XZNI4Cpy/version/Ul4WBjra) | 26.3-2.12.4 | release | Both |
| Industrial | [sophisticated-storage](https://modrinth.com/mod/hMlaZH8f/version/O68qXE0b) | 26.3-1.5.140.2274 | release | Both |
| Convenience | [easy-anvils](https://modrinth.com/mod/OZBR5JT5/version/fFfK3Llq) | 26.3.1 | release | Both |
| Convenience | [leaves-be-gone](https://modrinth.com/mod/AVq17PqV/version/UgF18r16) | 26.3.0 | release | Both |
| Convenience | [crafting-tweaks](https://modrinth.com/mod/DMu0oBKf/version/jw9LDIXR) | 26.3.0.2+neoforge-26.3 | release | Both |
| Convenience | [rightclickharvest](https://modrinth.com/mod/Cnejf5xM/version/HwXYd6F2) | 4.7.2+26.3.x | release | Both |
| Convenience | [jamlib](https://modrinth.com/mod/IYY9Siz8/version/jYhMgSZR) | 2.3.3+26.3.x | release | Both |
| Interface | [xaeros-world-map](https://modrinth.com/mod/NcUtCpym/version/vvz6ueWO) | neoforge-26.3-1.47.3 | release | Client |
| Interface | [xaeros-minimap](https://modrinth.com/mod/1bokaNcj/version/i4pchAk0) | neoforge-26.3-26.6.3 | release | Client |
| Interface | [appleskin](https://modrinth.com/mod/EsAfCjCV/version/6vok7cLb) | 3.0.10+mc26.3 | release | Client |
| Interface | [mouse-tweaks](https://modrinth.com/mod/aC3cM3Vq/version/f4tPRGDq) | 26.3-2.31-neoforge | release | Client |
| Interface | [shulkerboxtooltip](https://modrinth.com/mod/2M01OLQq/version/mt6otkUC) | 5.4.3+26.3-neoforge | release | Client |
| Interface | [controlling](https://modrinth.com/mod/xv94TkTM/version/k8C4cEvR) | 26.3.4 | release | Client |
| Interface | [searchables](https://modrinth.com/mod/fuuu3xnx/version/V62qRRhH) | 1.0.3 | release | Client |
| Interface | [chat-heads](https://modrinth.com/mod/Wb5oqrBJ/version/2Wgzr1Bm) | 1.3.3 | release | Client |
| Interface | [not-enough-animations](https://modrinth.com/mod/MPCX6s5C/version/NmK8rXFK) | 1.12.8 | release | Client |
| Interface | [pick-up-notifier](https://modrinth.com/mod/ZX66K16c/version/YXI1Cup6) | 26.3.0 | release | Client |

| Graphics | [Solas Shader](https://modrinth.com/shader/solas-shader/version/IsqhVpb8) | 3.9 | Release | Client |
