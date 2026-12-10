/*
main.scd — Entry point.

Open this file in SuperCollider IDE and evaluate the block (Ctrl+Return).
The interpreter has to stay alive for the Qt window and the MIDI callbacks.

The Korg Minilogue is the MIDI clock master (USB-MIDI). This patch is the
slave: it follows Clock, Start, Continue, and Stop. Press TEST to run the
pattern at 120 BPM when the synth is unplugged.

nowExecutingPath is only set while this file is executing. waitForBoot runs
later, on SystemClock, so the directory is captured before that yield.
Re-evaluating the block shuts the previous session down first.
*/

(
var dir = thisProcess.nowExecutingPath !? { |path| path.dirname };
var app, active;

if (dir.isNil) {
	"minidrum: save this file and evaluate it from the saved document.".error;
} {
	if (~app.notNil and: { ~app[\shutdown].notNil }) {
		~app[\shutdown].value;
	};
	(dir +/+ "state.scd").load;
	(dir +/+ "sequencer.scd").load;
	app = ~app;
	active = { (~app === app) and: { app[\session].notNil } };
	s.waitForBoot {
		if(active.value) {
			(dir +/+ "synths.scd").load;
			(dir +/+ "samples.scd").load;
			s.sync;
			// A second evaluation can replace this session at either yield.
			if(active.value) {
				app[\initEngine].value;
				// The sound editor and TEST clock also work on audio-only systems
				// (for example Linux without an ALSA sequencer device).
				try {
					(dir +/+ "midi.scd").load;
				} { |err|
					if (err.isKindOf(PrimitiveFailedError) and: { err.receiver === MIDIClient }) {
						"MIDI unavailable; use TEST to play the pattern.".warn;
					} { err.throw };
				};
				(dir +/+ "editor.scd").load;
				(dir +/+ "gui.scd").load;
				"minidrum ready. Minilogue is clock master. TEST runs at 120 BPM.".postln;
			};
		};
	};
};
)
