/*
instruments/kick.scd — Kick voice.

Pitched sine + triangle oscillator with a fast exponential pitch drop,
wavefolding (fold2), and soft-clipping (tanh).

Evaluate this file standalone in scide (Ctrl+Return) while minidrum is running
to hot-reload the SynthDef and update its defaults live without losing your
current step pattern.
*/

(
SynthDef(\kick, { |out = 0, freq = 48, decay = 0.35, fold = 0.45, drive = 2.2, amp = 0.9, pan = 0|
	var ampEnv = EnvGen.kr(Env.perc(0.001, decay), doneAction: 2);
	var pitch = EnvGen.kr(Env([freq * 8, freq], [0.04], \exp));
	var osc = (SinOsc.ar(pitch) + LFTri.ar(pitch)) * 0.5;
	// fold is 0–1. A lower fold2 threshold folds harder.
	var thresh = fold.linlin(0, 1, 0.9, 0.08);
	var shaped = tanh(osc.fold2(thresh) * drive);
	Out.ar(out, Pan2.ar(shaped * ampEnv * amp, pan));
}).add;

if (~app.notNil and: { ~app[\registerInstrument].notNil }) {
	~app[\registerInstrument].value((
		name: \kick,
		label: "KICK",
		color: Color.fromHexString("E8A838"),
		defaults: (freq: 48, decay: 0.35, fold: 0.45, drive: 2.2, amp: 0.9, pan: 0),
		initialSteps: [0, 4, 8, 12]
	));
};
)
