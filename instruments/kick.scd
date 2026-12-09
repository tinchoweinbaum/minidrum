/*
instruments/kick.scd — Kick voice.

Pitched sine + triangle oscillator with a fast exponential pitch drop,
wavefolding (fold2), and soft-clipping (tanh).

Evaluate this file standalone in scide (Ctrl+Return) while minidrum is running
to hot-reload the SynthDef and update its defaults live without losing your
current step pattern.
*/

(
SynthDef(\kick, {
	|out = 0, freq = 48, decay = 0.35, fold = 0.45, drive = 2.2, amp = 0.9, pan = 0, oscBlend = 0.5|
	var ampEnv = EnvGen.kr(Env.perc(0.001, decay), doneAction: 2);
	var pitch = EnvGen.kr(Env([freq * 8, freq], [0.04], \exp));
	var osc = (SinOsc.ar(pitch) * (1 - oscBlend)) + (LFTri.ar(pitch) * oscBlend);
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
		defaults: (freq: 48, decay: 0.35, fold: 0.45, drive: 2.2, amp: 0.9, pan: 0, oscBlend: 0.5),
		params: [
			(key: \oscBlend, label: "Sine → triangle", min: 0, max: 1, unit: \percent),
			(key: \freq, label: "Base pitch", min: 25, max: 180, warp: \exp, unit: \hz),
			(key: \decay, label: "Decay", min: 0.02, max: 2, warp: \exp, unit: \ms),
			(key: \fold, label: "Wavefold", min: 0, max: 1, unit: \percent),
			(key: \drive, label: "Drive", min: 0.2, max: 8, warp: \exp),
			(key: \amp, label: "Level", min: 0, max: 1, unit: \percent),
			(key: \pan, label: "Pan", min: -1, max: 1, unit: \pan)
		],
		initialSteps: [0, 4, 8, 12]
	));
};
)
