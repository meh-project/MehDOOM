// Bulk snapshots own copied geometry and texture references, never borrowed Meh arrays.
typedef struct { double v[12], colour[4]; int64_t compositing; id<MTLTexture> texture; } MehSpriteRecord;
typedef struct { vector_float4 x, y, uv, colour, bounds; } MehSpriteInstance;

@interface MehSpriteSnapshot : MehCanvasCommand {
@public
	NSData *records;
	NSArray *textures;
}
@end
@implementation MehSpriteSnapshot
- (void)dealloc { [records release]; [textures release]; [super dealloc]; }
@end

static BOOL mehSpriteInstance(const MehSpriteRecord *record, double width, double height, MehSpriteInstance *instance)
{
	const double *v=record->v;
	double px=v[0]+v[2]*v[4], py=v[1]+v[3]*v[5];
	double ox=px-v[2]*v[4]*v[7]+v[3]*v[5]*v[6];
	double oy=py-v[2]*v[4]*v[6]-v[3]*v[5]*v[7];
	double minX=INFINITY,minY=INFINITY,maxX=-INFINITY,maxY=-INFINITY;
	for (int i=0;i<4;i++) {
		double x=ox+(i&1)*v[2]*v[7]-(i>>1)*v[3]*v[6];
		double y=oy+(i&1)*v[2]*v[6]+(i>>1)*v[3]*v[7];
		minX=fmin(minX,x); maxX=fmax(maxX,x); minY=fmin(minY,y); maxY=fmax(maxY,y);
	}
	if (maxX<=0 || minX>=width || maxY<=0 || minY>=height) { return NO; }
	*instance=(MehSpriteInstance){ {2*v[2]*v[7]/width,-2*v[3]*v[6]/width,2*ox/width-1,0},
		{-2*v[2]*v[6]/height,-2*v[3]*v[7]/height,1-2*oy/height,0}, {v[8],v[9],v[10],v[11]},
		{mehLinear(record->colour[0]),mehLinear(record->colour[1]),mehLinear(record->colour[2]),record->colour[3]},
		{v[8]+0.5/record->texture.width,v[9]+0.5/record->texture.height,v[8]+v[10]-0.5/record->texture.width,v[9]+v[11]-0.5/record->texture.height} };
	return YES;
}
