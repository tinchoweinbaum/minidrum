/*
sequencer.scd — Step advance, voice triggering, and the 120 BPM test clock.

The MIDI slave and the test clock both call triggerCurrentStep. They do not
run together: the test clock clears ~app[\playing], and MIDI Start/Continue
stops the test clock.
*/

var app = ~app;

~app[\triggerCurrentStep] = {
	var step = ~app[\step];
	// Production leaves buses[\drum] unset so voices write dry to hardware 0.
	var out = ~app[\buses][\drum] ? 0;
	var group = ~app[\groups][\voices];
	// Snapshot the list: Add sample can append a row while TEST is advancing.
	var tracks = ~app[\tracks].asArray;

	if (group.notNil) {
		tracks.do { |tr|
			var pattern = ~app[\patterns][tr[\name]];
			if (pattern.notNil and: { pattern[step] == 1 }) {
				if (tr[\kind] == \sample) {
					~app[\playSample].value(tr, group, out);
				} {
					Synth.head(group, tr[\name], [\out, out] ++ tr[\defaults].asPairs);
				};
			};
		};
	};
	~app[\updatePlayhead].value(step);
};

~app[\advanceStep] = {
	~app[\step] = (~app[\step] + 1).wrap(0, ~app[\steps] - 1);
};

~app[\resetTransport] = {
	~app[\step] = 0;
	~app[\tick] = 0;
	~app[\updatePlayhead].value(0);
};

~app[\stopTestClock] = { |updateGui = true|
	~app[\testMode] = false;
	~app[\testRoutine] !? { |routine| routine.stop };
	~app[\testRoutine] = nil;
	~app[\testClock] !? { |clock| clock.stop };
	~app[\testClock] = nil;
	if (updateGui == true) { ~app[\syncTestButton].value };
};

~app[\startTestClock] = {
	// Drop any previous routine first, without flashing the button off.
	~app[\stopTestClock].value(false);
	// MIDI clock must not advance steps while this clock owns the transport.
	~app[\playing] = false;
	~app[\testMode] = true;
	~app[\updateStatus].value("TEST 120 BPM");
	~app[\syncTestButton].value;
	// Tempo 2 = 120 quarter-notes per minute. 0.25 beats is one 16th note.
	// The routine is stored before it is scheduled: Routine.play does not
	// return the routine. delta 0 runs on the next clock pass. The default
	// quant of Routine.play is one beat, which would wait for a downbeat.
	~app[\testClock] = TempoClock.new(120 / 60);
	~app[\testRoutine] = Routine({
		inf.do {
			~app[\triggerCurrentStep].value;
			~app[\advanceStep].value;
			0.25.wait;
		};
	});
	~app[\testClock].sched(0, ~app[\testRoutine]);
};

~app[\shutdown] = { |closeWindow = true|
	var win;
	if (app[\session].notNil) {
		app[\closing] = true;
		app[\session] = nil;
		app[\playing] = false;
		app[\stopTestClock].value(false);
		app[\onCmdPeriod] !? { |func| CmdPeriod.remove(func) };
		app[\onCmdPeriod] = nil;
		MIDIIn.sysrt = nil;
		app[\synths][\resonator] !? { |node| node.free };
		app[\synths][\resonator] = nil;
		app[\groups][\voices] !? { |node| node.free };
		app[\groups][\voices] = nil;
		app[\freeSamples].value;
		app[\buses][\drum] !? { |bus| bus.free };
		app[\buses][\drum] = nil;
		win = app[\gui][\window];
		app[\gui][\window] = nil;
		{
			app[\closeEditors].value;
			app[\closeDialogs].value;
			if (closeWindow and: { win.notNil and: { win.isClosed.not } }) {
				win.onClose = nil;
				win.close;
			};
		}.defer;
	};
};
