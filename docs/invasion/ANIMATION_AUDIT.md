# Animation audit

## Method

`tools/invasion_lib.gd` loads each file with Godot's own `GLTFDocument` / `FBXDocument`, poses it at nine times per
clip and skins sampled vertices on the CPU. **Deform** is the 90th-percentile change in distance between vertex
pairs, divided by model size. Moving, turning or bobbing the whole model leaves it at zero, so only real limb,
body or tail articulation counts; below 0.01 does not. Dead tracks, moving bones, loop seam, root travel and the
time of fastest motion are recorded per clip in [audit.json](audit.json), with each bone hierarchy.

Numbers were then checked against rendered playback: one sheet per creature (a row per state, six moments each)
and videos of the shortlist, all in `evidence/`.

```
godot_console --headless --path . --script res://tools/invasion_animation_check.gd          # strict, 253 checks
godot_console --headless --path . --script res://tools/invasion_asset_audit.gd -- --out=Z:/audit.json
godot_console --path . --resolution 1280x720 --script res://tools/invasion_asset_gallery.gd   # interactive lab
godot_console --path . --resolution 480x270 --script res://tools/invasion_animation_check.gd -- --capture=Z:/out [--video] [--all-clips] [--only=id]
```

## Results (21 December 2026)

- Strict check: 253 passed, 0 failed. With `FORCE_FAIL=1` it exits 1.
- Gallery self-test (`-- --selftest=Z:/out`): 15 passed; all 52 creatures load and 450 animations pose.
- Editor import: the 15 GLBs then in `art/invasion` imported into a throwaway project with no errors.
  The four placeholders were added afterwards and were tested by runtime loading only.
- Not tested: performance with many creatures alive, export builds, the web build, or any gameplay.

## Per model

Meshes are mesh instances. Size is as authored (x, y, z in file units); the lab rescales to the height in the manifest.
Weights: unweighted vertices / most influences on one vertex.

| Model | Format | Meshes | Vertices | Triangles | Bones | Weights | Textures | Size as authored | Best deform | Messages |
|---|---|---|---|---|---|---|---|---|---|---|
| `psx_drone` | glb | 1 | 5438 | 3320 | 18 | 0/1 | 1x 2048x2048 | 2.627 x 1.98 x 1.4 | 0.106 |  |
| `alien_bug` | glb | 1 | 700 | 1160 | 30 | 0/4 | 3x 512x512 | 0.86 x 0.571 x 0.542 | 0.086 |  |
| `roach` | glb | 1 | 2296 | 3004 | 54 | 0/2 | 1x 1024x1024 | 0.444 x 0.426 x 0.61 | 0.158 |  |
| `grub` | glb | 1 | 96 | 92 | 9 | 0/3 | flat colour | 0.711 x 0.99 x 1.304 | 0.095 |  |
| `raptor` | glb | 2 | 3650 | 1555 | 41 | 0/4 | 2x 128x128, 1x 64x128 | 0.401 x 0.953 x 2.463 | 0.175 |  |
| `boar` | glb | 1 | 843 | 1144 | 32 | 0/4 | 1x 1024x1024 | 1.278 x 2.157 x 3.415 | 0.246 |  |
| `forest_monster` | glb | 2 | 4527 | 6582 | 76 | 0/4 | 1x 2048x2048 | 21.541 x 40.698 x 23.11 | 0.184 |  |
| `giant_mutant` | glb | 1 | 58968 | 78624 | 22 | 0/4 | 1x 1000x800 | 4.897 x 3.792 x 6.232 | 0.298 |  |
| `wolf_mutant` | fbx | 1 | 2710 | 1588 | 49 | 0/7 | 1x 256x1 | 0.034 x 0.024 x 0.01 | 0.165 |  |
| `grey_a` | glb | 1 | 7642 | 3774 | 45 | 0/4 | flat colour | 1.376 x 2.88 x 1.229 | 0.273 |  |
| `grey_b` | glb | 1 | 4227 | 7676 | 43 | 0/4 | flat colour | 3.21 x 3.359 x 1.578 | 0.154 |  |
| `blob_alien` | glb | 2 | 1430 | 2616 | 4 | 0/4 | flat colour | 3.855 x 3.275 x 1.941 | 0.012 |  |
| `enemy_large` | glb | 1 | 3485 | 4724 | 43 | 0/4 | 1x 512x512 | 3.056 x 3.696 x 1.312 | 0.168 |  |
| `enemy_flying` | glb | 1 | 2847 | 3820 | 4 | 0/4 | 1x 32x32 | 1.242 x 3.733 x 1.236 | 0.048 |  |
| `qspider` | glb | 1 | 5461 | 2712 | 39 | 0/4 | flat colour | 5.889 x 2.002 x 5.076 | 0.121 |  |
| `qwasp` | glb | 1 | 7472 | 3734 | 29 | 6/4 | flat colour | 3.778 x 2.669 x 2.468 | 0.145 |  |
| `tentacle` | glb | 1 | 3624 | 3874 | 21 | 0/4 | 1x 1024x1024 | 3.651 x 15.644 x 5.432 | 0.119 |  |
| `squidle` | glb | 1 | 2790 | 4880 | 43 | 0/4 | flat colour | 4.889 x 2.407 x 2.282 | 0.100 |  |
| `hywirl` | glb | 1 | 1704 | 3296 | 38 | 0/4 | flat colour | 2.777 x 2.833 x 2.2 | 0.140 |  |
| `um_ghost` | glb | 1 | 1768 | 3192 | 38 | 0/4 | flat colour | 2.831 x 3.126 x 1.875 | 0.131 |  |
| `armabee_evo` | glb | 1 | 1916 | 3200 | 13 | 0/4 | flat colour | 3.402 x 2.269 x 1.551 | 0.063 |  |
| `dragon_evo` | glb | 1 | 4350 | 7438 | 46 | 0/4 | flat colour | 4.908 x 2.828 x 2.472 | 0.088 |  |
| `mushroom_king` | glb | 2 | 3369 | 6044 | 43 | 0/4 | flat colour | 3.274 x 3.422 x 1.92 | 0.187 |  |
| `blue_demon` | glb | 1 | 3221 | 5800 | 43 | 0/4 | flat colour | 3.12 x 2.651 x 1.829 | 0.288 |  |
| `monkroose` | glb | 1 | 3355 | 5824 | 43 | 0/4 | flat colour | 3.209 x 2.788 x 1.621 | 0.190 |  |
| `bot_small` | glb | 1 | 8285 | 4380 | 15 | 0/1 | flat colour | 1.286 x 0.711 x 0.656 | 0.102 |  |
| `bot_legs` | glb | 2 | 3965 | 4702 | 15 | 0/2 | flat colour | 1.287 x 0.91 x 0.888 | 0.106 |  |
| `bot_large` | glb | 2 | 5816 | 4256 | 15 | 0/2 | flat colour | 1.43 x 0.891 x 0.764 | 0.107 |  |
| `bot_flyer` | glb | 2 | 4410 | 4582 | 12 | 0/2 | flat colour | 1.285 x 0.855 x 1.227 | 0.271 |  |
| `mech` | glb | 1 | 4684 | 4008 | 13 | 0/4 | 1x 32x32 | 2.704 x 2.93 x 2.029 | 0.262 |  |
| `eye_drone` | gltf | 1 | 3279 | 3530 | 8 | 0/1 | 3x 2048x2048 | 0.993 x 0.986 x 0.883 | 0.038 |  |
| `quad_shell` | gltf | 2 | 8182 | 7494 | 28 | 0/1 | 3x 2048x2048 | 2.015 x 1.494 x 1.967 | 0.153 |  |
| `trilobite` | gltf | 2 | 9698 | 8338 | 20 | 0/1 | 3x 2048x2048 | 2.477 x 2.493 x 2.692 | 0.070 |  |
| `hazmat` | glb | 16 | 21091 | 20346 | 43 | 0/4 | flat colour | 1.485 x 1.93 x 2.385 | 0.359 |  |
| `astronaut` | glb | 4 | 20710 | 10558 | 62 | 0/4 | flat colour | 0.567 x 1.839 x 0.621 | 0.222 |  |
| `zombie_runner` | glb | 1 | 9687 | 8126 | 52 | 0/4 | 2x 1024x2048 | 1.98 x 1.784 x 0.576 | 0.175 |  |
| `zombie_brute` | glb | 1 | 11416 | 10477 | 52 | 0/4 | 2x 1024x2048 | 2.0 x 1.942 x 0.921 | 0.097 |  |
| `zombie_bloater` | glb | 1 | 9421 | 9483 | 52 | 0/4 | 2x 1024x1024 | 1.746 x 1.692 x 0.908 | 0.087 |  |
| `lbl_zombie` | glb | 1 | 1601 | 566 | 20 | 0/1 | 1x 128x128 | 0.565 x 1.798 x 0.852 | 0.144 |  |
| `lbl_dog` | glb | 1 | 1411 | 496 | 23 | 0/1 | 1x 128x128 | 0.335 x 0.855 x 1.28 | 0.315 |  |
| `alien_soldier` | glb | 1 | 3432 | 3596 | 52 | 0/4 | 3x 2048x2048 | 1.818 x 1.72 x 0.571 | 0.146 |  |
| `alien_enforcer` | glb | 1 | 8317 | 8418 | 52 | 0/4 | 3x 2048x2048 | 1.936 x 1.927 x 0.636 | 0.148 |  |
| `alien_astronaut` | glb | 1 | 4460 | 4412 | 52 | 0/4 | 3x 2048x2048 | 1.724 x 1.688 x 0.536 | 0.104 |  |
| `suture` | glb | 1 | 6652 | 3414 | 65 | 0/4 | 1x 64x32 | 1.93 x 1.874 x 0.586 | 0.153 |  |
| `pf_mantis` | glb | 3 | 3744 | 1872 | 11 | 0/1 | 1x 8x8 | 0.65 x 1.85 x 0.835 | 0.217 |  |
| `pf_chitin` | glb | 3 | 3268 | 1634 | 11 | 0/1 | 1x 8x8 | 0.905 x 1.85 x 1.947 | 0.214 |  |
| `pf_kraken` | glb | 10 | 9040 | 4520 | 0 | 0/0 | 1x 8x8 | 1.45 x 2.1 x 1.45 | 0.298 |  |
| `codersan` | fbx | 1 | 11919 | 11604 | 68 | 0/6 | flat colour | 1.446 x 1.997 x 0.446 | 0.000 | 3 |
| `octaminator` | glb | 28 | 38305 | 61912 | 49 | 0/4 | flat colour | 1.835 x 2.598 x 0.883 | 0.012 |  |
| `grey_retro` | glb | 6 | 831 | 289 | 0 | 0/0 | flat colour | 3.609 x 3.031 x 0.797 | 0.000 |  |
| `egg` | glb | 2 | 3798 | 1266 | 0 | 0/0 | flat colour | 4.275 x 3.071 x 10.714 | 0.000 |  |
| `spider_demon` | glb | 1 | 1626 | 2086 | 0 | 0/0 | flat colour | 5.131 x 3.676 x 4.541 | 0.000 |  |

## Clips used for each state

`name (seconds, deform)`. A dash means there is no usable clip. Attack impact is the fastest-moving sample,
so it is accurate to about an eighth of the clip.

| Model | Idle | Walk | Run | Attack | Death | Hit | Attack impact |
|---|---|---|---|---|---|---|---|
| `psx_drone` | idle (4.00, 0.016) | walk (1.40, 0.044) | run (0.60, 0.102) | attack (1.60, 0.093) | death (2.20, 0.106) | hit (0.60, 0.044) | 0.6 s |
| `alien_bug` | Idle (1.67, 0.018) | - | Run (0.46, 0.055) | Attack_000 (0.46, 0.086) | - | - | 0.286 s |
| `roach` | ArmatureAction_002 (4.17, 0.093) | Walk (2.08, 0.091) | Walk (2.08, 0.091) | ArmatureAction (1.83, 0.158) | ArmatureAction_009 (1.83, 0.112) | - | 0.458 s |
| `grub` | - | walk-loop (1.33, 0.065) | run-loop (1.33, 0.095) | attack (0.75, 0.063) | - | - | 0.375 s |
| `raptor` | - | walk (0.87, 0.153) | run (0.60, 0.175) | attack_1 (0.53, 0.112) | - | - | 0.133 s |
| `boar` | - | walk (1.67, 0.246) | - | attack (0.79, 0.156) | - | - | 0.297 s |
| `forest_monster` | Idle (7.96, 0.042) | Walk (1.67, 0.083) | - | Attack (1.25, 0.097) | Dying (1.46, 0.184) | - | 0.625 s |
| `giant_mutant` | idle (4.00, 0.018) | - | Giant Run (1.71, 0.130) | Left Punch (1.96, 0.185) | Death (2.96, 0.298) | - | 1.958 s |
| `wolf_mutant` | - | g1/walk (1.43, 0.079) | - | g2/attack (2.67, 0.165) | - | - | 1.333 s |
| `grey_a` | Alien_Idle (4.17, 0.006) | Alien_Walk (1.04, 0.058) | Alien_Run (0.88, 0.232) | Alien_Punch (0.92, 0.113) | Alien_Death (2.29, 0.273) | - | 0.344 s |
| `grey_b` | Idle (1.00, 0.012) | Walk (1.00, 0.095) | Run (0.54, 0.154) | Punch (0.83, 0.097) | Death (0.75, 0.133) | HitReact (0.58, 0.033) | 0.417 s |
| `blob_alien` | Idle (2.00, 0.002) | Walk (0.42, 0.011) | - | Bite_Front (0.38, 0.012) | - | HitRecieve (0.29, 0.011) | 0.188 s |
| `enemy_large` | Idle (1.00, 0.014) | Walk (1.00, 0.076) | Run (0.54, 0.167) | Punch (0.83, 0.142) | Death (0.75, 0.168) | HitReact (0.58, 0.066) | 0.417 s |
| `enemy_flying` | Flying_Idle (1.17, 0.002) | - | - | Punch (1.17, 0.016) | Death (0.67, 0.048) | HitReact (0.46, 0.016) | 0.292 s |
| `qspider` | Spider_Idle (4.17, 0.015) | Spider_Walk (0.83, 0.080) | - | Spider_Attack (0.75, 0.045) | Spider_Death (1.04, 0.121) | - | 0.469 s |
| `qwasp` | - | - | Wasp_Flying (1.50, 0.049) | Wasp_Attack (0.75, 0.145) | Wasp_Death (0.75, 0.103) | - | 0.375 s |
| `tentacle` | TentacleArmatur (3.33, 0.046) | - | - | TentacleArma (1.00, 0.119) | - | - | 0.5 s |
| `squidle` | Flying_Idle (1.17, 0.083) | - | Fast_Flying (0.83, 0.079) | Punch (1.17, 0.090) | Death (0.67, 0.100) | HitReact (0.46, 0.081) | 0.292 s |
| `hywirl` | Flying_Idle (1.17, 0.023) | - | Fast_Flying (0.83, 0.034) | Punch (1.17, 0.086) | Death (0.67, 0.140) | HitReact (0.46, 0.035) | 0.292 s |
| `um_ghost` | Flying_Idle (1.17, 0.026) | - | Fast_Flying (0.83, 0.038) | Punch (1.17, 0.085) | Death (0.67, 0.131) | HitReact (0.46, 0.037) | 0.292 s |
| `armabee_evo` | Flying_Idle (1.17, 0.063) | - | Fast_Flying (0.83, 0.062) | Punch (1.17, 0.063) | Death (0.67, 0.059) | HitReact (0.46, 0.061) | 0.292 s |
| `dragon_evo` | Flying_Idle (1.50, 0.065) | - | Fast_Flying (0.83, 0.066) | Punch (1.33, 0.081) | Death (0.67, 0.088) | HitReact (0.67, 0.065) | 0.333 s |
| `mushroom_king` | Idle (1.00, 0.014) | Walk (1.00, 0.098) | Run (0.54, 0.168) | Punch (0.83, 0.133) | Death (0.75, 0.187) | HitReact (0.58, 0.066) | 0.417 s |
| `blue_demon` | Idle (1.00, 0.014) | Walk (1.00, 0.116) | Run (0.54, 0.202) | Punch (0.83, 0.184) | Death (0.75, 0.288) | HitReact (0.58, 0.090) | 0.417 s |
| `monkroose` | Idle (1.00, 0.013) | Walk (1.00, 0.103) | Run (0.54, 0.190) | Punch (0.83, 0.131) | Death (0.75, 0.168) | HitReact (0.58, 0.056) | 0.417 s |
| `bot_small` | Idle (1.88, 0.043) | Walk (1.67, 0.089) | Run (0.62, 0.102) | Attack (1.67, 0.048) | Death (0.79, 0.094) | - | 0.417 s |
| `bot_legs` | Idle (1.88, 0.040) | Walk (1.67, 0.088) | Run (0.62, 0.106) | Attack (1.67, 0.052) | Death (0.79, 0.105) | - | 0.417 s |
| `bot_large` | Idle (1.50, 0.035) | Walk (1.33, 0.084) | Run (0.67, 0.104) | Attack (1.33, 0.043) | Death (0.62, 0.107) | - | 0.333 s |
| `bot_flyer` | Idle (1.50, 0.010) | Walk (1.17, 0.038) | Run (0.67, 0.038) | Attack (0.75, 0.153) | Dead (0.33, 0.271) | - | 0.375 s |
| `mech` | Idle (3.33, 0.047) | Walk (0.83, 0.180) | Run (0.83, 0.262) | Shoot_Big (0.38, 0.078) | Death (0.54, 0.181) | HitRecieve_1 (0.50, 0.025) | 0.047 s |
| `eye_drone` | Idle (3.33, 0.006) | - | - | Attack (0.60, 0.038) | - | Hit (0.27, 0.000) | 0.225 s |
| `quad_shell` | Idle (2.67, 0.029) | Walk (1.00, 0.147) | Run (0.67, 0.153) | Attack (0.33, 0.056) | - | Hit (0.23, 0.043) | 0.083 s |
| `trilobite` | Idle (3.33, 0.022) | Walk (1.67, 0.061) | Run (0.83, 0.070) | Attack (0.27, 0.038) | - | Hit (0.27, 0.027) | 0.067 s |
| `hazmat` | Idle (1.67, 0.007) | Walk (1.00, 0.044) | Run (0.71, 0.066) | Punch (0.83, 0.094) | Death (0.75, 0.359) | HitReact (0.42, 0.087) | 0.417 s |
| `astronaut` | Idle (1.67, 0.005) | Walk (1.33, 0.070) | Run (0.79, 0.102) | Punch_Left (0.83, 0.098) | Death (1.04, 0.222) | HitRecieve (0.54, 0.033) | 0.417 s |
| `zombie_runner` | Zombie Idle (5.00, 0.013) | Zombie Shamble (2.00, 0.025) | - | Zombie Attack (1.60, 0.175) | - | - | 0.8 s |
| `zombie_brute` | Zombie Idle (5.00, 0.018) | Zombie Shamble (2.00, 0.032) | - | Zombie Attack (1.60, 0.097) | - | - | 0.8 s |
| `zombie_bloater` | Zombie Idle (5.00, 0.015) | Zombie Shamble (2.00, 0.029) | - | Zombie Attack (1.60, 0.087) | - | - | 0.8 s |
| `lbl_zombie` | idle (2.04, 0.008) | walk (1.04, 0.024) | - | attack (1.04, 0.144) | - | - | 0.521 s |
| `lbl_dog` | idle (2.04, 0.008) | walk (1.04, 0.087) | - | attack (1.04, 0.315) | - | - | 0.521 s |
| `alien_soldier` | g1/idle (5.00, 0.017) | g1/walk (2.00, 0.032) | - | g1/attack (1.60, 0.146) | - | - | 0.8 s |
| `alien_enforcer` | g1/idle (5.00, 0.015) | g1/walk (2.00, 0.032) | - | g1/attack (1.60, 0.148) | - | - | 0.8 s |
| `alien_astronaut` | g1/idle (5.00, 0.013) | g1/walk (2.00, 0.035) | - | g1/attack (1.60, 0.104) | - | - | 0.8 s |
| `suture` | g0/idle (2.50, 0.006) | g0/walk (1.33, 0.038) | g0/run (0.67, 0.095) | g0/attack (1.00, 0.059) | g0/death (2.40, 0.153) | g0/hit (0.33, 0.023) | 0.25 s |
| `pf_mantis` | Idle (1.69, 0.008) | Walk (0.95, 0.024) | Run (0.47, 0.030) | Attack (0.64, 0.096) | Death (1.08, 0.217) | Hit (0.47, 0.112) | 0.4 s |
| `pf_chitin` | Idle (3.04, 0.005) | Walk (1.61, 0.025) | Run (0.96, 0.026) | Attack (1.26, 0.094) | Death (1.74, 0.214) | Hit (0.74, 0.047) | 0.472 s |
| `pf_kraken` | Idle (2.40, 0.030) | Walk (1.28, 0.057) | Run (0.88, 0.075) | Attack (1.04, 0.057) | Death (1.44, 0.298) | Hit (0.64, 0.064) | 0.39 s |
| `codersan` | - | - | - | - | - | - | - |
| `octaminator` | - | walk (1.67, 0.012) | - | - | - | - | - |
| `grey_retro` | - | - | - | - | - | - | - |
| `egg` | - | - | - | - | - | - | - |
| `spider_demon` | - | - | - | - | - | - | - |

## Problems seen in playback

| Model | Finding |
|---|---|
| `wolf_mutant` | The walk has root motion (travels about two thirds of the body length per loop). Strip it before use. |
| `roach` | The walk drifts a little; its loop does not close exactly. |
| `raptor` | Walk and run are subtle from the front. |
| `blob_alien`, `enemy_flying` | A clip only tips or bobs the whole model. Unmapped in the manifest. |
| `codersan` | Its two clips do not move the mesh and one texture is missing from the download. |
| `octaminator` | One weak walk clip; no textures after conversion. |
| `grey_retro`, `egg`, `spider_demon` | Load plain white (textures not carried over). Static. |
| `boar`, `qwasp` | Face the wrong way as authored; `yaw` in the manifest turns them. |

## Conversions

`.blend` sources were converted with a portable Blender 5.2 (since deleted) into
`_converted/` beside the originals; originals were not modified. Materials were rebuilt because pre-2.8 Blender
materials otherwise export white. Rig control shapes were removed. GLB sources were not converted.

## Borrowed animation

- `suture`: ships with no clips. Its rig is the Universal Animation Library skeleton, so UAL1 and UAL2 clips apply
  by bone name with no retargeting.
- `alien_soldier`, `alien_enforcer`, `alien_astronaut`: Polyy zombie clips on the Polyy alien skeleton (same 52 bones).
- `wolf_mutant`: clips from its own separate FBX files.
- UAL does **not** fit the Polyy or Quaternius rigs by name; those need real retargeting.
