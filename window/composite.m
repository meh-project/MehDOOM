// Porter-Duff factors act on premultiplied fragment output in linear light.
enum { MehCompositeCount=11 };
static const MTLBlendFactor mehSourceFactors[MehCompositeCount]={
	MTLBlendFactorOne,MTLBlendFactorOne,MTLBlendFactorOne,
	MTLBlendFactorDestinationAlpha,MTLBlendFactorOneMinusDestinationAlpha,MTLBlendFactorDestinationAlpha,
	MTLBlendFactorOneMinusDestinationAlpha,MTLBlendFactorZero,MTLBlendFactorZero,
	MTLBlendFactorOneMinusDestinationAlpha,MTLBlendFactorOneMinusDestinationAlpha
};
static const MTLBlendFactor mehDestinationFactors[MehCompositeCount]={
	MTLBlendFactorOneMinusSourceAlpha,MTLBlendFactorZero,MTLBlendFactorOne,
	MTLBlendFactorZero,MTLBlendFactorZero,MTLBlendFactorOneMinusSourceAlpha,
	MTLBlendFactorOne,MTLBlendFactorSourceAlpha,MTLBlendFactorOneMinusSourceAlpha,
	MTLBlendFactorSourceAlpha,MTLBlendFactorOneMinusSourceAlpha
};
static BOOL mehCompositing(int64_t mode) { return mode>=0 && mode<MehCompositeCount; }

API_AVAILABLE(macos(26.0))
static id<MTLRenderPipelineState> mehCanvasPipeline(id<MTL4Compiler> compiler, id<MTLLibrary> library,
	NSUInteger samples, int kind, int64_t mode, NSError **error)
{
	MTL4RenderPipelineDescriptor *p=[[mehClassMessage("MTL4RenderPipelineDescriptor","alloc") init] autorelease];
	MTL4LibraryFunctionDescriptor *vs=[[mehClassMessage("MTL4LibraryFunctionDescriptor","alloc") init] autorelease];
	MTL4LibraryFunctionDescriptor *fs=[[mehClassMessage("MTL4LibraryFunctionDescriptor","alloc") init] autorelease];
	vs.library=library; vs.name=kind==2?@"spriteVertex":@"canvasVertex";
	fs.library=library; fs.name=kind==3?@"canvasGradient":kind==0?@"canvasPlain":@"canvasImageFragment";
	p.vertexFunctionDescriptor=vs; p.fragmentFunctionDescriptor=fs; p.rasterSampleCount=samples;
	MTL4RenderPipelineColorAttachmentDescriptor *c=p.colorAttachments[0];
	c.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; c.blendingState=MTL4BlendStateEnabled;
	c.sourceRGBBlendFactor=mehSourceFactors[mode];
	c.sourceAlphaBlendFactor=mehSourceFactors[mode];
	c.destinationRGBBlendFactor=mehDestinationFactors[mode]; c.destinationAlphaBlendFactor=mehDestinationFactors[mode];
	return [compiler newRenderPipelineStateWithDescriptor:p compilerTaskOptions:nil error:error];
}
