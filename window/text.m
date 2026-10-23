// Included by canvas.m. All handles and Core Text operations belong to the UI thread.
#import <CoreText/CoreText.h>

static const double mehTextScale=1024;
static NSMutableDictionary *mehFonts, *mehLayouts;
static uint64_t mehNextTextHandle=1;

static BOOL mehTextMain(void)
{
	return ((BOOL (*)(id,SEL))objc_msgSend)((id)objc_getClass("NSThread"),@selector(isMainThread));
}

@interface MehTextFont : NSObject {
@public
	CTFontRef face;
}
@end
@implementation MehTextFont
- (void)dealloc { if (face) { CFRelease(face); } [super dealloc]; }
@end

typedef struct { double x, baseline, width, ascent, descent, leading; } MehTextLine;
@interface MehTextLayout : NSObject {
@public
	MehTextFont *font;
	NSArray *lines;
	NSData *positions;
	double width, height, baseline;
	CGRect ink;
}
@end
@implementation MehTextLayout
- (void)dealloc { [font release]; [lines release]; [positions release]; [super dealloc]; }
@end

static MehTextLayout *mehTextLayout(uint64_t handle) { return [mehLayouts objectForKey:mehNumber(handle)]; }

void textFontOpen(int64_t kind, char *name, double size, meh_ret_textFontOpen *out)
{
	@autoreleasepool {
		*out=(meh_ret_textFontOpen){0};
		if (!mehTextMain()) { out->f1="text: operations require the main thread"; return; }
		if (!isfinite(size) || size<=0 || size*mehTextScale<1e-6 || size*mehTextScale>1e7) { out->f1="text: font size must be positive, finite and representable"; return; }
		NSString *value=name?mehString(name):nil;
		CTFontRef face=NULL;
		if (kind==0) { face=CTFontCreateUIFontForLanguage(kCTFontUIFontSystem,size*mehTextScale,NULL); }
		else if (kind==1 && [value length]) {
			face=CTFontCreateWithName((CFStringRef)value,size*mehTextScale,NULL);
			if (face) {
				CFStringRef actual=CTFontCopyPostScriptName(face);
				BOOL matches=actual && CFEqual(actual,(CFStringRef)value);
				if (actual) { CFRelease(actual); }
				if (!matches) { CFRelease(face); face=NULL; }
			}
		} else if (kind==2 && [value length]) {
			CGDataProviderRef provider=CGDataProviderCreateWithFilename([value fileSystemRepresentation]);
			CGFontRef graphics=provider?CGFontCreateWithDataProvider(provider):NULL;
			if (graphics) { face=CTFontCreateWithGraphicsFont(graphics,size*mehTextScale,NULL,NULL); CGFontRelease(graphics); }
			if (provider) { CGDataProviderRelease(provider); }
		}
		if (!face) { out->f1="text: font is unavailable or could not be loaded"; return; }
		if (!mehFonts) { mehFonts=[[NSMutableDictionary alloc] init]; }
		MehTextFont *font=[[MehTextFont alloc] init]; font->face=face;
		out->f0=mehNextTextHandle++; [mehFonts setObject:font forKey:mehNumber(out->f0)]; [font release];
	}
}
void textFontClose(uint64_t handle) { @autoreleasepool { if (mehTextMain()) { [mehFonts removeObjectForKey:mehNumber(handle)]; } } }
void textLayoutClose(uint64_t handle) { @autoreleasepool { if (mehTextMain()) { [mehLayouts removeObjectForKey:mehNumber(handle)]; } } }

static char *mehShapeText(MehTextLayout *layout, NSString *text, double maxWidth, int64_t alignment)
{
	if (![text length]) { return NULL; }
	NSMutableArray *lines=mehClassMessage("NSMutableArray","array");
	NSMutableData *positions=mehClassMessage("NSMutableData","data");
	NSMutableDictionary *attributes=mehClassMessage("NSMutableDictionary","dictionary");
	[attributes setObject:(id)layout->font->face forKey:(id)kCTFontAttributeName];
	[attributes setObject:(id)kCFBooleanTrue forKey:(id)kCTForegroundColorFromContextAttributeName];
	for (NSString *paragraph in [text componentsSeparatedByString:@"\n"]) {
		NSAttributedString *string=[[NSAttributedString alloc] initWithString:paragraph attributes:attributes];
		CTTypesetterRef typesetter=CTTypesetterCreateWithAttributedString((CFAttributedStringRef)string);
		[string release];
		if (!typesetter) { return "text: typesetter allocation failed"; }
		CFIndex start=0, length=[paragraph length];
		do {
			CFIndex count=length-start;
			if (maxWidth>0 && count) {
				count=CTTypesetterSuggestLineBreak(typesetter,start,maxWidth*mehTextScale);
				if (count<=0) { count=CTTypesetterSuggestClusterBreak(typesetter,start,maxWidth*mehTextScale); }
				if (count<=0) { count=[paragraph rangeOfComposedCharacterSequenceAtIndex:start].length; }
				count=MIN(count,length-start);
			}
			CTLineRef line=CTTypesetterCreateLine(typesetter,CFRangeMake(start,count));
			if (!line) { CFRelease(typesetter); return "text: line allocation failed"; }
			MehTextLine p={0};
			CGFloat ascent=0,descent=0,leading=0;
			p.width=CTLineGetTypographicBounds(line,&ascent,&descent,&leading)/mehTextScale;
			p.ascent=fmax(ascent,CTFontGetAscent(layout->font->face))/mehTextScale;
			p.descent=fmax(descent,CTFontGetDescent(layout->font->face))/mehTextScale;
			p.leading=fmax(leading,CTFontGetLeading(layout->font->face))/mehTextScale;
			p.baseline=layout->height+p.ascent;
			if (![lines count]) { layout->baseline=p.baseline; }
			layout->height+=p.ascent+p.descent+p.leading;
			layout->width=fmax(layout->width,p.width);
			[lines addObject:(id)line]; CFRelease(line);
			[positions appendBytes:&p length:sizeof(p)];
			start+=count;
		} while (start<length);
		CFRelease(typesetter);
	}
	if (maxWidth>0) { layout->width=fmax(maxWidth,layout->width); }
	MehTextLine *records=[positions mutableBytes];
	CGRect ink=CGRectNull;
	for (NSUInteger i=0;i<[lines count];i++) {
		MehTextLine *p=&records[i];
		double box=maxWidth>0?maxWidth:layout->width;
		p->x=(box-p->width)*(alignment==1?.5:alignment==2?1:0);
		CGRect bounds=CTLineGetImageBounds((CTLineRef)[lines objectAtIndex:i],NULL);
		if (!CGRectIsEmpty(bounds) && !CGRectIsNull(bounds)) {
			CGRect scene=CGRectMake(p->x+bounds.origin.x/mehTextScale,
				p->baseline-CGRectGetMaxY(bounds)/mehTextScale,bounds.size.width/mehTextScale,bounds.size.height/mehTextScale);
			ink=CGRectUnion(ink,scene);
		}
	}
	if (!isfinite(layout->width) || !isfinite(layout->height) || (!CGRectIsNull(ink) && (!isfinite(ink.origin.x) || !isfinite(ink.origin.y) || !isfinite(ink.size.width) || !isfinite(ink.size.height)))) { return "text: layout exceeds the representable range"; }
	layout->ink=CGRectIsNull(ink)?CGRectZero:ink;
	layout->lines=[lines copy]; layout->positions=[positions copy];
	return NULL;
}

void textLayoutOpen(uint64_t handle, char *utf8, double width, int64_t alignment, meh_ret_textLayoutOpen *out)
{
	@autoreleasepool {
		*out=(meh_ret_textLayoutOpen){0};
		if (!mehTextMain()) { out->f1="text: operations require the main thread"; return; }
		MehTextFont *font=[mehFonts objectForKey:mehNumber(handle)];
		if (!font) { out->f1="text: font is closed or invalid"; return; }
		if (!isfinite(width) || width<0 || width>1e10 || alignment<0 || alignment>2) { out->f1="text: invalid wrapping width or alignment"; return; }
		NSString *text=utf8?mehString(utf8):nil;
		if (!text) { out->f1="text: invalid UTF-8"; return; }
		if ([text length]>1024*1024) { out->f1="text: layout exceeds one million UTF-16 code units"; return; }
		text=[[text stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"] stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
		MehTextLayout *layout=[[MehTextLayout alloc] init]; layout->font=[font retain];
		out->f1=mehShapeText(layout,text,width,alignment);
		if (!out->f1) {
			if (!mehLayouts) { mehLayouts=[[NSMutableDictionary alloc] init]; }
			out->f0=mehNextTextHandle++; [mehLayouts setObject:layout forKey:mehNumber(out->f0)];
		}
		[layout release];
	}
}
void textMetrics(uint64_t handle, meh_ret_textMetrics *out)
{
	@autoreleasepool {
		*out=(meh_ret_textMetrics){0};
		if (!mehTextMain()) { return; }
		MehTextLayout *l=mehTextLayout(handle); if (!l) { return; }
		out->f0=l->width; out->f1=l->height; out->f2=l->ink.origin.x; out->f3=l->ink.origin.y;
		out->f4=l->ink.size.width; out->f5=l->ink.size.height; out->f6=l->baseline; out->f7=[l->lines count];
	}
}
