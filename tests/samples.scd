// Run with sclang tests/samples.scd and an available audio device/JACK.
// Uses its own server, temporary fixtures, and no MIDI or GUI.
(
var dir = thisProcess.nowExecutingPath.dirname.dirname;
var tmp = PathName.tmp +/+ ("minidrum-samples-" ++ thisProcess.pid);
var paths = [1, 2, 3].collect { |n| "%-%.wav".format(tmp, n) };
var check = { |ok, why| if(ok.not) { Error(why).throw } };
var waitUntil = { |condition|
	var deadline = Main.elapsedTime + 4;
	while { condition.value.not and: { Main.elapsedTime < deadline } } { 0.01.wait };
	check.value(condition.value, "Timed out waiting for sample state");
};
var start, recordHit;
var errors = List.new;

s = Server(\minidrumSampleTest, NetAddr("127.0.0.1", 57237));
Server.default = s;
start = {
	(dir +/+ "state.scd").load;
	(dir +/+ "sequencer.scd").load;
	(dir +/+ "samples.scd").load;
	~app[\sampleError] = { |message| errors.add(message) };
	~app[\buses][\drum] = Bus.audio(s, 2);
	~app[\groups][\voices] = Group.head(s);
};

recordHit = { |track, expected|
	var bus = ~app[\buses][\drum], parent = ~app[\groups][\voices];
	var pattern = ~app[\patterns][track[\name]];
	var capture = Buffer.alloc(s, (s.sampleRate * 0.32).asInteger, 2);
	s.sync;
	pattern[0] = 1;
	s.makeBundle(nil, {
		Synth.after(parent, \minidrumCapture, [\bus, bus, \buf, capture]);
		~app[\triggerCurrentStep].value;
	});
	pattern[0] = 0;
	0.35.wait;
	// Quarter-second fixture at half server rate: still sounding at 0.19s,
	// finished by 0.30s. Check both channels on the private bus.
	[0.19, 0.30].do { |sec, i|
		var values, want = if(i == 0) { expected } { [0, 0] };
		capture.getn((sec * s.sampleRate).asInteger * 2, 2, { |data| values = data });
		waitUntil.value({ values.notNil });
		check.value((values - want).abs.maxItem < 0.001, "Wrong bus audio: " ++ values);
	};
	capture.free;
};

s.waitForBoot({
	var mono, stereo, repeat, old, buffers, request, pickerPath;
	var rate = (s.sampleRate / 2).asInteger, status = 0;
	try {
		paths.do { |path, i|
			var channels = i + 1, vals = [0.25, -0.5, 0.125];
			var file = SoundFile.openWrite(path, "WAV", "float", channels, rate);
			file.writeData(FloatArray.fill((rate div: 4) * channels, { |n| vals[n % channels] }));
			file.close;
		};
		start.value;
		SynthDef(\minidrumCapture, { |bus, buf|
			RecordBuf.ar(In.ar(bus, 2), buf, loop: 0, doneAction: Done.freeSelf);
		}).add;
		s.sync;
		[nil, tmp, dir +/+ "state.scd", paths[2]].do { |bad| ~app[\addSample].value(bad) };
		waitUntil.value({ errors.size == 4 });
		["Choose an audio file", "File not found", "Unreadable audio file", "mono or stereo"].do { |reason|
			check.value(errors.any { |msg| msg.contains(reason) }, "Missing error detail: " ++ reason);
		};
		// Pass language-side validation, then lose the file before scsynth
		// gets /b_allocRead. This never runs a Buffer.read completion action.
		File.copy(paths[0], tmp);
		request = s.makeBundle(false, { ~app[\addSample].value(tmp) });
		File.delete(tmp);
		s.listSendBundle(nil, request);
		waitUntil.value({ errors.size == 5 });
		check.value(~app[\tracks].isEmpty, "Invalid file created a track");

		// Qt may return C:/... instead of C:\... on Windows. Both spellings
		// must read the same file, but each import still owns a separate row.
		pickerPath = if(Platform.name == \windows) { paths[0].replace("\\", "/") } { paths[0] };
		[pickerPath, paths[1], paths[0]].do { |path| ~app[\addSample].value(path) };
		waitUntil.value({ ~app[\tracks].size == 3 });
		#mono, repeat = ~app[\tracks].select { |tr| tr[\path] == File.realpath(paths[0]) };
		stereo = ~app[\tracks].detect { |tr| tr[\path] == File.realpath(paths[1]) };
		check.value(mono[\name] != repeat[\name], "Repeated file reused track name");
		~app[\tracks].do { |tr| check.value(~app[\patterns][tr[\name]] == (0 ! 16), "Pattern not blank") };
		recordHit.value(mono, [0.25, 0.25]);
		recordHit.value(stereo, [0.25, -0.5]);

		~app[\patterns][mono[\name]][0] = 1;
		~app[\triggerCurrentStep].value;
		~app[\removeSample].value(mono[\name]); // while its player is active
		~app[\removeSample].value(mono[\name]); // repeat is harmless
		check.value(mono[\buffer].bufnum.isNil and: { ~app[\patterns][mono[\name]].isNil }, "Removal leaked");

		~app[\addSample].value(paths[1]); // still pending when Cmd-. clears the clocks
		CmdPeriod.run;
		0.15.wait;
		check.value(~app[\tracks].size == 2, "Interrupted load published a row");
		~app[\groups][\voices] = Group.head(s); // normally initEngine rebuilds this
		recordHit.value(stereo, [0.25, -0.5]);

		old = ~app;
		old[\addSample].value(paths[0]);
		old[\shutdown].value;
		start.value;
		s.sync;
		~app[\addSample].value(paths[1]); // may reuse an old buffer number
		waitUntil.value({ ~app[\tracks].size == 1 });
		recordHit.value(~app[\tracks][0], [0.25, -0.5]);
		check.value(old[\tracks].isEmpty, "Stale load or retained row after replacement");
		~app[\shutdown].value;
		s.sync;
		buffers = List.new;
		Buffer.cachedBuffersDo(s, { |buf| buffers.add(buf) });
		check.value(buffers.isEmpty, "Buffers remain after shutdown");
		"Sample lifecycle and bus audio: PASS".postln;
	} { |err| err.reportError; status = 1 };
	paths.do { |path| File.delete(path) };
	s.quit;
	status.exit;
}, onFailure: { 1.exit });
)
