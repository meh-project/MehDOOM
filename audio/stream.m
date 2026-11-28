// Included by audio.m. PCM arrives from a Meh worker; no native codec is linked.
// One producer and one render consumer exchange prepared 44.1 kHz stereo frames.
#include <unistd.h>
#define DOOM_STREAM_FRAMES 65536
#define DOOM_STREAM_CHUNK 1024
typedef struct {
	uint64_t generation;
	atomic_bool cancelled, active;
	_Atomic(float) volume;
	atomic_uint_fast64_t read, write;
	float samples[DOOM_STREAM_FRAMES*2];
	int channels, rate;
	AVAudioConverter *converter;
	AVAudioPCMBuffer *input, *output;
	char failure[1024];
	atomic_bool failed;
} DoomStream;
static _Atomic(DoomStream *) doomStream;
static atomic_uint doomStreamReaders;
static uint64_t doomStreamGeneration;
static AVAudioSourceNode *doomStreamNode;
static OSStatus doomStreamRender(BOOL *silence,AVAudioFrameCount frames,AudioBufferList *output) {
	atomic_fetch_add(&doomStreamReaders,1);
	DoomStream *stream=atomic_load(&doomStream);
	for (UInt32 c=0;c<output->mNumberBuffers;c++) { memset(output->mBuffers[c].mData,0,output->mBuffers[c].mDataByteSize); }
	uint64_t count=0;
	if (stream && atomic_load(&stream->active) && !atomic_load(&stream->cancelled)) {
		uint64_t read=atomic_load(&stream->read),write=atomic_load(&stream->write);
		count=write-read; if (count>frames) { count=frames; }
		float gain=atomic_load(&stream->volume);
		for (uint64_t i=0;i<count;i++) {
			uint64_t slot=(read+i)%DOOM_STREAM_FRAMES;
			for (UInt32 c=0;c<output->mNumberBuffers && c<2;c++) { ((float *)output->mBuffers[c].mData)[i]=stream->samples[slot*2+c]*gain; }
		}
		atomic_store(&stream->read,read+count);
	}
	*silence=count==0; atomic_fetch_sub(&doomStreamReaders,1); return noErr;
}
static void doomStreamInitialise(void) {
	AVAudioFormat *stereo=[[[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:2] autorelease];
	doomStreamNode=[[AVAudioSourceNode alloc] initWithFormat:stereo renderBlock:^OSStatus(BOOL *silence,const AudioTimeStamp *time,AVAudioFrameCount frames,AudioBufferList *output) {
		(void)time; return doomStreamRender(silence,frames,output);
	}];
	[doomAudioEngine attachNode:doomStreamNode]; [doomAudioEngine connect:doomStreamNode to:doomAudioEngine.mainMixerNode format:stereo];
}
void doomStreamFinish(uint64_t generation) { (void)generation; }
void doomStreamCancel(void) {
	DoomStream *stream=atomic_load(&doomStream); if (stream) { atomic_store(&stream->cancelled,true); atomic_store(&stream->active,false); }
}
// Called only after the Meh worker has acknowledged completion. Remove the
// render pointer, then wait for any callback which borrowed it before freeing.
void doomStreamDispose(void) {
	DoomStream *stream=atomic_exchange(&doomStream,NULL);
	while (atomic_load(&doomStreamReaders)) { usleep(100); }
	if (stream) { [stream->converter release]; [stream->input release]; [stream->output release]; free(stream); }
}
static void doomStreamClose(void) {
	doomStreamCancel(); doomStreamDispose(); [doomStreamNode release]; doomStreamNode=nil;
}
void doomStreamOpen(int64_t rate,int64_t channels,meh_ret_doomStreamOpen *result) {
	result->f0=0; result->f1=NULL;
	@autoreleasepool { @try {
		if (!doomAudioEngine || atomic_load(&doomStream)) { result->f1="music: stream output closed or already in use"; return; }
		if (rate<8000 || rate>192000 || channels<1 || channels>2) { result->f1="music: unsupported stream format"; return; }
		DoomStream *stream=calloc(1,sizeof *stream); if (!stream) { result->f1="music: could not allocate bounded stream"; return; }
		stream->generation=++doomStreamGeneration; stream->channels=(int)channels; stream->rate=(int)rate;
		AVAudioFormat *source=[[[AVAudioFormat alloc] initStandardFormatWithSampleRate:rate channels:(AVAudioChannelCount)channels] autorelease];
		AVAudioFormat *target=[[[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:2] autorelease];
		stream->converter=[[AVAudioConverter alloc] initFromFormat:source toFormat:target];
		// Convert off the render thread. Disable priming to keep looping and
		// first/last source frames aligned with the Meh decoder's granules.
		stream->converter.primeMethod=AVAudioConverterPrimeMethod_None;
		stream->input=[[AVAudioPCMBuffer alloc] initWithPCMFormat:source frameCapacity:DOOM_STREAM_CHUNK];
		stream->output=[[AVAudioPCMBuffer alloc] initWithPCMFormat:target frameCapacity:8192];
		if (!stream->converter || !stream->input || !stream->output) {
			[stream->converter release]; [stream->input release]; [stream->output release]; free(stream); result->f1="music: could not initialise source-rate conversion"; return;
		}
		atomic_store(&doomStream,stream); result->f0=stream->generation;
	} @catch (NSException *exception) { snprintf(doomAudioError,sizeof doomAudioError,"music: stream initialisation: %s",exception.reason.UTF8String); result->f1=doomAudioError; } }
}
bool doomStreamCurrent(uint64_t generation) {
	DoomStream *stream=atomic_load(&doomStream); return stream && stream->generation==generation && !atomic_load(&stream->cancelled);
}
void doomStreamFail(uint64_t generation,const char *message) {
	DoomStream *stream=atomic_load(&doomStream); if (!stream || stream->generation!=generation) { return; }
	if (message!=stream->failure) { snprintf(stream->failure,sizeof stream->failure,"music: %.950s",message?message:"decoder failed"); }
	atomic_store(&stream->failed,true); atomic_store(&stream->active,false);
}
char *doomStreamError(void) {
	DoomStream *stream=atomic_load(&doomStream); return stream && atomic_load(&stream->failed)?stream->failure:NULL;
}
static char *doomStreamControl(double volume,bool active) {
	DoomStream *stream=atomic_load(&doomStream); if (!stream) { return NULL; }
	if (atomic_load(&stream->failed)) { return stream->failure; }
	atomic_store(&stream->volume,(float)volume); atomic_store(&stream->active,active); return NULL;
}
// Returns false for bounded back pressure or a stale generation. Retry only
// while Current is true. Conversion never runs until a full output fits.
void doomStreamPush(uint64_t generation,meh_list *pcm,meh_ret_doomStreamPush *result) {
	result->f0=false; result->f1=NULL;
	DoomStream *stream=atomic_load(&doomStream); if (!stream || stream->generation!=generation || atomic_load(&stream->cancelled)) { return; }
	if (!pcm || !pcm->items || pcm->length<1 || pcm->length%stream->channels || pcm->length>DOOM_STREAM_CHUNK*stream->channels) { result->f1="music: invalid stream chunk"; return; }
	uint64_t write=atomic_load(&stream->write),read=atomic_load(&stream->read);
	if (write-read>DOOM_STREAM_FRAMES-8192) { return; }
	@autoreleasepool { @try {
		AVAudioFrameCount frames=(AVAudioFrameCount)(pcm->length/stream->channels); const double *input=(const double *)pcm->items;
		stream->input.frameLength=frames;
		for (AVAudioFrameCount i=0;i<frames;i++) for(int c=0;c<stream->channels;c++) {
			float value=(float)input[i*stream->channels+c]; if (!isfinite(value)) { result->f1="music: non-finite stream sample"; return; }; stream->input.floatChannelData[c][i]=value;
		}
		__block BOOL supplied=NO; NSError *error=nil; stream->output.frameLength=0;
		AVAudioConverterOutputStatus status=[stream->converter convertToBuffer:stream->output error:&error withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount requested,AVAudioConverterInputStatus *inputStatus) {
			(void)requested; if (supplied) { *inputStatus=AVAudioConverterInputStatus_NoDataNow; return nil; }; supplied=YES; *inputStatus=AVAudioConverterInputStatus_HaveData; return stream->input;
		}];
		if (status==AVAudioConverterOutputStatus_Error) { snprintf(stream->failure,sizeof stream->failure,"music: rate conversion: %s",error.localizedDescription.UTF8String); result->f1=stream->failure; return; }
		for (AVAudioFrameCount i=0;i<stream->output.frameLength;i++) {
			uint64_t slot=(write+i)%DOOM_STREAM_FRAMES;
			for (int c=0;c<2;c++) { float sample=stream->output.floatChannelData[c][i]; if (!isfinite(sample)) { result->f1="music: non-finite converted sample"; return; }; stream->samples[slot*2+c]=sample; }
		}
		if (!atomic_load(&stream->cancelled)) { atomic_store(&stream->write,write+stream->output.frameLength); result->f0=true; }
	} @catch (NSException *exception) { snprintf(stream->failure,sizeof stream->failure,"music: stream conversion: %s",exception.reason.UTF8String); result->f1=stream->failure; } }
}
