// #pl-version 1
//
// Makes this package directory buildable on its own, outside the engine checkout.

using PlasmaBuild.Core.Configuration;
using PlasmaBuild.Core.Rules;

public class PlasmaMetalFXWorkspace : WorkspaceRules
{
    public PlasmaMetalFXWorkspace(BuildContext context) : base(context)
    {
        TargetNames.Add("MetalFXPlugin");
    }
}
