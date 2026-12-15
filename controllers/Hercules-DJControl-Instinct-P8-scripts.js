// Hercules DJControl Instinct P8 - Standard Mixxx Mapping
// Designed for intuitive VirtualDJ-style plug-and-play operation.

var DJControlInstinctP8 = {
    scratchMode: false,
    scratchTimers: [0, 0],
    connections: [],

    LED: {
        OFF: 0x00,
        ON: 0x7F
    },

    init: function (id, debugging) {
        // Turn off all LEDs on startup
        for (var i = 0x01; i <= 0x60; i++) {
            midi.sendShortMsg(0x90, i, DJControlInstinctP8.LED.OFF);
        }

        // Connect Mixxx indicators to controller LEDs
        DJControlInstinctP8.connections.push(
            engine.makeConnection("[Channel1]", "play_indicator", function (val) {
                midi.sendShortMsg(0x90, 0x21, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel1]", "cue_indicator", function (val) {
                midi.sendShortMsg(0x90, 0x22, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel1]", "sync_enabled", function (val) {
                midi.sendShortMsg(0x90, 0x23, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel1]", "pfl", function (val) {
                midi.sendShortMsg(0x90, 0x5B, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel2]", "play_indicator", function (val) {
                midi.sendShortMsg(0x90, 0x51, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel2]", "cue_indicator", function (val) {
                midi.sendShortMsg(0x90, 0x52, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel2]", "sync_enabled", function (val) {
                midi.sendShortMsg(0x90, 0x53, val ? 0x7F : 0x00);
            }),
            engine.makeConnection("[Channel2]", "pfl", function (val) {
                midi.sendShortMsg(0x90, 0x5C, val ? 0x7F : 0x00);
            })
        );

        // Trigger initial LED states
        for (var c = 0; c < DJControlInstinctP8.connections.length; c++) {
            DJControlInstinctP8.connections[c].trigger();
        }

        // Request current knob/fader positions from the controller
        midi.sendShortMsg(0xB0, 0x7F, 0x7F);
    },

    shutdown: function () {
        for (var c = 0; c < DJControlInstinctP8.connections.length; c++) {
            DJControlInstinctP8.connections[c].disconnect();
        }
        DJControlInstinctP8.connections = [];

        for (var i = 0x01; i <= 0x60; i++) {
            midi.sendShortMsg(0x90, i, DJControlInstinctP8.LED.OFF);
        }
    },

    _decodeRelative: function (value) {
        return value < 64 ? value : value - 128;
    },

    scratchToggle: function (channel, control, value, status, group) {
        if (value === 0x7F) {
            DJControlInstinctP8.scratchMode = !DJControlInstinctP8.scratchMode;
            midi.sendShortMsg(0x90, 0x2D, DJControlInstinctP8.scratchMode ? 0x7F : 0x00);
        }
    },

    jogWheel: function (channel, control, value, status, group) {
        var deck = script.deckFromGroup(group);
        var delta = DJControlInstinctP8._decodeRelative(value);

        if (DJControlInstinctP8.scratchMode) {
            if (!engine.isScratching(deck)) {
                engine.scratchEnable(deck, 256, 33 + 1 / 3, 1.0 / 8, (1.0 / 8) / 32);
            }
            engine.scratchTick(deck, delta);

            if (DJControlInstinctP8.scratchTimers[deck - 1] !== 0) {
                engine.stopTimer(DJControlInstinctP8.scratchTimers[deck - 1]);
            }
            DJControlInstinctP8.scratchTimers[deck - 1] = engine.beginTimer(60, function () {
                engine.scratchDisable(deck);
                DJControlInstinctP8.scratchTimers[deck - 1] = 0;
            }, true);
        } else {
            engine.setValue(group, "jog", delta * 0.5);
        }
    },

    pitchAdjust: function (channel, control, value, status, group) {
        var delta = DJControlInstinctP8._decodeRelative(value);
        var current = engine.getValue(group, "rate");
        engine.setValue(group, "rate", Math.max(-1, Math.min(1, current + delta * 0.01)));
    },

    browserKnob: function (channel, control, value, status, group) {
        var delta = DJControlInstinctP8._decodeRelative(value);
        engine.setValue("[Library]", "MoveVertical", delta);
    },

    browserKnobFast: function (channel, control, value, status, group) {
        var delta = DJControlInstinctP8._decodeRelative(value);
        engine.setValue("[Library]", "MoveVertical", delta * 5);
    },

    browserButton: function (channel, control, value, status, group) {
        if (value === 0x7F) {
            engine.setValue("[Library]", "MoveFocusForward", 1);
        }
    },

    headphoneGain: function (channel, control, value, status, group) {
        if (value === 0x7F) {
            var current = engine.getValue("[Master]", "headGain");
            var step = (control === 0x5E) ? 0.1 : -0.1;
            engine.setValue("[Master]", "headGain", Math.max(0, Math.min(4, current + step)));
        }
    },

    loopKnob: function (channel, control, value, status, group) {
        var delta = DJControlInstinctP8._decodeRelative(value);
        if (delta > 0) {
            script.triggerControl(group, "loop_double", 100);
        } else if (delta < 0) {
            script.triggerControl(group, "loop_halve", 100);
        }
    },

    loopToggle: function (channel, control, value, status, group) {
        if (value === 0x7F) {
            script.triggerControl(group, "beatloop_4_toggle", 100);
        }
    },

    quickFilter: function (channel, control, value, status, group) {
        var delta = DJControlInstinctP8._decodeRelative(value);
        var fxGroup = "[QuickEffectRack1_" + group + "]";
        var current = engine.getValue(fxGroup, "super1");
        engine.setValue(fxGroup, "super1", Math.max(0, Math.min(1, current + delta * 0.03)));
    }
};
