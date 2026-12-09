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

if (~app.notNil and: { ~app[\registerInstrument].notNil }) {
	~app[\registerInstrument].value((
		name: \snare,
		label: "SNARE",
		color: Color.fromHexString("E25B45"),
		defaults: (freq: 180, decay: 0.2, noiseDecay: 0.14, fold: 0.4, rq: 0.4, amp: 0.7, pan: 0),
		initialSteps: [4, 12]
	));
};
)
