# Unreal Engine 5 rebuild

## Studio-first presentation
The default screen is a full-screen live 3D studio with a compact Play, Options, Extras, Quit menu. Edition selection is a separate overlay; settings and character creation are not displayed on the main screen. Hide menus during play. Keep question and answer HUD in the lower third; use physical studio displays for scores and clocks. Preserve UK, GSN, ABC and BTC branding and rules. Use a wide establishing camera, host camera, contestant camera, table camera and entrance camera. Adapt The Hunt architecture only after inspecting its actual source assets.

## Migration boundaries
New UE5 project, separate from playable Godot fallback. Port rules and AI rather than the old UI. Preserve custom cast, unlocks and random Chaser rotation. Integrate The Trivia API asynchronously with persistent question history and offline fallback; confirm licensing before distribution. Realistic official host and Chaser likenesses require suitable assets and applicable permissions.

## Acceptance gates
1. Native Unreal project opens and packages.
2. Studio visible without menu obstruction; edition selection and settings work.
3. One complete UK game playable, then GSN, ABC and BTC.
4. Character rigs, entrance animation, cameras and live studio displays.
5. Online trivia and offline fallback tested.

This is a design specification, not an implemented or compiled Unreal project.
