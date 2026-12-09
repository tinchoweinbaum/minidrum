/*
instruments/hat.scd — Hi-hat voice.

High-pass filtered white noise mixed with detuned metallic pulse oscillators,
wavefolding (fold2), and soft-clipping (tanh).

Evaluate this file standalone in scide (Ctrl+Return) while minidrum is running
to hot-reload the SynthDef and update its defaults live without losing your
current step pattern.
*/

(
SynthDef(\hat, {
	|out = 0, freq = 320, decay = 0.07, fold = 0.35, hpf = 7000, amp = 0.4, pan = 0.15, metalBlend = 0.5|
	var ampEnv = EnvGen.kr(Env.perc(0.001, decay, 1, -4), doneAction: 2);
	var noise = HPF.ar(WhiteNoise.ar, hpf);
	var metal = Mix([
		Pulse.ar(freq * 2.03, 0.3),
		Pulse.ar(freq * 3.0, 0.42),
		Pulse.ar(freq * 4.97, 0.55),
		Pulse.ar(freq * 7.41, 0.25)
	]) * 0.18;
	// At the midpoint the original noise and metallic bank gains are unchanged.
	var mixed = (noise * ((1 - metalBlend) * 1.1)) + (metal * (metalBlend * 2));
	var thresh = fold.linlin(0, 1, 0.8, 0.05);
	var shaped = tanh(mixed.fold2(thresh) * 1.8);
	Out.ar(out, Pan2.ar(shaped * ampEnv * amp, pan));
}).add;

if (~app.notNil and: { ~app[\registerInstrument].notNil }) {
	~app[\registerInstrument].value((
		name: \hat,
		label: "HAT",
		color: Color.fromHexString("3EC8C5"),
		defaults: (freq: 320, decay: 0.07, fold: 0.35, hpf: 7000, amp: 0.4, pan: 0.15, metalBlend: 0.5),
		params: [
			(key: \metalBlend, label: "Noise → metal", min: 0, max: 1, unit: \percent),
			(key: \freq, label: "Metal pitch", min: 80, max: 1600, warp: \exp, unit: \hz),
			(key: \hpf, label: "Noise high-pass", min: 500, max: 16000, warp: \exp, unit: \hz),
			(key: \decay, label: "Decay", min: 0.01, max: 1, warp: \exp, unit: \ms),
			(key: \fold, label: "Wavefold", min: 0, max: 1, unit: \percent),
			(key: \amp, label: "Level", min: 0, max: 1, unit: \percent),
			(key: \pan, label: "Pan", min: -1, max: 1, unit: \pan)
		],
		initialSteps: (0..15)
	));
};
)
