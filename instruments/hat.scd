/*
instruments/hat.scd — Hi-hat voice.

High-pass filtered white noise mixed with detuned metallic pulse oscillators,
wavefolding (fold2), and soft-clipping (tanh).

Evaluate this file standalone in scide (Ctrl+Return) while minidrum is running
to hot-reload the SynthDef and update its defaults live without losing your
current step pattern.
*/

(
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

if (~app.notNil and: { ~app[\registerInstrument].notNil }) {
	~app[\registerInstrument].value((
		name: \hat,
		label: "HAT",
		color: Color.fromHexString("3EC8C5"),
		defaults: (freq: 320, decay: 0.07, fold: 0.35, hpf: 7000, amp: 0.4, pan: 0.15),
		initialSteps: (0..15)
	));
};
)
