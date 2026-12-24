# Changelog

All notable changes to this project are documented here. Versions follow [semver](https://semver.org/).

## [Unreleased]
### Added
- Export presets (Windows, Linux) and [docs/export.md](docs/export.md): the exported showcase passes `--check 480` on
  Windows and Linux with the add-ons' release zips and the terrain package next to the executable.

- Date and time: the sun and the moon stand where they do over Istanbul for any date from 1950 to 2050, with dusk, stars,
  the phase of the moon and city lights (these need a godot-geo newer than 0.3.1). `T` opens the controls; `--time`.
- Weather: clouds, fog, rain, snow, and the wind the UAV flies in. Real weather comes from the METAR (now) and TAF
  (the next day or so) of Istanbul Sabiha Gökçen, or `--station`; `L` sets the present time with it, `--live`,
  `--weather`, `--metar`. The network is used only then; without it there are seven kinds of weather to choose from.
- `tests/test_conditions.gd`: positions against PyEphem, reading of reports.

### Fixed
- The UAV does not run out of fuel: the showcase can stay open for hours.
- A replayed UAV (or one of another showcase on the network) is drawn as the UAV, not as a large jet.
- The follow camera could lose a fast target from a close view (its lag grew with speed and time scale).
- The add-on check of `demo/main.tscn` saw no script add-on in an exported game (scripts are remapped there).

### Changed
- New look: a sky with clouds, haze, ambient occlusion and warmer light; detailed models for the UAV, the vehicles and
  the patrol boat in their own paint; the camera is closer to the UAV and looks at land units from a side where no
  building hides them.
- An instrument panel (airspeed, altitude, height above ground, heading, route progress), a line for the air defence
  post's view of the UAV and a status strip replace the text in the corner. The data credits take one line; `C` shows
  them in full.
- The viewshed is one light colour with an outline, only where the UAV would be seen and not on the sea.
- The map keeps to the area the terrain covers and fits its content again when it changes size.
- The 60 km terrain package is used when it is installed (before: only with `--terrain 60km`).
- The tactical map shows the terrain's satellite picture, with the water coloured from the package's mask, under the
  symbols (with a godot-milsymbol that has background images; plain as before with 0.1.0).
- The UAV flies godot-jsbsim's own `TUAV` model, drawn at its size, when the installed godot-jsbsim has it, else the
  J3Cub as before.
- Scenario positions (units, UAV route and start, air defence post, control measures) are WGS84 latitude /
  longitude in `demo/scenario.gd`, converted with the loaded terrain package (`ShowcaseScenario.scene_point()`), so
  another package of the area needs no manual conversion.

## [0.1.0] - 2026-11-08
First release. Tested with godot-dis, godot-geo, godot-jsbsim and godot-milsymbol 0.1.0 (pinned in `addons.json`)
and Godot 4.7.2 on Windows 11 and Ubuntu 24.04.

### Added
- Showcase scene `demo/showcase.tscn` (opened by `demo/main.tscn`, which checks the add-ons first) in Üsküdar,
  Istanbul, on the godot-geo package `uskudar_10km` (or `uskudar`, 60 km, with `--terrain 60km`) with buildings,
  trees, roads and water:
  - a UAV-like aircraft (godot-jsbsim J3Cub flight model, `JSBSimAutopilot`) flies a six-waypoint loop over the
    Bosphorus and the Çamlıca hills, each waypoint 180 m above the highest building, tree or ground on its leg;
  - the UAV, land units driving on streets of the package's road layer and a patrol boat on the sea surface are
    published on DIS (godot-dis, multicast 239.1.2.3, exercise 1);
  - a `TacticalMap2D` panel shows their MIL-STD-2525D symbols and six control measures (godot-milsymbol);
  - an opposing air defence post keeps a line of sight on the UAV (terrain, buildings and tree crowns block; worker
    threads) and shows its viewshed (godot-geo);
  - DIS traffic is recorded and played back (godot-dis `DisRecorder` / `DisPlayer`).
  Units, post and exercise are imaginary and placed away from military areas.
- Command line options `--port`, `--terrain`, `--no-layers`, `--no-vsync`, `--time-scale`, `--record`, `--replay`,
  `--viewshed`, `--seconds`, `--screenshot`, `--tour`, `--capture`, and a headless self-test `--check N` (flight,
  waypoints, clearance above terrain, buildings and trees, DIS publishing, unit heights, line of sight and viewshed,
  map, recording and playback) with a JSON report and exit code. Frame times are printed at the end of a run.
- `addons.json` and `tools/fetch_addons.py`: download the pinned add-on release zips and the terrain package
  (cached, checksums, `--mirror`, `--all` for the 60 km package, safe unpacking); `tools/link_addons.py` links the
  sibling repositories for development; `docs/addons.md` explains both ways and why not git submodules.
- Tools for laying out a scenario: `tools/latlon.gd` (latitude / longitude to scene metres and back),
  `tools/probe_heights.gd`, `tools/probe_route.gd` (route exposure, scan for post positions).
- `docs/getting-started.md`, `docs/media.md`; `tools/make_media.py` makes the tour animation (a release asset) and
  the 1280 × 640 social preview image from `--tour --capture` frames.
- The scene shows the data notices of the terrain package (Copernicus DEM and Sentinel-2, OpenStreetMap / Overture
  Maps, ESA WorldCover, ETH canopy height, GHSL) and of SISO-REF-010, milsymbol and JSBSim; the screen shows Godot
  paths or file names only, never local folders.

[Unreleased]: https://github.com/godot-sac/godot-sim-demo/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/godot-sac/godot-sim-demo/releases/tag/v0.1.0
