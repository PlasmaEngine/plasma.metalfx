using System;
using PlasmaBuild.Core.Configuration;
using PlasmaBuild.Core.Rules;

// Apple MetalFX temporal scaler. Objective-C++ (.mm, ARC) against the system frameworks, so it builds on macOS only and
// needs no third-party SDK.
public class MetalFXPluginModule : ModuleRules
{
    public MetalFXPluginModule(BuildContext context) : base(context)
    {
        if (context.Platform != TargetPlatform.Mac)
        {
            Enabled = false;
            DisabledReason = "MetalFX is part of macOS.";
            return;
        }

        PlasmaPackageSdk.ConfigurePackageModule(this, context, "Source/MetalFXPlugin", "MetalFXPluginPCH.h",
            "BUILDSYSTEM_BUILDING_METALFXPLUGIN_LIB");

        PublicFrameworks.Add("Metal");
        PublicFrameworks.Add("MetalFX");
        PublicFrameworks.Add("Foundation");
    }
}
