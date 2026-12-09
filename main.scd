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

if (dir.isNil) {
	"minidrum: save this file and evaluate it from the saved document.".error;
} {
	if (~app.notNil and: { ~app[\shutdown].notNil }) {
		~app[\shutdown].value;
	};
	s.waitForBoot {
		(dir +/+ "state.scd").load;
		(dir +/+ "synths.scd").load;
		s.sync;
		~app[\initEngine].value;
		(dir +/+ "sequencer.scd").load;
		(dir +/+ "midi.scd").load;
		(dir +/+ "gui.scd").load;
		"minidrum ready. Minilogue is clock master. TEST runs at 120 BPM.".postln;
	};
};
)
