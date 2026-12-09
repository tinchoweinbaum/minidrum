/*
gui.scd — Native window.

This file only reads and writes ~app. SynthDef, MIDIIn, and TempoClock live
in the other modules. Slider moves store resonator values and forward them
with .set; they do not build DSP.

The window is created on AppClock. main.scd loads this file from the server
boot routine, and Qt rejects view creation on that thread. Updates that can
arrive from the MIDI clock or the test routine (playhead, status, test
button) are deferred the same way.
*/

~app[\paintPlayhead] = {
	var theme = ~app[\themes][~app[\theme]];
	var activeStep = ~app[\step];
	~app[\gui][\playhead] !? { |heads|
		heads.do { |view, i|
			var active = i == activeStep;
			view.background = if (active) {
				theme[\playhead]
			} {
				if ((i % 4) == 0) { theme[\downbeatOff] } { theme[\stepOff] }
			};
			view.stringColor = if (active) { theme[\window] } { theme[\muted] };
		};
	};
};

~app[\updatePlayhead] = { |step|
	{
		~app[\paintPlayhead].value;
	}.defer;
};

~app[\updateStatus] = { |text|
	~app[\statusText] = text;
	{
		~app[\gui][\status] !? { |view| view.string = ~app[\statusText] };
	}.defer;
};

~app[\syncTestButton] = {
	{
		~app[\gui][\testButton] !? { |btn|
			btn.value = if (~app[\testMode] == true) { 1 } { 0 };
		};
	}.defer;
};

~app[\paintTheme] = {
	var name = ~app[\theme];
	var theme = ~app[\themes][name];
	var gui = ~app[\gui];
	var win = gui[\window];
	var pal;

	if (win.isNil or: { win.isClosed }) { ^nil };

	// Palette stays on this window. QtGUI.palette is the IDE theme; leave it.
	pal = if (name == \dark) { QPalette.dark } { QPalette.light };
	pal.window = theme[\window];
	pal.windowText = theme[\text];
	pal.button = theme[\panel];
	pal.buttonText = theme[\text];
	pal.base = theme[\panel];
	pal.baseText = theme[\text];
	pal.highlight = theme[\playhead];
	pal.highlightText = theme[\window];
	win.view.background = theme[\window];
	win.view.palette = pal;

	gui[\title] !? { |view| view.stringColor = theme[\text] };
	gui[\status] !? { |view|
		view.stringColor = theme[\text];
		view.string = ~app[\statusText];
	};
	gui[\sections] !? { |views| views.do { |view| view.stringColor = theme[\muted] } };
	gui[\readouts] !? { |views| views.do { |view| view.stringColor = theme[\text] } };
	gui[\trackLabels] !? { |views|
		views.do { |pair| pair[\view].stringColor = pair[\color] };
	};

	~app[\tracks].do { |tr|
		var row = gui[\buttons][tr[\name]];
		row !? {
			row.do { |btn, i|
				var val = btn.value;
				var off = if ((i % 4) == 0) { theme[\downbeatOff] } { theme[\stepOff] };
				btn.states = [
					["", theme[\onText], off],
					["●", theme[\onText], tr[\color]]
				];
				btn.value = val;
			};
		};
	};

	gui[\themeButton] !? { |btn|
		btn.states = [[
			if (name == \dark) { "LIGHT" } { "DARK" },
			theme[\text],
			theme[\panel]
		]];
	};
	gui[\testButton] !? { |btn|
		var val = btn.value;
		btn.states = [
			["TEST", theme[\text], theme[\panel]],
			["STOP TEST", theme[\onText], theme[\playhead]]
		];
		btn.value = val;
	};

	~app[\paintPlayhead].value;
};

// Safe from the MIDI thread. The theme button is already on AppClock.
~app[\applyTheme] = {
	{ ~app[\paintTheme].value }.defer;
};

{
	var margin = 16, labelW = 78, stepW = 36, stepH = 28, gap = 4;
	var steps = ~app[\steps];
	var nTracks = ~app[\tracks].size;
	var nSpecs = ~app[\resonatorSpecs].size;
	var gridW = (stepW * steps) + (gap * (steps - 1));
	var gridX = margin + labelW + 10;
	var winW = gridX + gridW + margin;
	var playTop = margin + 48;
	var tracksTop = playTop + 28;
	var resTop = tracksTop + (nTracks * 36) + 16;
	var winH = resTop + 26 + (nSpecs * 44) + margin;
	var font = Font(Font.defaultSansFace, 11);
	var fontSmall = Font(Font.defaultSansFace, 9);
	var fontTitle = Font(Font.defaultSansFace, 16);
	var win, buttons, readouts, sections, trackLabels;
	var mapSpec, normValue;

	mapSpec = { |spec, norm|
		var curved = norm.max(0.0001);
		if (spec[\warp] == \exp) {
			curved.linexp(0.0001, 1, spec[\min], spec[\max])
		} {
			norm.linlin(0, 1, spec[\min], spec[\max])
		};
	};
	normValue = { |spec, val|
		if (spec[\warp] == \exp) {
			val.explin(spec[\min], spec[\max], 0.0001, 1)
		} {
			val.linlin(spec[\min], spec[\max], 0, 1)
		};
	};

	win = Window("minidrum", Rect(80, 60, winW, winH));
	buttons = IdentityDictionary.new;
	readouts = Array.new;
	sections = Array.new;
	trackLabels = Array.new;

	~app[\gui][\window] = win;
	~app[\gui][\buttons] = buttons;
	~app[\gui][\readouts] = readouts;
	~app[\gui][\sections] = sections;
	~app[\gui][\trackLabels] = trackLabels;
	~app[\gui][\playhead] = Array.fill(steps, { nil });

	~app[\gui][\title] = StaticText(win, Rect(margin, margin, 200, 24))
		.string_("MINIDRUM")
		.font_(fontTitle)
		.align_(\left);

	~app[\gui][\status] = StaticText(win, Rect(margin + 200, margin + 4, 220, 20))
		.string_(~app[\statusText])
		.font_(font)
		.align_(\left);

	~app[\gui][\themeButton] = Button(win, Rect(winW - margin - 188, margin, 88, 28))
		.font_(font)
		.action_({
			~app[\theme] = if (~app[\theme] == \dark) { \light } { \dark };
			~app[\applyTheme].value;
		});

	~app[\gui][\testButton] = Button(win, Rect(winW - margin - 92, margin, 92, 28))
		.font_(font)
		.action_({ |btn|
			if (btn.value == 1) {
				~app[\startTestClock].value;
			} {
				~app[\stopTestClock].value(false);
				~app[\playing] = false;
				~app[\updateStatus].value("STOPPED");
			};
		});

	sections.add(
		StaticText(win, Rect(margin, playTop - 2, labelW, 18))
			.string_("STEP")
			.font_(fontSmall)
			.align_(\left)
	);

	steps.do { |i|
		var x = gridX + (i * (stepW + gap));
		~app[\gui][\playhead][i] = StaticText(win, Rect(x, playTop, stepW, 16))
			.string_((i + 1).asString)
			.font_(fontSmall)
			.align_(\center);
	};

	~app[\tracks].do { |tr, row|
		var trackName = tr[\name];
		var y = tracksTop + (row * 36);
		var label = StaticText(win, Rect(margin, y + 4, labelW, stepH))
			.string_(tr[\label])
			.font_(font)
			.align_(\left);
		trackLabels.add((view: label, color: tr[\color]));
		buttons[trackName] = Array.fill(steps, { |step|
			var x = gridX + (step * (stepW + gap));
			Button(win, Rect(x, y, stepW, stepH))
				.font_(font)
				.states_([
					["", Color.black, Color.gray(0.3)],
					["●", Color.black, tr[\color]]
				])
				.value_(~app[\patterns][trackName][step])
				.action_({ |btn|
					~app[\patterns][trackName][step] = btn.value;
				});
		});
	};

	sections.add(
		StaticText(win, Rect(margin, resTop, 160, 18))
			.string_("RESONATOR")
			.font_(fontSmall)
			.align_(\left)
	);

	~app[\resonatorSpecs].do { |spec, row|
		var y = resTop + 26 + (row * 44);
		var key = spec[\key];
		var readout = StaticText(win, Rect(winW - margin - 88, y + 4, 88, 22))
			.string_(spec[\format].value(~app[\resonator][key]))
			.font_(font)
			.align_(\right);
		sections.add(
			StaticText(win, Rect(margin, y + 4, labelW, 22))
				.string_(spec[\label])
				.font_(font)
				.align_(\left)
		);
		readouts.add(readout);
		Slider(win, Rect(gridX, y, gridW - 100, 28))
			.orientation_(\horizontal)
			.value_(normValue.value(spec, ~app[\resonator][key]))
			.action_({ |sl|
				var val = mapSpec.value(spec, sl.value);
				~app[\resonator][key] = val;
				~app[\synths][\resonator] !? { |syn| syn.set(key, val) };
				readout.string = spec[\format].value(val);
			});
	};

	win.onClose = { ~app[\shutdown].value(false) };
	~app[\paintTheme].value;
	win.front;
}.defer;
