/*
state.scd — Shared application state.

Everything the other files need lives on ~app. Adding a voice later is one
entry in ~app[\tracks] (the name must match a SynthDef) plus that SynthDef.
Patterns, step buttons, and track rows are built by walking this list.
*/

~app = IdentityDictionary.new;

~app[\session] = UniqueID.next;
~app[\steps] = 16;
// MIDI clock is 24 pulses per quarter note. A 16th note is 24/4 = 6 pulses.
~app[\ppqnDiv] = 6;

~app[\tracks] = [
	(
		name: \kick,
		label: "KICK",
		color: Color.fromHexString("E8A838"),
		defaults: (freq: 48, decay: 0.35, fold: 0.45, drive: 2.2, amp: 0.9, pan: 0)
	),
	(
		name: \snare,
		label: "SNARE",
		color: Color.fromHexString("E25B45"),
		defaults: (freq: 180, decay: 0.2, noiseDecay: 0.14, fold: 0.4, rq: 0.4, amp: 0.7, pan: 0)
	),
	(
		name: \hat,
		label: "HAT",
		color: Color.fromHexString("3EC8C5"),
		defaults: (freq: 320, decay: 0.07, fold: 0.35, hpf: 7000, amp: 0.4, pan: 0.15)
	)
];

~app[\patterns] = IdentityDictionary.new;
~app[\tracks].do { |tr|
	~app[\patterns][tr[\name]] = Array.fill(~app[\steps], { 0 });
};

// A short pattern so the first pass is audible. Buttons overwrite these.
[0, 4, 8, 12].do { |i| ~app[\patterns][\kick][i] = 1 };
[4, 12].do { |i| ~app[\patterns][\snare][i] = 1 };
~app[\patterns][\hat] = Array.fill(~app[\steps], { 1 });

~app[\step] = 0;
~app[\tick] = 0;
~app[\playing] = false;
~app[\testMode] = false;
~app[\statusText] = "STOPPED";
~app[\closing] = false;

~app[\theme] = \dark;
~app[\themes] = IdentityDictionary.new;
~app[\themes][\dark] = (
	window: Color.fromHexString("16161A"),
	panel: Color.fromHexString("2A2A32"),
	text: Color.fromHexString("F2F2F4"),
	muted: Color.fromHexString("9A9AA6"),
	stepOff: Color.fromHexString("2E2E36"),
	downbeatOff: Color.fromHexString("3C3C4A"),
	playhead: Color.fromHexString("F4F4F6"),
	onText: Color.fromHexString("1A1A1E")
);
~app[\themes][\light] = (
	window: Color.fromHexString("F4F1EA"),
	panel: Color.fromHexString("E4DDD2"),
	text: Color.fromHexString("1C1C22"),
	muted: Color.fromHexString("5E5E6A"),
	stepOff: Color.fromHexString("D9D3C8"),
	downbeatOff: Color.fromHexString("C9C2B6"),
	playhead: Color.fromHexString("1C1C22"),
	onText: Color.fromHexString("1A1A1E")
);

// Waveguide controls. tune and decay are seconds; body is Hz; mix is 0–1.
~app[\resonator] = (
	tune: 0.012,
	decay: 1.2,
	body: 1800,
	mix: 0.35
);

// Slider rows. warp \exp uses linexp; \lin uses linlin. min must stay above 0 for \exp.
~app[\resonatorSpecs] = [
	(
		key: \tune,
		label: "TUNE",
		min: 0.001,
		max: 0.04,
		warp: \exp,
		format: { |val| (val * 1000).round(0.1).asString ++ " ms" }
	),
	(
		key: \decay,
		label: "DECAY",
		min: 0.05,
		max: 3.0,
		warp: \exp,
		format: { |val| val.round(0.01).asString ++ " s" }
	),
	(
		key: \body,
		label: "BODY",
		min: 200,
		max: 8000,
		warp: \exp,
		format: { |val| val.round(1).asString ++ " Hz" }
	),
	(
		key: \mix,
		label: "MIX",
		min: 0,
		max: 1,
		warp: \lin,
		format: { |val| (val * 100).round(1).asString ++ "%" }
	)
];

~app[\buses] = IdentityDictionary.new;
~app[\groups] = IdentityDictionary.new;
~app[\synths] = IdentityDictionary.new;
~app[\gui] = IdentityDictionary.new;
~app[\testClock] = nil;
~app[\testRoutine] = nil;
~app[\onCmdPeriod] = nil;

// Replaced by later files. Empty so an early call is harmless.
~app[\initEngine] = {};
~app[\triggerCurrentStep] = {};
~app[\advanceStep] = {};
~app[\resetTransport] = {};
~app[\startTestClock] = {};
~app[\stopTestClock] = {};
~app[\updatePlayhead] = { |step| };
// The GUI replaces this and also refreshes the label. Store the text here
// so a clock message that arrives before the window exists is not lost.
~app[\updateStatus] = { |text|
	~app[\statusText] = text;
};
~app[\syncTestButton] = {};
~app[\paintPlayhead] = {};
~app[\paintTheme] = {};
~app[\applyTheme] = {};
~app[\shutdown] = {};
