// Gradient uniforms match the Metal struct and remain owned by retained commands.
typedef struct {
	vector_float4 axis;
	vector_float4 colours[64];
	vector_float4 offsets[64];
	uint32_t count, radial;
	uint32_t padding[2];
} MehGradient;

static char *mehGradientStops(meh_list *positions, meh_list *colours, MehGradient *gradient)
{
	if (!positions || !colours || positions->length<2 || positions->length>64 || colours->length!=positions->length*4) {
		return "canvas: gradients require two to 64 matching stops";
	}
	double *p=(double *)positions->items, *c=(double *)colours->items;
	for (int64_t i=0;i<positions->length;i++) {
		if (!isfinite(p[i]) || p[i]<0 || p[i]>1 || (i && p[i]<p[i-1]) || !mehColour(c+i*4)) {
			return "canvas: gradient stops must be ordered in [0, 1] with valid colours";
		}
		gradient->offsets[i]=(vector_float4){p[i],0,0,0};
		gradient->colours[i]=(vector_float4){mehLinear(c[i*4]),mehLinear(c[i*4+1]),mehLinear(c[i*4+2]),c[i*4+3]};
	}
	gradient->count=(uint32_t)positions->length;
	return NULL;
}
