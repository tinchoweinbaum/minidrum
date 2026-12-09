/*
synths.scd — SynthDefs and the audio graph.

Signal flow (node order on the server):

  voice group (head)
      kick / snare / hat, each with doneAction: 2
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

// --- Kick: pitched sine + triangle, exponential drop, fold, tanh -----------
SynthDef(\kick, { |out = 0, freq = 48, decay = 0.35, fold = 0.45, drive = 2.2, amp = 0.9, pan = 0|
	var ampEnv = EnvGen.kr(Env.perc(0.001, decay), doneAction: 2);
	var pitch = EnvGen.kr(Env([freq * 8, freq], [0.04], \exp));
	var osc = (SinOsc.ar(pitch) + LFTri.ar(pitch)) * 0.5;
	// fold is 0–1. A lower fold2 threshold folds harder.
	var thresh = fold.linlin(0, 1, 0.9, 0.08);
	var shaped = tanh(osc.fold2(thresh) * drive);
	Out.ar(out, Pan2.ar(shaped * ampEnv * amp, pan));
}).add;

// --- Snare: sine body + band-passed noise, then fold and tanh --------------
SynthDef(\snare, {
	|out = 0, freq = 180, decay = 0.2, noiseDecay = 0.14, fold = 0.4, rq = 0.4, amp = 0.7, pan = 0|
	var bodyEnv = EnvGen.kr(Env.perc(0.001, decay), doneAction: 2);
	var noiseEnv = EnvGen.kr(Env.perc(0.001, noiseDecay));
	var pitch = EnvGen.kr(Env([freq * 2.2, freq], [0.03], \exp));
	var body = SinOsc.ar(pitch);
	var noise = BPF.ar(WhiteNoise.ar, freq * 12, rq);
	var mixed = (body * 0.7) + (noise * noiseEnv);
	var thresh = fold.linlin(0, 1, 0.85, 0.07);
	var shaped = tanh(mixed.fold2(thresh) * 1.6);
	Out.ar(out, Pan2.ar(shaped * bodyEnv * amp, pan));
}).add;

// --- Hat: high-passed noise + detuned pulses, then fold and tanh -----------
SynthDef(\hat, { |out = 0, freq = 320, decay = 0.07, fold = 0.35, hpf = 7000, amp = 0.4, pan = 0.15|
	var ampEnv = EnvGen.kr(Env.perc(0.001, decay, 1, -4), doneAction: 2);
	var noise = HPF.ar(WhiteNoise.ar, hpf);
	var metal = Mix([
		Pulse.ar(freq * 2.03, 0.3),
		Pulse.ar(freq * 3.0, 0.42),
		Pulse.ar(freq * 4.97, 0.55),
		Pulse.ar(freq * 7.41, 0.25)
	]) * 0.18;
	var mixed = (noise * 0.55) + metal;
	var thresh = fold.linlin(0, 1, 0.8, 0.05);
	var shaped = tanh(mixed.fold2(thresh) * 1.8);
	Out.ar(out, Pan2.ar(shaped * ampEnv * amp, pan));
}).add;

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
