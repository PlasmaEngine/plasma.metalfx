#include <MetalFXPlugin/MetalFXPluginPCH.h>

#include <RendererCore/Upscaling/Upscaler.h>
#include <RendererFoundation/CommandEncoder/CommandEncoder.h>
#include <RendererFoundation/Device/Device.h>

#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>

/// Apple MetalFX temporal scaler on the Metal backend. Part of macOS, so the package carries no third-party code.
class plUpscalerBackendMetalFX : public plUpscalerBackend
{
  PL_ADD_DYNAMIC_REFLECTION(plUpscalerBackendMetalFX, plUpscalerBackend);

public:
  virtual plStringView GetName() const override { return "MetalFX"; }
  virtual plStringView GetDisplayName() const override { return "Apple MetalFX"; }

  // The native choice on Apple GPUs.
  virtual plInt32 GetAutoPriority() const override { return 40; }

  virtual plUpscalerCapabilities QueryCapabilities(plGALDevice& ref_device) override;
  virtual plUniquePtr<plUpscalerContext> CreateContext(plGALDevice& ref_device, const plUpscalerContextDesc& desc) override;
};

// clang-format off
PL_BEGIN_DYNAMIC_REFLECTED_TYPE(plUpscalerBackendMetalFX, 1, plRTTIDefaultAllocator<plUpscalerBackendMetalFX>)
PL_END_DYNAMIC_REFLECTED_TYPE;
// clang-format on

namespace
{
  id<MTLTexture> GetTexture(plGALDevice& ref_device, plGALTextureHandle hTexture)
  {
    plGALNativeTexture texture;
    if (hTexture.IsInvalidated() || ref_device.GetNativeTexture(hTexture, texture).Failed())
      return nil;
    return (__bridge id<MTLTexture>)texture.m_pResource;
  }

  class plMetalFXUpscalerContext : public plUpscalerContext
  {
  public:
    plMetalFXUpscalerContext(plGALDevice& ref_device, const plUpscalerContextDesc& desc)
      : m_Device(ref_device)
    {
      m_Desc = desc;
    }

    /// The scaler needs the formats of every input, which only the first frame's textures tell.
    bool EnsureScaler(id<MTLTexture> color, id<MTLTexture> depth, id<MTLTexture> motion, id<MTLTexture> output)
    {
      if (m_Scaler != nil)
        return true;
      if (m_bCreationFailed)
        return false;

      id<MTLDevice> device = (__bridge id<MTLDevice>)m_Device.GetNativeDevice().m_pDevice;

      MTLFXTemporalScalerDescriptor* desc = [MTLFXTemporalScalerDescriptor new];
      desc.inputWidth = m_Desc.m_uiMaxRenderWidth;
      desc.inputHeight = m_Desc.m_uiMaxRenderHeight;
      desc.outputWidth = m_Desc.m_uiDisplayWidth;
      desc.outputHeight = m_Desc.m_uiDisplayHeight;
      desc.colorTextureFormat = color.pixelFormat;
      desc.depthTextureFormat = depth.pixelFormat;
      desc.motionTextureFormat = motion.pixelFormat;
      desc.outputTextureFormat = output.pixelFormat;
      desc.autoExposureEnabled = NO;
      // Dynamic resolution: the input content may be smaller than the input textures.
      desc.inputContentPropertiesEnabled = YES;
      desc.inputContentMinScale = 1.0f / 3.0f;
      desc.inputContentMaxScale = 1.0f;

      m_Scaler = [desc newTemporalScalerWithDevice:device];
      if (m_Scaler == nil)
      {
        plLog::Error("MetalFX: the temporal scaler could not be created for {}x{} -> {}x{}.", m_Desc.m_uiMaxRenderWidth, m_Desc.m_uiMaxRenderHeight, m_Desc.m_uiDisplayWidth, m_Desc.m_uiDisplayHeight);
        m_bCreationFailed = true;
        return false;
      }
      return true;
    }

    virtual plResult Execute(plGALCommandEncoder& ref_encoder, const plUpscalerExecuteParams& params) override
    {
      id<MTLTexture> color = GetTexture(m_Device, params.m_hColor);
      id<MTLTexture> depth = GetTexture(m_Device, params.m_hDepth);
      id<MTLTexture> motion = GetTexture(m_Device, params.m_hVelocity);
      id<MTLTexture> output = GetTexture(m_Device, params.m_hOutput);
      if (color == nil || depth == nil || motion == nil || output == nil || !EnsureScaler(color, depth, motion, output))
        return PL_FAILURE;

      id<MTLCommandBuffer> commandBuffer = (__bridge id<MTLCommandBuffer>)m_Device.BeginNativeCommands(ref_encoder);
      if (commandBuffer == nil)
        return PL_FAILURE;

      m_Scaler.colorTexture = color;
      m_Scaler.depthTexture = depth;
      m_Scaler.motionTexture = motion;
      m_Scaler.outputTexture = output;
      m_Scaler.inputContentWidth = params.m_uiRenderWidth;
      m_Scaler.inputContentHeight = params.m_uiRenderHeight;
      m_Scaler.jitterOffsetX = params.m_vJitterPixels.x;
      m_Scaler.jitterOffsetY = params.m_vJitterPixels.y;
      // The engine's velocity is current minus previous in UV units; MetalFX wants the pixel offset to the previous position.
      m_Scaler.motionVectorScaleX = -static_cast<float>(params.m_uiRenderWidth);
      m_Scaler.motionVectorScaleY = -static_cast<float>(params.m_uiRenderHeight);
      m_Scaler.depthReversed = m_Desc.m_bDepthInverted;
      m_Scaler.preExposure = plMath::Max(params.m_fPreExposure, 0.0001f);
      m_Scaler.reset = params.m_bReset;

      if (@available(macOS 15.0, *))
      {
        m_Scaler.reactiveMaskTexture = GetTexture(m_Device, params.m_hReactiveMask);
      }

      [m_Scaler encodeToCommandBuffer:commandBuffer];

      m_Device.EndNativeCommands(ref_encoder);
      return PL_SUCCESS;
    }

  private:
    plGALDevice& m_Device;
    id<MTLFXTemporalScaler> m_Scaler = nil;
    bool m_bCreationFailed = false;
  };
} // namespace

plUpscalerCapabilities plUpscalerBackendMetalFX::QueryCapabilities(plGALDevice& ref_device)
{
  plUpscalerCapabilities caps;

  const plGALNativeDevice native = ref_device.GetNativeDevice();
  if (native.m_Api != plGALNativeApi::Metal)
    return caps;

  id<MTLDevice> device = (__bridge id<MTLDevice>)native.m_pDevice;
  caps.m_bSupported = [MTLFXTemporalScalerDescriptor supportsDevice:device];
  caps.m_bSupportsTextureArrays = false;
  caps.m_bSupportsDynamicResolution = true;
  caps.m_fMinRenderScale = 1.0f / 3.0f;
  if (@available(macOS 15.0, *))
  {
    caps.m_bUsesReactiveMask = true;
  }
  return caps;
}

plUniquePtr<plUpscalerContext> plUpscalerBackendMetalFX::CreateContext(plGALDevice& ref_device, const plUpscalerContextDesc& desc)
{
  if (ref_device.GetNativeDevice().m_Api != plGALNativeApi::Metal)
    return nullptr;

  return PL_DEFAULT_NEW(plMetalFXUpscalerContext, ref_device, desc);
}

PL_STATICLINK_FILE(MetalFXPlugin, MetalFXPlugin_MetalFXUpscaler);
