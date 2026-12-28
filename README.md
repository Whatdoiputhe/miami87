# Miami 87

An open-world game set in Miami in 1987. Godot 4.8, GL Compatibility renderer, tested as a browser build on iPhone.

This is the first step: a gray-box street, a walking character and touch controls.

| | Touch | Keyboard |
|---|---|---|
| Walk | Drag on the left half | WASD / arrows |
| Look | Drag on the right half | Drag with the mouse on the right half |
| Run | Tap RUN (stays on) | Hold Shift |
| Jump | Tap JUMP | Space |

## Layout

- `scenes/` – `main.tscn` (street, sun, HUD) and `player.tscn`
- `scripts/` – player, touch controls, street builder, screen fitting
- `web/shell.html` – the page around the browser build
- `tests/smoke.gd` – drives the touch controls headlessly and checks the player's movement
- `tools/build_web.sh` – runs the test, then exports to `build/web/` (not committed)

## Build

Install Godot 4.8 with its export templates, then run `GODOT=/path/to/godot tools/build_web.sh`.

Every file in the browser build must stay under 32 MiB to fit on the private test page.
The engine file alone is 30.5 MiB.
