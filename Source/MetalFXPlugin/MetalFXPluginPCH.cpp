#include <MetalFXPlugin/MetalFXPluginPCH.h>

#include <Foundation/Configuration/Plugin.h>

PL_STATICLINK_LIBRARY(MetalFXPlugin)
{
  if (bReturn)
    return;

  PL_STATICLINK_REFERENCE(MetalFXPlugin_MetalFXUpscaler);
}
