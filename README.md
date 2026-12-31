# Warband Coop - Public Module System (v136)

Source of **Warband Coop**, a 2-player cooperative campaign mod for Mount & Blade: Warband. It requires WSE2 (Warband Script Enhancer 2).

- [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3848936580)
- [Discord](https://discord.gg/QvvpUGhmk)
- Bugs: pistoleiromods@gmail.com

To just play, use the Workshop version. This repository is for people who want to read or change the code.

## Contents

| Path | What it is |
|---|---|
| `Module_system 1.171/` | Module system scripts, with the coop changes |
| `lua/main.lua` | Main coop code (runs in WSE2) |
| `lua/msfiles/` | IDs and headers read by the Lua code |
| `coop_tools/` | Network helper, launcher and the Python 2.7 they run on |
| `coop_launcher.bat` | Opens the launcher |
| `game_variables.txt` | Game variables file used by the mod |

## 3-4 players (experimental, off by default)

The host creates `lua\coop_max_jogadores.txt` containing `3` or `4`. Without the file nothing changes (2 players). Use the same experimental build on all PCs, including player 2. The Lua log identifies this build as `v136x1`.

- Player 1 (host) and player 2 play exactly as before. Players 3 and 4 join afterwards with the same IP.
- Players 3 and 4 get the host's world, see everyone on the map, and parties they defeat disappear for all.
- Players 3 and 4 never own the world state. If player 2 leaves, they are disconnected and must join again.
- **Not supported yet for players 3 and 4:** battles, duels, trades or vassalage with other players; sieges and own kingdoms are not shared.
- Network side: `coop_tools/coop_extras.py`. Map side: `CO.XJ` in `lua/main.lua`. Each extra player's battle notices have a separate input file on the current world owner's PC.
- Windows WSE2 1.1.5.8 loopback testing covered three and four game clients, campaign save transfer, movement, capacity, and simultaneous AI-party defeat notices with either player as world owner. The defeat checks used test fixtures in the real campaign map.
- Tests without the game: `python2.7 testes/teste_extras.py`; in a **copy** of `lua/`: `lua5.1 teste_mapa.lua host 1` (or `join 2`, `join 3`, `join 4`).

## Building

1. Get the Workshop version and copy it to `Modules/warband_coop` in the Warband folder. Textures, `.brf` files, scenes, languages and `module.ini` are **not** in this repository.
2. Set `export_dir` in `Module_system 1.171/module_info.py`.
3. Run `build_module.bat` with Python 2.7 as `python` in the PATH (`coop_tools/python27` works).
4. If IDs changed, run `copiar_msfiles.bat`. Do not replace `lua/msfiles/header_operations.py`: it must be the WSE2 one.
5. Copy `lua`, `coop_tools` and `game_variables.txt` to the mod folder.

## Português

Código do **Warband Coop**, mod cooperativo para 2 jogadores (requer o WSE2). Para só jogar, use a versão da Oficina. Para compilar: copie a versão da Oficina para `Modules/warband_coop`, ajuste o `export_dir` em `module_info.py` e rode o `build_module.bat` com Python 2.7. Texturas, `.brf`, cenas, idiomas e `module.ini` não estão neste repositório.

## Credits

The original module system and Mount & Blade: Warband belong to TaleWorlds Entertainment. Python 2.7 is distributed under its own license (`coop_tools/python27/LICENSE.txt`).
