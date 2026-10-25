// Included by audio.m. The Meh layer converts MUS; AVAudioSequencer schedules
// standard MIDI independently of display and game ticks, through the system GM synth.
static AVAudioUnitMIDIInstrument *doomMusicInstrument;
static AVAudioMixerNode *doomMusicMixer;
static AVAudioSequencer *doomMusicSequence;
static double doomMusicPosition;
static char doomMusicError[1024];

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
			AVAudioSequencer *sequence=[[AVAudioSequencer alloc] initWithAudioEngine:doomAudioEngine]; NSError *error=nil;
			NSData *data=[[[NSData alloc] initWithBytes:midi->items length:(NSUInteger)midi->length] autorelease];
			if (![sequence loadFromData:data options:AVMusicSequenceLoadSMF_PreserveTracks error:&error]) { [sequence release]; return doomAudioFailure(@"load MIDI score",error); }
			double length=0; for (AVMusicTrack *track in sequence.tracks) { if (track.lengthInBeats>length) length=track.lengthInBeats; }
			if (length<=0) { [sequence release]; return "music: score has no timed events"; }
			for (AVMusicTrack *track in sequence.tracks) {
				track.destinationAudioUnit=doomMusicInstrument; track.loopRange=AVMakeBeatRange(0,length); track.loopingEnabled=YES; track.numberOfLoops=AVMusicTrackLoopCountForever;
			}
			// The new sequencer attaches its score during initialisation, but
			// disposing the old one clears the engine's attachment unconditionally.
			// Restore the replacement score after that teardown has finished.
			MusicSequence replacement=doomAudioEngine.musicSequence;
			[doomMusicSequence stop]; doomMusicReset(); [doomMusicSequence release]; doomMusicSequence=sequence; doomMusicPosition=0;
			doomAudioEngine.musicSequence=replacement;
			doomMusicSequence.currentPositionInBeats=0; [doomMusicSequence prepareToPlay]; return NULL;
		} @catch (NSException *exception) { snprintf(doomMusicError,sizeof doomMusicError,"music: %s",exception.reason.UTF8String); return doomMusicError; }
	}
}
char *doomMusicControl(double volume,bool active) {
	@autoreleasepool {
		if (!isfinite(volume) || volume<0 || volume>1) { return "music: invalid volume"; }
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
