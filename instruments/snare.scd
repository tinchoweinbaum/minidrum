/*
instruments/snare.scd — Snare voice.

Pitched sine body mixed with bandpass-filtered white noise, wavefolding
(fold2), and soft-clipping (tanh).

Evaluate this file standalone in scide (Ctrl+Return) while minidrum is running
to hot-reload the SynthDef and update its defaults live without losing your
current step pattern.
*/

(
SynthDef(\snare, {
	|out = 0, freq = 180, decay = 0.2, noiseDecay = 0.14, fold = 0.4, rq = 0.4, amp = 0.7, pan = 0, noiseBlend = 0.5|
	var bodyEnv = EnvGen.kr(Env.perc(0.001, decay), doneAction: 2);
	var noiseEnv = EnvGen.kr(Env.perc(0.001, noiseDecay));
	var pitch = EnvGen.kr(Env([freq * 2.2, freq], [0.03], \exp));
	var body = SinOsc.ar(pitch);
	var noise = BPF.ar(WhiteNoise.ar, freq * 12, rq);
	// At the midpoint the original gains are 0.7 for body and 1 for noise.
	var mixed = (body * ((1 - noiseBlend) * 1.4)) + (noise * noiseEnv * (noiseBlend * 2));
	var thresh = fold.linlin(0, 1, 0.85, 0.07);
	var shaped = tanh(mixed.fold2(thresh) * 1.6);
	Out.ar(out, Pan2.ar(shaped * bodyEnv * amp, pan));
}).add;

if (~app.notNil and: { ~app[\registerInstrument].notNil }) {
	~app[\registerInstrument].value((
		name: \snare,
		label: "SNARE",
		color: Color.fromHexString("E25B45"),
		defaults: (freq: 180, decay: 0.2, noiseDecay: 0.14, fold: 0.4, rq: 0.4, amp: 0.7, pan: 0, noiseBlend: 0.5),
		params: [
			(key: \noiseBlend, label: "Body → noise", min: 0, max: 1, unit: \percent),
			(key: \freq, label: "Body pitch", min: 60, max: 600, warp: \exp, unit: \hz),
			(key: \decay, label: "Decay", min: 0.02, max: 1.5, warp: \exp, unit: \ms),
			(key: \noiseDecay, label: "Noise decay", min: 0.01, max: 1, warp: \exp, unit: \ms),
			(key: \rq, label: "Noise bandwidth", min: 0.03, max: 1, warp: \exp),
			(key: \fold, label: "Wavefold", min: 0, max: 1, unit: \percent),
			(key: \amp, label: "Level", min: 0, max: 1, unit: \percent),
			(key: \pan, label: "Pan", min: -1, max: 1, unit: \pan)
		],
		initialSteps: [4, 12]
	));
};
)
