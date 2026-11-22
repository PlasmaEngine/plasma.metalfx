using PlasmaBuild.Core.Configuration;
using PlasmaBuild.Core.Rules;

public class MetalFXPluginTarget : TargetRules
{
    public MetalFXPluginTarget(BuildContext context) : base(context)
    {
        Type = TargetType.SharedLibrary;
        OutputName = "plMetalFXPlugin";
        OutputDirectory = PlasmaPackageSdk.PackageBinaryDirectory(context);

        UsePCHFiles = true;
        UseUnityBuild = true;
        UseAdaptiveUnityBuild = true;
        UseIncrementalLinking = true;

        ExtraModules.Add("MetalFXPluginModule");
    }
}
