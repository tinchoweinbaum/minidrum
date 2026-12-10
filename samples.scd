/*
samples.scd — Session-owned, in-memory sample tracks.

PlayBuf's channel count is fixed when the SynthDef is built. Keep two players
and send both to the same stereo drum bus as the synthesized instruments.
*/
(
var app = ~app, server = s, pending = IdentitySet.new;
var active, notify, release, cancelLoads, onCmdPeriod, install;

[\minidrumSampleMono, \minidrumSampleStereo].do { |name, i|
	SynthDef(name, { |out = 0, bufnum = 0, amp = 1|
		var sig = PlayBuf.ar(i + 1, bufnum, BufRateScale.kr(bufnum), doneAction: Done.freeSelf);
		Out.ar(out, if(i == 0) { sig ! 2 } { sig } * amp);
	}).add;
};

active = { (~app === app) and: { app[\session].notNil } };
notify = { |key, message|
	{ if(active.value) { app[key].value(message) } }.defer;
};
release = { |buf|
	// A reboot may already have invalidated this buffer and reused its number.
	if(buf.bufnum.notNil and: { Buffer.cachedBufferAt(server, buf.bufnum) === buf }) {
		buf.free;
	};
};
cancelLoads = {
	pending.do(release);
	pending.clear;
};
onCmdPeriod = {
	// Cmd-. clears waiting routines and frees voices, but not loaded buffers.
	cancelLoads.value;
	notify.value(\refreshTracks);
};
CmdPeriod.add(onCmdPeriod);

install = { |buf|
	var name, label = buf.path.basename, suffix = 1, track;
	while {
		name = ("sample" ++ UniqueID.next).asSymbol;
		app[\tracks].any { |tr| tr[\name] == name }
	};
	while { app[\tracks].any { |tr| tr[\label] == label } } {
		suffix = suffix + 1;
		label = "% (%)".format(buf.path.basename, suffix);
	};
	track = (
		kind: \sample, name: name, label: label, color: Color.fromHexString("67B7AC"),
		defaults: (amp: 1), buffer: buf, path: buf.path,
		synthDef: if(buf.numChannels == 1) { \minidrumSampleMono } { \minidrumSampleStereo }
	);
	app[\patterns][name] = Array.fill(app[\steps], 0);
	app[\tracks].add(track);
	notify.value(\refreshTracks);
};

app[\addSample] = { |path|
	var file, buf, resolved;
	if(active.value) {
		try {
			if(path.isString.not or: { path.isEmpty }) { Error("Choose an audio file.").throw };
			// Resolve via the filesystem: SC 3.13's String:absolutePath on
			// Windows can prefix the working directory to Qt paths like C:/kit/hit.wav.
			resolved = File.realpath(path.standardizePath);
			if(resolved.isNil) { Error("File not found: " ++ path.basename).throw };
			path = resolved;
			if(File.type(path) != \regular) { Error("Not a regular file: " ++ path.basename).throw };
			file = SoundFile.openRead(path);
			if(file.isNil) { Error("Unreadable audio file: " ++ path.basename).throw };
			file.close;
			if(file.numFrames < 1) { Error("The audio file is empty.").throw };
			if([1, 2].includes(file.numChannels).not) { Error("Choose a mono or stereo file.").throw };
			if(server.serverRunning.not) { Error("The audio server is not running.").throw };

			buf = Buffer.new(server);
			pending.add(buf);
			buf.allocRead(path);
			// A failed /b_allocRead has no completion callback. Fence the read,
			// then query the actual slot (also handles a file changed on disk).
			{
				server.sync;
				if(pending.includes(buf)) {
					buf.updateInfo;
					server.sync;
				};
				if(pending.includes(buf)) {
					pending.remove(buf);
					if(active.value and: { (buf.numFrames ? 0) > 0 }
						and: { [1, 2].includes(buf.numChannels) }) {
						install.value(buf);
					} {
						release.value(buf);
						notify.value(\sampleError, "Could not load " ++ path.basename);
					};
				};
			}.fork(SystemClock);
		} { |err|
			if(buf.notNil) { pending.remove(buf); release.value(buf) };
			notify.value(\sampleError, err.errorString);
		};
	};
};

app[\playSample] = { |track, parent, out|
	var buffer = track[\buffer];
	// Group only this track's overlapping hits, so removing it can silence
	// all readers before recycling the buffer without touching another track.
	if (parent.isNil or: { buffer.isNil } or: { buffer.bufnum.isNil }) { ^nil };
	if (track[\parent] !== parent) {
		track[\parent] = parent;
		track[\voices] = Group.head(parent);
	};
	if (track[\voices].notNil) {
		Synth.head(track[\voices], track[\synthDef],
			[\out, out ? 0, \bufnum, buffer] ++ track[\defaults].asPairs);
	};
};

app[\removeSample] = { |name|
	var track = app[\tracks].detect { |tr| (tr[\kind] == \sample) and: { tr[\name] == name } };
	if(active.value and: { track.notNil }) {
		app[\tracks].remove(track);
		app[\patterns].removeAt(name);
		if(track[\parent] === app[\groups][\voices]) { track[\voices] !? { |group| group.free } };
		release.value(track[\buffer]);
		notify.value(\refreshTracks);
	};
};

app[\freeSamples] = {
	CmdPeriod.remove(onCmdPeriod);
	cancelLoads.value;
	// The sequencer has already freed the parent voice group.
	app[\tracks].select { |tr| tr[\kind] == \sample }.do { |tr|
		app[\patterns].removeAt(tr[\name]);
		app[\tracks].remove(tr);
		release.value(tr[\buffer]);
	};
};
)
