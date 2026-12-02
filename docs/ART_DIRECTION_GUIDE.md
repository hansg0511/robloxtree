# Roblox Tree — Art Direction Guide

Status: **Current visual checkpoint, 2026-12-02.** Read this before designing any environment, tree, prop, or asset. Intended primarily for LLMs and development agents. This supersedes earlier strict brick-only and World 1 cubic-foliage rules; it does not authorize changes to existing production assets or gameplay.

## 1. North star

**A colourful stylized low-poly fantasy world with chunky, toy-like terrain, simple geometric trees, curated colours and intentional playful/brainrot-lite elements.**

The highest priority is cohesion: everything should look as though it belongs to the same game. Shape uniformity is not required. Cubic foliage, faceted cliffs, spherical leaf clusters and twisted trunks can coexist when their visual abstraction, proportions, edge treatment, materials, palette and lighting agree. Never introduce an asset that looks like a realistic object transplanted into a cartoon.

The game is a satisfying chopping/forging progression game, not a realistic lumber simulator or a pure meme game. Keep it inviting to children, readable in motion, expressive and visually rewarding.

## Current art direction and comparison workflow — 2026-12-02

**Keep two parallel visual directions until the user makes a final choice.** Forest C (classic studded brick) and Forest D (stylized mesh) are the primary paired Sapwood comparison scenes. Forest A/B are retired from active generation and navigation; their historical source remains available. Do not change gameplay assets as part of a gallery experiment. Design common geometry where practical; create distinct surface treatments and adjust composition where needed. Compare at normal player camera scale, with matching lighting, placement and viewpoint. Do not infer a final selection from approval of an individual asset.

User feedback: C is attractive with comparatively little effort but can look too LEGO-like; D is currently preferred as the potential route to a more polished game, although it can feel too clean/plain. This is a leaning, not a final decision. Aim for coherent, restrained detail rather than either indiscriminate studs or excessive environmental clutter. Trees and axes are the visual attractions. The reference chopping game demonstrates that complex silhouettes can coexist with simple brick surfaces, softer colours and sparse decoration. Tree identity may come from trunks, branching structure, roots and foliage arrangement, not just canopy colour/shape; mutations can affect geometry as well as colour and effects. Do not copy reference assets literally.

### Current Sapwood comparisons (world layout v56 / gallery schema 10)

- **C — brick:** current Sapwood field layout, green studded checkerboard, golden studded path, flat studded brown perimeter walls (12 studs plus 1.5-stud turf cap) with a pixelated hanging grass edge. Walls are acceptable; no need for giant decorative trees or elaborate cliff shapes. Keep sky visible. Some non-brick props may be acceptable if cohesive; do not force studs onto irregular rocks where they distort. Dirt path could use more intentional texture/variation; not yet implemented.
- **D — mesh:** isolated copy of Sapwood foreground (156 × 126 studs, same tree positions, stepped platforms, props, textured ground and curved trail). Unlike the earlier clone-only attempt, D now generates four continuous low faceted cliff runs, roughly 11–20 studs high, with beveled grass caps, an extended textured foundation and invisible safety collision. Open front and rear route remain visually open. Native wall fallback if mesh creation fails. No gameplay Guardian or neighbouring forests. User confirmed lowered cliffs helped and D looks clean, but wants intentional surface richness. Unify soil and grass colour families across platforms and cliffs; modest lighter/less saturated distant tones are fine, strong unrelated browns are not. Clean exposed ground gaps, intersections and disconnected grass patches before production integration; no realistic rock grain. Actual live Sapwood mesh trial is still v56 with older collision envelopes and native fallback; do not confuse its geometry with D's local perimeter.
- **Lighting:** bright, soft, readable daylight and restrained shadows; softer palette rather than simply increasing saturation. Retired lighting-comparison menu/scenes stay retired. Exact settings from reference screenshots unknown. No additional global lighting change approved in this checkpoint.
- **Fallen logs in C:** two roadside comparison models, one original textured source and one intended studded copy. Existing implementation attempts mesh-surface sampling, but user observed a substitute native log (fallback). This is **not** a successful same-mesh stud comparison. Preserve original geometry, size and proportions; try UV stud texture on the existing mesh if feasible, or disclose permission/UV limitations and retain the original. Do not silently replace it with another model. Original textured log can fit the brick world; final treatment undecided.

### Approved chamfered Sapwood test

User visually approved chamfered tree shapes in the paired gallery study; keep the exact original tree proportions, trunk segments and foliage arrangement for this test. `DevGallery/ChamferedSapwoodStudy.luau` creates actual beveled cuboid meshes for one existing tree near each entrance; remaining trees unchanged. Trunk chamfers are small, foliage chamfers moderate, not rounded/inflatable. Use this reusable approach for appropriate cuboids in both directions, not an automatic conversion of every asset.

- C: match classic Roblox native Studs/Inlet appearance as closely as practical in spacing, square proportions, regular alignment and apparent depth. Use deliberate face-level mix, not random noise. Current study uses geometric raised studs/recessed inlets at approximately 1-stud pitch, shallow relief; trunk side pairs alternate, canopy tops/one side pair raised, other side pair recessed, underside smooth. Chamfers themselves always clean. Earlier faint baked atlas was rejected because texture disappeared from visible faces. Latest relief is an approximation of native surfaces, not pixel-perfect calibration; retain user-approved chamfers and refine stud/inlet consistency against native reference blocks if needed. Keep mesh complexity bounded; optimize/benchmark before scaling to whole forests.
- D: identical chamfered core geometry with matte clean faces; investigate restrained stylized surface detail where it improves readability and cohesion.
- No new visible SmoothPlastic, realistic grain, or unapproved gameplay changes. If mesh generation fails retain original tree and report warning, never substitute unrelated geometry. User approved the look, not full production readiness; collision, replication and performance validation still pending.

### Next environment study — Forest 2 (Bamboo), recommended

Move on to Bamboo rather than indefinitely polishing Sapwood. Preserve the current Sapwood C/D studies as references. Next proposed work: paired isolated Bamboo scenes based on existing Forest2 layout and species, sharing tree placements/scale and camera comparison. Establish its distinct silhouette, density, palette and terrain composition without merely recolouring Sapwood. Bamboo should read as bamboo through segmented stalks, grouped stems and leaf structure; assess existing species geometry before changing it. Use low/simple boundary walls in brick version and coherent faceted terrain in mesh version; carry over the approved chamfer language where it makes sense. Keep ordinary chopping areas flat, paths clear and decoration sparse/intentional. Review the two Bamboo scenes, then Forest 3 Oak, before selecting a final art direction and integrating assets into gameplay. This is a recommended next study, not yet implemented or a locked Bamboo design. No economy, species stats, unlocks or pacing changes.

### Bamboo comparison — source pass (gallery schema 12)

Both `BAMBOO · BRICK` and `BAMBOO · MESH` now build from `DevGallery/BambooForestStudy.luau`. They share the configured Forest2 110 × 104 field, twelve existing tree positions, deterministic five-stalk clumps, taller segmented stalks with upper angular leaf sprays, six smaller border clumps, sparse shoots and flat stones, a 14-stud gently curved sandy route, and identical landing/focus. Palette proposal: jade foliage, yellow-green stems, muted warm soil and cooler green grass. Brick uses native stud/inlet faces on stalks, top studs on leaves/checkerboard floor and low rectangular studded walls. Mesh uses matte geometric trees, cartoon grass, baked dirt trail and continuous low faceted cliff runs with Bamboo-specific colours; native fallback retained. Both have continuous collision floors and invisible safety barriers. Tree shapes remain native cuboids in this first composition pass; approved Sapwood chamfer study is a reference, not yet applied across Bamboo. No live Forest2, Sapwood C/D, gameplay stats or progression changes. Review composition, relative tree height/density, colours, native stud appearance, cliff joins, collision and performance in Studio before approving assets or extending chamfers. Gallery source implemented, runtime not verified.

**2026-12-02 update:** Bamboo Brick must use the exact saturated Sapwood C checkerboard greens (RGB 124,211,55 and 136,221,66), not the pale mesh-floor palette. Bamboo Mesh remains unchanged. Active gallery contains only Sapwood C/D and Bamboo Brick/Mesh; A/B are no longer built or listed. Gallery schema 12. Historical A/B references below are provenance, not instructions to restore them.

### Chamfer standard and Bamboo dressing — latest checkpoint (gallery schema 13)

User prefers Bamboo Mesh in the current comparison: stalk/leaf silhouette and textured terrain offer sufficient detail where Sapwood Mesh can feel too plain; both Bamboo versions still need dressing. This is species-specific feedback and further evidence toward mesh, not a final choice of the entire game's art direction. Prioritize actual silhouette, composition and controlled detail over adding studs everywhere or decorative clutter.

**Tree edge standard: all appropriate cuboid tree geometry must be chamfered.** The approved Sapwood bevel proportions remain the baseline; adapt bevel widths to stalk diameter, thin leaves, node rings and small branches. For brick retain classic studs/inlets on primary surfaces with smooth bevels, and leave small nodes/branches clean. Mesh uses matching chamfered geometry and matte surfaces. Apply to future trees (including Oak), preserve distinctive forms and original dimensions, and do not bevel already-sculpted shapes blindly. All current Sapwood C/D trees and all Bamboo clumps (12 main and 6 border per scene) now use the shared chamfer generator in the gallery, with scene-local baked mesh templates and exact size/position restoration. Native fallback if generation/cloning fails, explicit ChamferedTreeCount/Status and Bamboo decorative tree counts; runtime/mesh budget verification remains necessary. This is not a production migration: live harvest sections, dropped logs and Grove visuals must be updated coherently in a separate integration pass.

Bamboo dressing pass is shared and seeded: up to 12 low bushes, 22 varied-height grass clusters, 4 fallen segmented bamboo poles and 12 leaf-litter patches per scene, placed around path shoulders and perimeter with clearance from trail, trees and other accents. Existing shoots/stones and grass palettes remain. No extra rivers, obstructive elevation or unrelated theme props. Inspect density and chamfer quality in Studio; then proceed to paired Forest 3 Oak unless further Bamboo revisions are needed. Improve Sapwood detail later without compromising its simple starter-forest identity.

Historical notes below are retained for provenance; this current checkpoint supersedes conflicting visual experiment descriptions.

## 2. Visual grammar

| Aspect | Prefer | Avoid |
|---|---|---|
| Geometry | Chunky, exaggerated, simple shapes; cubes, cuboids, rounded clusters, tapered or angular forms, low-poly sculpted meshes | Enforced brick-only construction, realistic anatomy, intricate silhouettes, excessive tiny details |
| Edges | Deliberate facets and restrained bevels where appropriate; compatible edge treatment across assets | A jarring mixture of harsh primitives, photoreal sculpting and glossy smooth assets |
| Materials | Clean flat or lightly shaded colours, stylized material separation, restrained texture detail, matte/toy-like finish | Photogrammetry, gritty rock, photoreal bark or water, noisy textures, uncurated asset-pack looks |
| Palette | Bright, readable, intentional species/biome palettes; meaningful hue and value contrast between grass, foliage, trunks and props | Identical green/brown palettes across all forests, muddy tones, arbitrary rainbow treatment everywhere |
| Lighting | Friendly clear daylight, readable shadows, enough depth to show forms; controlled local mood variations | Heavy cinematic realism, overly dark scenes, lighting that obscures gameplay |
| Proportions | Exaggerated, playful, distinct silhouettes at normal player camera scale | Unreadably small details, oversized scenery that blocks navigation or consumes future-world spectacle |

**Hard material rule (2026-12-01): Do not use `Enum.Material.SmoothPlastic` on any new or revised visible asset anywhere in the game.** This applies to terrain, paths, trees, foliage, rocks, props, and other visible geometry across all worlds. Prefer matte, non-metallic materials or a controlled matte SurfaceAppearance (high roughness, zero metalness); choose a native material only when its texture is consistent with our stylized art direction. Do not mistake `Reflectance = 0` alone for removal of specular highlights. Invisible collision/helper parts are visually irrelevant, but do not introduce SmoothPlastic for them either. Existing SmoothPlastic usages are legacy exceptions pending deliberate migration and visual review; do not copy them into new work. Earlier notes below describing SmoothPlastic are historical, not permission to use it. Preserve approved cartoon grass/wood textures and palettes when migrating existing assets; do not silently change the entire world in one pass.

Use visual comparison at the same player scale and lighting when testing. Existing wood textures were liked; do not remove them simply because texture-heavy realism is discouraged. Assess actual fit first. UI/icons and effects should eventually share the same playful readability.

## 3. Terrain and environment

Use Blender-first / mesh-first stylized low-poly terrain rather than trying to sculpt complex landforms through many Roblox Studio primitive-part MCP edits. Roblox remains the gameplay engine and may use simple parts for collision, assembly, or geometry where appropriate. Blender Python and/or Blender MCP are useful for reproducible geometry and artistic iteration; the chat-generated mathematical mesh prototypes are also a valid starting point. No particular modelling tool is a hard requirement.

Aim for chunky grassy platforms, shaped cliff faces, ledges, slopes, paths, rock outcrops, and optionally ponds/streams/waterfalls. Grass caps and cliff bodies should read as distinct surfaces; irregularity should be controlled, not noisy. Use reusable flowers, mushrooms, grass tufts, rocks, fences and playful props to reinforce biome identity without clutter. Shared building blocks may be recoloured or recomposed per forest; do not simply repeat identical scenes.

Prioritize clear, sufficiently open chopping spaces, accessible paths, readable elevation changes, tree grounding and unobstructed log pickup. Prefer simple reliable collision geometry where suitable; visual mesh and physical surfaces must align. Respect server-owned forest access/Guardian gates, tree spawning, quick travel and existing world progression. Validate scale, materials, asset permissions, collision and mobile performance in Roblox before production integration.

**Current reality:** WorldLayoutConfiguration/WorldLayoutService provide flat forest footprints, paths, spawns and entrances; WorldStyleBaseline provides mesa perimeter boundaries and common surface styling; World1EnvironmentKit provides dressing. These are not a finished interior terrain architecture. Preserve production and existing Forest A/B scenes while experimenting. Do not confuse blockouts with approved finished art.

### Approved terrain refinement (2026-11-30)

Terrain Kit 03 is the preferred visual direction over Kit 01's deep cuts and Kit 02's overly smooth rectangular walls. Use broad, softly faceted outcrop-like perimeter forms with shallow relief and a simple grass cap. Avoid elaborate hills and elevation puzzles. **All ordinary forest chopping and log collection should occur on mostly flat, unobstructed ground.** Concentrate visual verticality in perimeter cliffs and decorative raised landforms. An occasional narrow, easily jumped stream or gap is acceptable when it improves composition; water is optional, not a recurring requirement. No mandatory parkour or increasingly difficult traversal as forests progress. Differentiate forests through palette, species, density, perimeter composition and props instead. Start forest composition studies with Sapwood, then Bamboo and Oak, before new species; preserve existing tree designs until assessed in context.

### Sapwood stepped perimeter — approved preview / Studio study

User approved the revised Sapwood composition: a flat chopping field surrounded by broad, accessible two-tier perimeter platforms and corner landings, with rock/prop detail and **no trees on the elevated platforms**. These ledges are optional places to explore, not just vertical walls and not required to harvest. Typical rises are about 2.2 studs per tier; keep the corridor open at both ends and preserve the existing Guardian/barrier geometry. The initial mesh preview had overlaps with some tree positions and the rear route; the Studio study moves its side tiers outward and splits the rear into two shoulders. `WorldLayout/SapwoodTerrainStudy.luau` reconstructs the approved polygon shapes as native wedge-prism layers for a no-upload, Studio-only first playtest. This is a temporary visual/collision approximation, not a final mesh import. `WorldLayoutConfiguration.STUDIO_SAPWOOD_TERRAIN_ENABLED` controls it (default true); sync and start fresh Play, visit actual Forest 1, inspect the perimeter and corner details, jump onto each tier, and confirm ordinary harvesting and route/Guardian access work unchanged. Actual Studio appearance, collision and performance remain unverified. Production and Dev Gallery are unchanged.

### Sapwood Studio feedback — 2026-11-30

**Building-block shapes approved after Studio playtest.** Keep the current stepped perimeter footprints, heights and corner forms; use them as the baseline for future forests, with composition variations as needed. Do not redesign the shapes as part of material/dressing iterations. The user found ground and tree colours too similar and requested Forest A-like texture, grass and flowers. The next Studio pass uses Forest A's lighter meadow palette, Roblox Grass material on the ground and platform caps, subtle meadow facets, and grouped three-blade grass tufts and coloured woodland blooms inspired by Forest A. Forest A's tracked generator actually uses SmoothPlastic with decorative meadow facets, so the native Grass material is an intentional experiment, not an exact texture copy. Preserve existing Sapwood tree geometry/colours and clear paths; vegetation must be non-colliding and non-queryable. Shape approval does not constitute colour, material or dressing approval; review the new appearance in Studio before extending it to other forests.

### Sapwood surface correction — 2026-12-01

The user rejected native Roblox Grass as too realistic; cartoon texture is the target. Forest B itself uses SmoothPlastic and meadow facets; the related controlled Cartoony Grass tests use texture `rbxassetid://7209230195` when the temporary sample is present. The Sapwood study now uses that recorded texture on SmoothPlastic with 30% transparency to retain the lighter ground palette, on the main floor and upward grass cap faces; it clones the sample's tiling if present, otherwise uses 8-stud tiling. Subtle organic meadow lobes remain as an asset-independent visual fallback. The grass texture's availability/permissions, appearance, and possible tile seams need Studio verification. Preserve the approved shapes, existing vegetation and tree colours/positions. No native Grass on Sapwood study surfaces. This is an appearance iteration, not final material approval.

### Approved cartoon surface and shared building kit — 2026-12-01

The user approved the cartoon surface revision as much better. Keep the existing cartoon ground texture and palette for Sapwood; use our source-built grass tufts rather than copied Forest B grass models. Mix rounded, low ellipsoidal pebbles with existing faceted rocks. The reusable live Roblox building blocks are now in [ForestBuildingKit.luau](../src/ServerScriptService/WorldLayout/ForestBuildingKit.luau): polygon terrain layers, cartoon surface application, faceted rocks, grass tufts, flowers and rounded pebbles. SapwoodTerrainStudy owns the approved layout, palette and placement rules, and consumes the kit; future forests should compose the same blocks with distinct palettes and placement. All decorative vegetation and pebbles are non-colliding/non-queryable. No change to platform geometry, existing tree or Guardian positions. Rounded pebble appearance and refactor require Studio verification. The older Python generator in tools/terrain_kit is an early mesh study, not the source of the current approved Studio geometry; later GLB prototype packages have not been committed.

### Sapwood cleanup — 2026-12-01

Use the approved cartoon texture across the entire Sapwood field with no dirt path or flat meadow lobes. Use only our source-built grass tufts, flowers, rounded pebbles and rounded boulders for local dressing; retain faceted terrain building-block shapes and elevations unchanged. The rounded boulder variant is saved in ForestBuildingKit. The Studio study suppresses both the older Forest1Shrubs group and the legacy environment kit's Forest1 dressing only when custom scene creation succeeds. Trim underlying WestFork/CorridorA slabs at the custom grass footprint and exclude overlapping legacy dirt tiles; preserve other routes, progression barriers and tree positions. No change to production or other forests. Studio appearance, tile edges and traversal still require verification.

### Sapwood grass and path correction — 2026-12-01

The user identified the bulky upright grass in the Studio screenshot as unwanted, and clarified that the plain path should remain; only the old dark overlay tiles should be removed. The previously source-built grass still used three broad Forest A-inspired wedges, not the original terrain kit's radial tuft. Replace it with a native thin-triangle-prism approximation of the original Python kit's five tapered, outward-leaning blades. Keep approved cartoon ground texture and colour, flowers, rounded rocks, boulders and terrain geometry unchanged. Restore original path slabs and full configured routes, but continue excluding legacy decorative DirtPathTile overlays within Sapwood and suppressing legacy Forest1 dressing. Studio appearance remains to be verified; the replacement is an approximation of the original grass mesh, not a literal GLB import.

### Sapwood curved trail and stone direction — 2026-12-01

User requested a gentle curved path in the spirit of the Dev Gallery trails, and rejected fully spherical rocks. The Studio path now uses a continuous source-built triangle-prism ribbon in Forest1, with the original 18-stud width, two gentle bends, and matching straight route endpoints; the old dark decorative dirt overlays remain excluded. Custom vegetation stays clear of the curve. Keep terrain shapes, grass texture, tree positions and progression unchanged. The recovered Kit 03 rock cluster has irregular softly faceted mesh shapes; review it with the user before replacing current rounded Roblox approximations. Original mesh generator v1 is tracked, but Kit 03 mesh package was only generated locally. Current rock placement is unchanged pending review. Studio path appearance and traversal require verification.

### Approved sculpted rock shapes — 2026-12-01

User approved the original Terrain Kit 03 irregular, softly faceted rock cluster and requested retaining the earlier flat rock variants as well. The shared ForestBuildingKit now contains the three source mesh ring outlines and the cluster layout, reconstructed with native thin face prisms for Studio (not an imported MeshPart). Sapwood uses those sculpted forms at its corners and low faceted stones for pebbles and accents, with no spherical rock props. Shape contours match the original mesh up to rounding; face shading and native prism seams can differ from the GLB. Future forests should reuse these approved forms with size, rotation and palette variations. Studio appearance and part count/performance still require verification; optimize to actual mesh assets before release if necessary. Terrain geometry, grass, trail and progression remain unchanged.

### Rock Kit 04b — approved shapes, revised pebbles (2026-12-01)

The user approved all eight larger Kit 04 stone shapes and requested less symmetrical pebbles. Retain those exact larger mesh shapes, with the three revised chipped asymmetric pebble silhouettes and sparse uneven scatter on the existing curved trail. No colour gradient or new path texture. Preserve earlier flat stones and some Kit 03 rock clusters. `tools/terrain_kit/generate_rocks_04.py` is the source generator; `RockKit04Data.luau` contains quantized visible mesh triangles, consumed by `ForestBuildingKit.Rock04`. Sapwood Studio uses native face-prism reconstruction rather than imported MeshParts, so seams, tiny face sizes and performance need actual Studio verification. Other forests, progression, terrain and trees are unchanged.

### Continuous textured dirt trail — 2026-12-01

User preferred picture 2: warm, subtle broad polygonal dirt texture on a continuous curved surface. Retain the approved Sapwood rocks and terrain; path pebble refinement is still pending. The offline reusable GLB/texture generator is `tools/terrain_kit/generate_dirt_path.py`. The Studio version is `WorldLayout/ContinuousDirtTrail.luau`, a configurable single closed MeshPart with a procedurally baked image using the same palette/facet scale and curve as the approved preview (not a literal import of the offline texture pixels). It uses EditableMesh/EditableImage and CreateDataModelContentAsync for session-local replicated content; no upload needed if supported. Only after successful creation does WorldLayoutService hide the old native collision ribbon and remove its decorative facets. The collision path and harvest query attributes remain intact. If creation fails, the old visible route remains and a warning plus Path.SapwoodTrailStatus=NativeFallback identify the issue; BakedMesh indicates successful creation. Studio only, version 34. Verify client rendering, UV orientation, seams at route joins and traversal in Studio; these have not been runtime tested. Allow Mesh / Image APIs under Experience Settings > Security if permissions prevent creation and the user is eligible. No production asset upload or other forest changes.

## 4. Forest identities and playful progression

Design each forest as a coherent whole: terrain silhouette and composition, ground/foliage contrast, distinctive tree shape, colour palette, prop vocabulary, density, mood and movement/chopping readability. Forests can differ considerably in colour and composition while retaining the same visual grammar. Avoid the concept-art failure mode where every biome is the same path/waterfall/green landscape with a recoloured tree.

Establish playful absurdity early, including subtle cues in the starter area, rather than suddenly introducing brainrot in a later update. Candybark is a strong early colour-pop biome: playful and slightly absurd, still recognizably part of World 1 rather than an entire candy world. Support it with coordinated ground/prop choices and coherent stylization. Named meme characters are not a requirement. Reserve more extreme themes, species and scale for later worlds.

## 5. Trees and species reference

Trees are the central gameplay subject; recognizable silhouettes and clear interaction geometry matter. Keep existing Sapwood, Bamboo and Oak as baselines until evaluated in the new environment. The old World 1 cubic-only restriction is retired: foliage may be cubic, rounded, layered or angular, and trunks may be faceted or twisted if consistent with the world. Support procedural sizing, mutations, chopping/falling, respawn and Grove growth when finalizing production species; decorative previews do not need those systems yet.

| Candidate | Visual guidance / review status |
|---|---|
| Conewood | Liked initial concept: chunky, layered conical geometric foliage. |
| Candybark | Strongly liked bright multicoloured concept; key reference for early playful identity. Distinct bark details and coordinated props; avoid merely recolouring Conewood. |
| Bubbleleaf | Initial ordinary cubic canopy rejected; use genuinely rounded/spherical leaf clusters with a distinct soft palette and silhouette. |
| Ironwood | Dark sturdy bark with subtle embedded iron-like seams/plates; avoid robot/industrial detailing unless later explicitly chosen. |
| Towerwood | Initial tall Sapwood-like concept rejected; redesign silhouette and palette, keep height within World 1 so later worlds can escalate. |
| Gnarlwood | Liked twisted, chunky trunk/roots and mossy fantasy identity; preserve its distinctive silhouette. |
| Crownwood / F10 | Initial generic concept not accepted; final species/name/design remains open. Titanwood felt too final-boss-like; reserve such spectacle for later. |

Working placement proposal, **not a locked lineup**: F1 Sapwood, F2 Bamboo, F3 Oak, F4 Conewood, F5 Candybark (~50 minutes arrival under current pacing), F6 Bubbleleaf, F7 Ironwood (Steel introduction), F8 redesigned Towerwood, F9 Gnarlwood, F10 undecided. Timing is a design target, not a gate. Do not finalize species or economy before environmental context is reviewed.

## 6. Reference anchors and interpretation

- **Actual grassy cliff prototypes A and B (GLB, chat-generated)**: user responded very positively to the low-poly direction. A is simpler; B has deeper sculpted facets and separate grass/rock meshes. Use them as modelling direction, not final terrain assets. Improve colour variation, grass edge and shape variety. Imported appearance/physics in Roblox not yet validated.
- **Conewood single-tree concept and forest concept**: liked tree silhouette; clean toy-like geometry, bright stylized composition.
- **Candybark tree and forest concepts**: strongest playful colour reference; forest should feel deliberate rather than like a rainbow tree dropped into ordinary woodland.
- **Gnarlwood tree and forest concepts**: liked distinctive twisted trunk; chunky roots, moss, warm wood. Magical set dressing is optional, not new gameplay.
- **Bubbleleaf forest concept**: soft mint/teal palette and playful atmosphere; actual round leaves are preferred over rounded cubes.
- Existing [Dev Gallery](DEV_GALLERY.md) Forest A/B and tree studies provide useful actual-build comparisons; they are not mandates to keep the old brick style. Current production flat blockouts are functional only.

Concept art is aspirational, not proof of implemented geometry. Do not copy the poster text, HUD, every waterfall or incidental prop literally. Evaluate actual meshes and in-engine scenes, not just generated pictures. Reference image binaries from the chat are not yet stored in this repository; add them under a dedicated art reference directory when available, with clear labels distinguishing concept art from actual mesh renders and Studio captures.

## 7. Ordered workflow (agreed)

1. **Building blocks first**: develop and review a reusable terrain/prop kit (grass caps, cliff bodies, ledges, slopes, rocks, paths, optional water, vegetation). Iterate on real geometry/renders; establish export/import scale, materials and collision before expanding. Do not start by building ten complete forests or committing to an elaborate terrain generator.
2. **Forests second**: assemble representative biome layouts using approved blocks. Start with a manageable Dev Gallery scene, compare Conewood and Candybark environmental identities; use placeholder/existing trees where needed for scale and colour tests. Preserve old gallery scenes and production map. Iterate on actual appearance, traversal and composition.
3. **Trees third**: finalize the species designs in their forest context, then integrate their gameplay lifecycle and material/visual variants. Do not redesign existing trees preemptively unless they clash in context.
4. After visual approval, integrate production forest content, Guardians/World Boss, material tiers and Main Quest extensions; perform economy calibration and release validation per the [roadmap](WEAPON_GROVE_ROADMAP.md).

Keep source scripts and approved assets reproducible and versioned. Prefer meaningful visual checkpoints and targeted checks over adding new smoke suites for every art iteration. Do not report a render, import or Studio playtest as completed unless actually performed.

## 8. Agent review checklist

Before proposing or implementing a new asset or scene:
- Is every newly created or revised visible material matte, and free of SmoothPlastic?
- Does it fit the same stylized world at player camera distance, without realistic-looking elements?
- Does the forest have its own recognizable shape/colour/prop identity?
- Are foliage and terrain visually distinct? Are forms readable, uncluttered and appropriately scaled?
- Is the playful element intentional, with enough room for later worlds to escalate?
- Are gameplay spaces and collisions practical and existing progression constraints preserved?
- Is the work at the correct stage (building blocks, forests, then trees), and is its approval/testing status clearly stated?

If a design conflicts with this guide, present the conflict and a visual comparison before treating it as an approved change. Cohesion takes priority over strict geometry uniformity.
