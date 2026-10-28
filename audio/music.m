// Included by audio.m. The Meh layer converts MUS; AVAudioSequencer schedules
// standard MIDI independently of display and game ticks, through the system GM synth.
static AVAudioUnitMIDIInstrument *doomMusicInstrument;
static AVAudioMixerNode *doomMusicMixer;
static AVAudioSequencer *doomMusicSequence;
static double doomMusicPosition;
static char doomMusicError[1024];

static OSStatus doomMusicClearTempo(void) {
	MusicTrack tempo=NULL; OSStatus status=MusicSequenceGetTempoTrack(doomAudioEngine.musicSequence,&tempo);
	if (status!=noErr) { return status; }
	MusicEventIterator iterator=NULL; status=NewMusicEventIterator(tempo,&iterator);
	if (status!=noErr) { return status; }
	// Tempo tracks can report an infinite length. Remove their actual events
	// rather than passing that length to the native range-editing API.
	for (;;) {
		Boolean current=false; status=MusicEventIteratorHasCurrentEvent(iterator,&current);
		if (status!=noErr || !current) { break; }
		status=MusicEventIteratorDeleteEvent(iterator); if (status!=noErr) { break; }
	}
	DisposeMusicEventIterator(iterator); return status;
}

static void doomMusicSilence(void) {
	for (uint8_t channel=0;channel<16;channel++) {
		[doomMusicInstrument sendController:120 withValue:0 onChannel:channel];
		[doomMusicInstrument sendController:64 withValue:0 onChannel:channel];
	}
}
static void doomMusicReset(void) {
	doomMusicSilence();
	for (uint8_t channel=0;channel<16;channel++) {
		[doomMusicInstrument sendController:121 withValue:0 onChannel:channel];
		// Reset All Controllers leaves volume and pan unchanged in the system
		// synth. Scores without initial events need the GM defaults.
		[doomMusicInstrument sendController:7 withValue:100 onChannel:channel];
		[doomMusicInstrument sendController:10 withValue:64 onChannel:channel];
		[doomMusicInstrument sendPitchBend:8192 onChannel:channel];
		[doomMusicInstrument sendProgramChange:0 onChannel:channel];
	}
}
static void doomMusicInitialise(void) {
	doomMusicError[0]=0;
	@try {
		AudioComponentDescription description={kAudioUnitType_MusicDevice,kAudioUnitSubType_DLSSynth,kAudioUnitManufacturer_Apple,0,0};
		doomMusicInstrument=[[AVAudioUnitMIDIInstrument alloc] initWithAudioComponentDescription:description];
		if (!doomMusicInstrument) { snprintf(doomMusicError,sizeof doomMusicError,"music: system MIDI synthesiser is unavailable"); return; }
		doomMusicMixer=[[AVAudioMixerNode alloc] init]; doomMusicMixer.outputVolume=0;
		[doomAudioEngine attachNode:doomMusicInstrument]; [doomAudioEngine attachNode:doomMusicMixer];
		AVAudioFormat *stereo=[[[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:2] autorelease];
		[doomAudioEngine connect:doomMusicInstrument to:doomMusicMixer format:stereo];
		[doomAudioEngine connect:doomMusicMixer to:doomAudioEngine.mainMixerNode format:stereo];
	} @catch (NSException *exception) {
		snprintf(doomMusicError,sizeof doomMusicError,"music: %s",exception.reason.UTF8String);
	}
}
void doomMusicClose(void) {
	[doomMusicSequence stop]; doomMusicSilence(); [doomMusicSequence release]; doomMusicSequence=nil;
	[doomMusicInstrument release]; doomMusicInstrument=nil; [doomMusicMixer release]; doomMusicMixer=nil; doomMusicPosition=0;
}
char *doomMusicLoad(meh_list *midi) {
	@autoreleasepool {
		if (doomMusicError[0]) { return doomMusicError; }
		if (!doomAudioEngine || !doomMusicInstrument || !midi || !midi->items || midi->length<14 || midi->length>4*1024*1024) { return "music: invalid MIDI data or closed output"; }
		char *resumeError=doomAudioEnsureRunning(); if (resumeError) { return resumeError; }
		@try {
			// Keep one sequencer attached for the lifetime of the engine. Replacing
			// engine-owned sequencers can detach or stall the live render graph.
			if (!doomMusicSequence) { doomMusicSequence=[[AVAudioSequencer alloc] initWithAudioEngine:doomAudioEngine]; }
			AVAudioSequencer *sequence=doomMusicSequence; [sequence stop]; doomMusicReset(); doomMusicPosition=0;
			// Loading appends tracks. Remove the old score, including its tempo
			// events, so successive maps cannot accumulate or inherit timing.
			while (sequence.tracks.count) {
				if (![sequence removeTrack:sequence.tracks.lastObject]) { return "music: could not remove the preceding score"; }
			}
			OSStatus status=doomMusicClearTempo();
			if (status!=noErr) { snprintf(doomAudioError,sizeof doomAudioError,"music: clear previous tempo: error %d",(int)status); return doomAudioError; }
			NSError *error=nil;
			NSData *data=[[[NSData alloc] initWithBytes:midi->items length:(NSUInteger)midi->length] autorelease];
			if (![sequence loadFromData:data options:AVMusicSequenceLoadSMF_PreserveTracks error:&error]) { return doomAudioFailure(@"load MIDI score",error); }
			double length=0; for (AVMusicTrack *track in sequence.tracks) { if (track.lengthInBeats>length) length=track.lengthInBeats; }
			if (length<=0) { return "music: score has no timed events"; }
			for (AVMusicTrack *track in sequence.tracks) {
				track.destinationAudioUnit=doomMusicInstrument; track.loopRange=AVMakeBeatRange(0,length); track.loopingEnabled=YES; track.numberOfLoops=AVMusicTrackLoopCountForever;
			}
			doomMusicSequence.currentPositionInBeats=0; [doomMusicSequence prepareToPlay]; return NULL;
		} @catch (NSException *exception) { snprintf(doomMusicError,sizeof doomMusicError,"music: %s",exception.reason.UTF8String); return doomMusicError; }
	}
}
char *doomMusicControl(double volume,bool active) {
	@autoreleasepool {
		if (!isfinite(volume) || volume<0 || volume>1) { return "music: invalid volume"; }
		if (atomic_load(&doomStream)) {
			if (active) { char *error=doomAudioEnsureRunning(); if (error) { return error; } }
			return doomStreamControl(volume,active);
		}
		if (!doomMusicSequence) { return NULL; }
		if (active) { char *error=doomAudioEnsureRunning(); if (error) { return error; } }
		doomMusicMixer.outputVolume=active?(float)volume:0;
		if (!active && doomMusicSequence.isPlaying) { doomMusicPosition=doomMusicSequence.currentPositionInBeats; [doomMusicSequence stop]; doomMusicSilence(); }
		if (active && !doomMusicSequence.isPlaying) {
			doomMusicSequence.currentPositionInBeats=doomMusicPosition; NSError *error=nil;
			if (![doomMusicSequence startAndReturnError:&error]) { return doomAudioFailure(@"start MIDI score",error); }
		}
		return NULL;
	}
}
