/*
state.scd — Shared application state.

Everything the other files need lives on ~app. Individual instruments live in
the instruments/ folder and register themselves via ~app[\registerInstrument].
Patterns, step buttons, and track rows are built dynamically from ~app[\tracks].
*/

~app = IdentityDictionary.new;

~app[\session] = UniqueID.next;
~app[\steps] = 16;
// MIDI clock is 24 pulses per quarter note. A 16th note is 24/4 = 6 pulses.
~app[\ppqnDiv] = 6;

// Preferred load order for instruments/*.scd. Any additional .scd files placed
// in instruments/ are loaded automatically after these in alphabetical order.
~app[\instrumentOrder] = ["kick.scd", "snare.scd", "hat.scd"];

~app[\tracks] = List.new;
~app[\patterns] = IdentityDictionary.new;

// Called by each instruments/*.scd file. If the instrument is already loaded,
// updates its metadata/defaults in place so live edits preserve the pattern.
~app[\registerInstrument] = { |spec|
	var name = spec[\name];
	var existing = ~app[\tracks].detect { |tr| tr[\name] == name };
	var pattern;

	if (existing.notNil) {
		existing[\label] = spec[\label] ? existing[\label];
		existing[\color] = spec[\color] ? existing[\color];
		existing[\defaults] = spec[\defaults] ? existing[\defaults];
	} {
		~app[\tracks].add((
			name: name,
			label: spec[\label] ? name.asString.toUpper,
			color: spec[\color] ? Color.fromHexString("E8A838"),
			defaults: spec[\defaults] ? ()
		));
		pattern = Array.fill(~app[\steps], { 0 });
		spec[\initialSteps] !? { |indices|
			indices.do { |i|
				if ((i >= 0) and: { i < ~app[\steps] }) {
					pattern[i] = 1;
				};
			};
		};
		~app[\patterns][name] = pattern;
	};
};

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
