# MUPZO STUDIOS — WILDLANDS

Mobile-first 2D exploration and survival adventure built with **Godot 4.7.2**.

## Current web build

The site is built from the Godot 0.6.1 source bundle plus the tracked **0.6.2 fixes** in `overrides/`. GitHub Actions applies the patch, runs the headless Godot validation and QA smoke tests, exports the mobile-friendly single-threaded Web build, then deploys GitHub Pages.

### GitHub Pages

Pages must use **Build and deployment → Source → GitHub Actions**:

https://github.com/TasoMoree/wildlands-web/settings/pages

Game URL:

https://tasomoree.github.io/wildlands-web/

### Build and QA

- Godot 4.7.2 headless project import.
- Automated gameplay checks: spawn shield, camp safe zone, wolves, boss safety and combat outside protected areas.
- Web export checks: HTML, JavaScript, WASM and PCK outputs.
- Post-deployment HTTP smoke check.

## 0.6.2 fixes

- 20-second spawn protection after entering the world.
- Permanent camp safe zone with wolf repulsion and boss attack prevention.
- Safari page-scroll and gesture lock while using the joystick.
- Larger prewarm/culling margins for nearby world objects.
- Boss HUD only appears at close range.
- Frame-rate-independent camera smoothing.

**Still requires physical iPhone validation:** touch response, page scrolling, orientation changes, long-session performance and save/restore. The current sprite art set also still needs a dedicated visual-style replacement pass; this release does not claim that issue is fully solved.

© MUPZO STUDIOS
