# plasma.metalfx — Apple MetalFX upscaler

Adds **Apple MetalFX** as a backend of the engine's temporal upscaler framework (`plUpscalerBackend`, RendererCore/Upscaling).

- Select it with `Rendering.Upscaler = MetalFX` or in the game settings (Graphics → Upscaler). `Auto` picks the best supported backend.
- Mode: `Rendering.Upscaler.Quality` (0 native AA … 4 ultra performance, 5 custom). Dynamic resolution: `Rendering.DynamicResolution.Enable`.
- Several upscaler packages can be installed at the same time; the setting chooses between them at run time. Without any, the engine's built-in TSR is available.

Platform: Metal backend on macOS. Uses the system MetalFX framework; no third-party code. Objective-C++ (.mm), builds on macOS only.

Build against an engine SDK: set `PLASMA_SDK_ROOT` to the engine root, then `plasmabuild build MetalFXPlugin` in this directory.
