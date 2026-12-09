/*
synths.scd — Audio graph, waveguide resonator, and instrument loader.

Signal flow (node order on the server):

  voice group (head)
      voices loaded from instruments/, each with doneAction: 2
      Out -> stereo audio bus ~app[\buses][\drum]
  \waveguide (immediately after the voice group)
      In from that bus
      CombC short-delay feedback (the waveguide)
      LeakDC, then LPF body filter
      equal-power dry/wet
      Limiter
      Out -> hardware bus 0

Hits must be created with Synth.head on the voice group. That keeps them
upstream of the resonator. They never write to the hardware outputs.
*/

~app[\initEngine] = {
	var res;

	if (s.serverRunning.not) { ^nil };

	// Node.free sends /n_free. isRunning stays false unless a watcher is
	// registered, so it cannot be used to decide whether the node exists.
	~app[\synths][\resonator] !? { |node| node.free };
	~app[\groups][\voices] !? { |node| node.free };
	~app[\buses][\drum] !? { |bus| bus.free };

	~app[\buses][\drum] = Bus.audio(s, 2);
	// Head of the default group. The resonator is placed just after this
	// group, so every voice in the group is summed before CombC reads the bus.
	~app[\groups][\voices] = Group.new(s, \addToHead);
	res = ~app[\resonator];
	~app[\synths][\resonator] = Synth.after(~app[\groups][\voices], \waveguide, [
		\inBus, ~app[\buses][\drum],
		\out, 0,
		\tune, res[\tune],
		\decay, res[\decay],
		\body, res[\body],
		\mix, res[\mix]
	]);
};

// Cmd-. frees nodes after these handlers return, and it clears SystemClock
// first. Rebuild on a later tick. session is read when Cmd-. happens, so a
// reload during that delay no longer matches and does not start a second engine.
~app[\onCmdPeriod] = {
	var session = ~app[\session];
	SystemClock.sched(0.1, {
		if (~app.notNil and: { ~app[\session] == session }) {
			~app[\initEngine].value;
		};
		nil
	});
};
CmdPeriod.add(~app[\onCmdPeriod]);

// --- Load individual percussion voices from instruments/*.scd --------------
{
	var baseDir = thisProcess.nowExecutingPath !? { |path| path.dirname };
	var instrumentsDir, loaded, allFiles;

	if (baseDir.notNil) {
		instrumentsDir = baseDir +/+ "instruments";
		loaded = Set.new;

		// Load preferred order first so track rows stay predictable.
		(~app[\instrumentOrder] ? []).do { |filename|
			var filePath = instrumentsDir +/+ filename;
			if (File.exists(filePath)) {
				filePath.load;
				loaded.add(filename);
			};
		};

		// Auto-load any additional instruments dropped into instruments/.
		allFiles = (instrumentsDir +/+ "*.scd").pathMatch.sort;
		allFiles.do { |filePath|
			var filename = filePath.basename;
			if (loaded.includes(filename).not) {
				filePath.load;
				loaded.add(filename);
			};
		};
	};
}.value;

// --- Persistent waveguide. delay time must stay inside maxdelaytime (0.1) --
SynthDef(\waveguide, { |inBus = 0, out = 0, tune = 0.012, decay = 1.2, body = 1800, mix = 0.35|
	var dry = In.ar(inBus, 2);
	var tuned = tune.clip(0.001, 0.04).lag(0.03);
	// Right channel is stretched slightly so the loop has a stereo body.
	var delayR = (tuned * 1.015).clip(0.001, 0.04);
	var ring = decay.clip(0.05, 3.0).lag(0.05);
	var cutoff = body.clip(200, 8000).lag(0.05);
	var wetAmt = mix.clip(0.0, 1.0).lag(0.05);
	var wet = [
		CombC.ar(dry[0], 0.1, tuned, ring),
		CombC.ar(dry[1], 0.1, delayR, ring)
	];
	var mixed;
	wet = LeakDC.ar(wet);
	wet = LPF.ar(wet, cutoff);
	// Equal-power crossfade. mix 0 is dry, mix 1 is the waveguide only.
	mixed = (dry * (1 - wetAmt).sqrt) + (wet * wetAmt.sqrt);
	Out.ar(out, Limiter.ar(mixed, 0.95, 0.01));
}).add;
