# Living worlds and vehicle work

This report covers the work integrated from the December 2026 living-world and graphical drafts. The playable map roster is maintained in `map_catalog.gd`. Vehicle maps are Stone Quarry, Dustbowl Divide, Lowline, Blackwater Lock and Vice District. The captures in `captures/` were recorded at 1280 × 720 with the Compatibility renderer. The Dustbowl time-of-day images use fixed diagnostic cameras. The bar and canteen images were captured during integration before the final merge with the port aliens.

## What changed

- Dustbowl has a 20-minute configurable sky cycle, with a bright day, sunset, stars at night, and match-clock timing for connected players. `dusttime <seconds|live>` in the console previews lighting locally. The port includes a marked landing apron, a static freighter, workshop and market counters, a lower service area, and three 56-square-metre bars. Staff, seated drinkers, traders and scrappers use the civilian damage and reaction system.
- Lowline has a staffed canteen and cellar connected to a two-stop underground shuttle. Patrons use shared seated poses. The shuttle moves its doors and carries players between stops.
- Stone Quarry has workers, a tool station, furnished quarters and a canteen in existing workshop spaces. Blackwater has pump operators, a maintenance bench and a lockside dining room. Vice clubs have seated patrons.
- Both vehicle types use the same 6.6-second default flight reserve. Hold right mouse to fly, use jump or crouch for ascent or descent, and hold both altitude controls to drift in flight. On the ground, jump or crouch initiates a drift. The most recent merged handling values give cars a 44 m/s normal top speed and bikes 50 m/s. Boost limits are 80 and 90 m/s respectively. Those values are tuned by the vehicle specification in `arena_vehicles.gd`.
- Static batching excludes moving civilian and train meshes. The Lowline shuttle, its doors and its passengers remain live objects.

## Verification

The arena geometry check passed 153 checks. The vehicle physics check passed 78 checks, including takeoff, descent and airborne drift for the bike. The vehicle riding check passed 49 checks after recording a bot's entire vehicle journey. A separate control test passed ascent, descent and airborne drift for both vehicles using the actual game inputs. The Lowline shuttle test walked a player aboard, carried them to the other stop, walked them out, and changed maps without leaving the train behind. The Dustbowl clock check passed four checks. The port check found three bars and 25 residents and verified clear doorway rays and entrance heights. Menu, character, pickup and weapon checks passed 123, 95, 39, 25 and 63 checks respectively. The user reported that multiplayer worked in their earlier test. The newly combined content has not had a separate two-machine playtest.

The user asked to skip further ramp and stair checks. No full-suite pass is claimed. A previous full run reported a Salvage Yard flight and a Dustbowl cave flight blocked. Work on those specific issues began before that instruction. No final claim is made for the complete ramp suite.

## Performance

Windowed diagnostic runs used the RX 6600 at 1920 × 1080, High preset, three bots and uncapped frame rate. They are short moving-camera samples. Draw calls and video memory vary with the camera and the number of residents in range. Before numbers are from `c7dab9e`; the initial after numbers preceded integration of `5f3b290`, which also changed vehicles and added port residents. These are useful signals rather than a final controlled comparison of identical source trees.

| Map | Before median / p95 ms | Initial after median / p95 ms |
| --- | --- | --- |
| Stone Quarry | 2.63 / 7.11 | 2.32 / 9.89 |
| Dustbowl Divide | 2.20 / 5.14 | 2.14 / 5.12 |
| Lowline | 1.93 / 3.29 | 2.19 / 4.25 |
| Blackwater Lock | 1.76 / 3.54 | 1.67 / 3.31 |
| Vice District | 5.17 / 11.07 | 5.53 / 11.08 |

Quarry and Lowline p95 rose in this short sample. A Quarry baseline repeat reached 11.87 ms p95, showing considerable variation between runs. The target is not established by these samples alone and populated scenes need longer profiling.

## Remaining work

The port freighter and counters are environmental objects without trading, refuelling or spacecraft systems. The three bars share an underlying building plan, although their fixtures differ. The broader settlement still needs more distinct homes, repair crews, ambient sound, hidden passages and operational services. Lowline's apartment blocks and most shops remain sealed. Quarry and Blackwater need more accessible facilities and transport. Vice has existing venues and transit but its larger casino and nightclub still need fuller civilian routines. Civilian paths are authored short routes, not general navigation through every interior. The sky cycle's duration is configurable in the script rather than through a settings menu. Comfortable camera controls, full hands-on driving assessment and a two-machine test of the combined update remain open.

The Deck 16 conversion under `ut99_imported` is from a local Unreal Tournament installation. Its provenance file states that the converted assets are for local testing and must not be redistributed. The game's other generated additions use existing procedural meshes and materials. Local music is supplied separately from the repository.
