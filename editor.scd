/*
editor.scd — One native synth editor per track.

Each params entry describes a numeric control present in that track's defaults:
key, label, min, max, optional warp (\lin or \exp), and optional display unit.
The sequencer reads defaults when it creates a hit; no running node is changed.
*/

(
var app = ~app, windows = IdentityDictionary.new;
var width = 448, rowH = 34, rowsTop = 76;
var format, draw;

app[\gui][\editors] = windows;

format = { |value, unit|
	switch(unit,
		\hz, { value.round.asInteger.asString ++ " Hz" },
		\ms, { (value * 1000).round.asInteger.asString ++ " ms" },
		\percent, { (value * 100).round.asInteger.asString ++ "%" },
		\pan, {
			var amount = (value * 100).round.asInteger;
			if (amount == 0) { "Center" } {
				if (amount < 0) { "L " } { "R " } ++ amount.abs.asString
			}
		},
		{ value.round(0.01).asString }
	)
};

draw = { |win, track|
	var colors = app[\colors];
	var params = track[\params] ? [];
	var height = rowsTop + (params.size.max(1) * rowH) + 10;
	var font = Font(Font.defaultSansFace, 10);
	win.view.removeAll;
	win.name = "minidrum — " ++ track[\label];
	win.bounds = win.bounds.resizeTo(width, height);
	app[\styleWindow].value(win);

	View(win, Rect(16, 16, 5, 23)).background_(track[\color]);
	StaticText(win, Rect(29, 13, width - 45, 28))
		.string_(track[\label] ++ "  /  SYNTH EDITOR")
		.stringColor_(colors[\text]).font_(Font(Font.defaultSansFace, 13));
	StaticText(win, Rect(16, 43, width - 32, 20))
		.string_("Changes apply from this voice’s next hit.")
		.stringColor_(colors[\muted]).font_(font);

	params.do { |p, i|
		var key = p[\key], y = rowsTop + (i * rowH);
		var spec = ControlSpec(p[\min], p[\max], p[\warp] ? \lin);
		var value = track[\defaults][key];
		var readout = StaticText(win, Rect(width - 92, y, 76, 24))
			.align_(\right).font_(font).stringColor_(colors[\text])
			.string_(format.value(value, p[\unit]));
		StaticText(win, Rect(16, y, 120, 24))
			.font_(font).stringColor_(colors[\text]).string_(p[\label]);
		Slider(win, Rect(144, y + 1, width - 244, 22))
			.orientation_(\horizontal).value_(spec.unmap(value))
			.action_({ |slider|
				var next = spec.map(slider.value);
				track[\defaults][key] = next;
				readout.string = format.value(next, p[\unit]);
			});
	};
	if (params.isEmpty) {
		StaticText(win, Rect(16, rowsTop, width - 32, 24))
			.string_("This instrument defines no editor controls.")
			.font_(font).stringColor_(colors[\muted]);
	};
};

app[\openEditor] = { |track|
	{
		var name = track[\name], win = windows[name];
		if (app[\session].notNil) {
			if (win.isNil or: { win.isClosed }) {
				var offset = windows.size * 24;
				win = Window("", Rect(160 + offset, 120 + offset, width, 320), false);
				windows[name] = win;
				win.onClose = {
					if (windows[name] === win) { windows.removeAt(name) };
				};
				draw.value(win, track);
			};
			win.unminimize;
			win.front;
		};
	}.defer;
};

// Registering a voice again may replace both defaults and parameter ranges.
app[\refreshEditor] = { |track|
	{
		var win = windows[track[\name]];
		if (app[\session].notNil and: { win.notNil and: { win.isClosed.not } }) {
			draw.value(win, track);
		};
	}.defer;
};

app[\closeEditors] = {
	{
		windows.values.do { |win| if (win.isClosed.not) { win.close } };
		windows.clear;
	}.defer;
};
)
