# Project Design

Version: 1
Direction: custom
References: none

## Palette

Use blue graphite for the scene and panels, ivory for readable text, amber for flow and review emphasis, and soft phosphor green for controls. Let the pinball-terminal reference guide accents, edge lines and small indicator glows. Avoid a broad neon cast. Preserve natural differences in the sourced textures. Change scene lighting and interface accents independently of the texture bytes. Use visible text, outline types and focus rings alongside color.

## Typography

Use the existing Chakra Petch for headings, Inter for controls and reading, and JetBrains Mono for command and artifact labels. Use system fallbacks offline. Present body names alongside the workflow role or command. Give the largest type to the active body and its role.

## Layout

Use the executable Star Map at af54ab01 as the dominant reference. Preserve its central scene, lane dock, original controls and layout, breadcrumbs, details panel, terminal and List. The WebGL concept adds inspection details and a Guided tour alongside Improve tour within the original component system. Let the action row wrap on narrow screens. In the details panel, order the body and workflow role, the mapping rationale, related skills or actions, then optional imagery and files. Start narrow screens in the List view, where the same names, reasons and actions are available. Photos keep their source aspect ratio and reserve space during loading.

## Motion

Keep pan, orbit, zoom and focus transitions. Use transition cues to communicate a change from overview to inspection. Returning from a moon or shortcut restores the previous zoom and orientation. Pause the guided Tour at review and default it to manual progression under reduced motion. Let orbiting worlds drift slowly in Explore and freeze their positions during focus, inspection or either Tour. A manual pause and reduced motion freeze orbital position without a jump on return. In reduced-motion mode, navigate instantly, keep world positions stable, and pause idle rotation and orbit effects. Pressing Escape closes image inspection in place and restores focus before returning to the wider map.

## Accessibility

Use visible text labels, keyboard-focusable controls, accurate accessible names and a stable reading order. In 3D labels and the List, use a solid circle and “Natural moon”, a dashed circle and “Borrowed moon”, or an arrow or diamond and “Shortcut”. Show the real parent and its body kind, the map host for borrowed moons, and the exact destination for shortcuts. Preserve these text distinctions at 390 px. Labels wrap and controls remain keyboard reachable. The Dysnomia card uses dedicated review blocks in reading order. Every block spans the useful panel width at desktop and 390 px. Keep this layout separate from the numbered lane grid. Default to thin route arrows with discreet tips and reveal local inputs or outputs as a user focuses a target. Support the complete journey in the List view with no WebGL or image downloads. Photos have descriptive alternative text and visible credit. Missing media leaves the underlying workflow actions usable.

## 3D Intent

Do not use 3D generation or img2threejs sculpting for this viewer. Apply projection-verified raster textures and custom shaders to the existing Three.js sphere and ring meshes. The map teaches workflow order and uses stylized distances and placements. Jupiter, Europa and Saturn receive projection-verified material maps for inspection, with procedural materials immediately available. Keep the gas giants' cloud layers and Europa's weak limb physically distinct. Use the approved concept to assess readable labels, scale, separation and selected-body detail.

## Custom Brief

This brief applies to the Star Map in `docs/map/` and is proposed for approval with the concept named in the feature spec. The visual plan and recap keep the separate jplugin plan theme in `design/plan-theme/DESIGN.md`. The WebGL concept runs the original layout and renderer with a snapshot of real repository data and embeds the demonstration textures. The earlier CSS Atlas is preserved only as a rejected design direction. Production asset and projection requirements are in the feature spec.
