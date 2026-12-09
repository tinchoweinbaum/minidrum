/*
midi.scd — MIDI slave.

The Korg Minilogue is the clock master over USB-MIDI. This file only listens.
MIDIClient.init runs once per language session. Hardware inputs are connected
after that; the ALSA System timer and SuperCollider's own ports are left alone.

MIDIIn.sysrt is called as { |src, index, val| }. The index is the system
real-time type (see MIDIFunc *sysrt):

  8   Clock      24 pulses per quarter note
  10  Start      rewind and play
  11  Continue   play from the current tick and step
  12  Stop       stop at once, leave the position where it is

A 16th note is 6 clocks (24 / 4). Playback triggers when tick is 0, 6, 12...
and then advances. The first clock after Start therefore hits step 0, and a
tempo change on the Minilogue is heard on the next 16th with no smoothing.
Start itself does not trigger: the clock that follows it does. Devices that
send Start and Clock back to back stay in phase.
*/

if (MIDIClient.initialized.not) {
	MIDIClient.init;
} {
	// Re-evaluating the patch: drop old connections and refresh the port list
	// so a Minilogue plugged in since the last boot is visible.
	MIDIIn.disconnectAll;
	MIDIClient.list;
};

// Do not use MIDIIn.connectAll here. On Linux that also opens the ALSA
// "System" timer port, which streams timing bytes fast enough to stall the
// language clocks, and SuperCollider's own virtual ports. A Minilogue
// appears under its own device name and is connected below. Midi Through
// stays connected so a software loopback can stand in for the keyboard.
MIDIClient.sources.do { |src, i|
	var device = src.device.asString;
	if (device != "System" and: { device != "SuperCollider" }) {
		MIDIIn.connect(i, src);
	};
};

MIDIIn.sysrt = { |src, index, val|
	switch(index,
		8, {
			if (~app[\playing] and: { ~app[\testMode].not }) {
				if ((~app[\tick] % ~app[\ppqnDiv]) == 0) {
					~app[\triggerCurrentStep].value;
					~app[\advanceStep].value;
				};
				~app[\tick] = ~app[\tick] + 1;
			};
		},
		10, {
			~app[\stopTestClock].value;
			~app[\resetTransport].value;
			~app[\playing] = true;
			~app[\updateStatus].value("MIDI SLAVE");
		},
		11, {
			~app[\stopTestClock].value;
			~app[\playing] = true;
			~app[\updateStatus].value("MIDI SLAVE");
		},
		12, {
			~app[\playing] = false;
			~app[\updateStatus].value("STOPPED");
		}
	);
};
