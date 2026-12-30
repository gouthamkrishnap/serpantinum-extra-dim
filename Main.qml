import QtQuick
import Quickshell
import qs.sdk

PluginMain {
    id: root

    property var outputs: ({})
    property var busy: ({})
    property var queued: ({})
    property var monitor: null
    property int failures: 0
    property int bursts: 0
    property bool stopping: false
    property string missing: ""

    readonly property bool allowed: !!plugin && plugin.permissions.has("exec")
    readonly property var screens: {
        const names = [];
        for (let i = 0; i < Quickshell.screens.length; i++) names.push(Quickshell.screens[i].name);
        return names;
    }
    readonly property var dimmed: screens.filter(name => brightness(name) < 1)
    readonly property bool listening: allowed && !stopping && dimmed.length > 0

    function saved(name) {
        const o = outputs[name] || {};
        return { "on": o.on === true, "level": o.level === undefined ? 50 : o.level };
    }

    function brightness(name) {
        const o = saved(name);
        if (!o.on) return 1;
        const level = Math.min(Math.max(Number(o.level) || 0, 0), 100);
        return Math.round((1 - level / 100 * 0.9) * 1000) / 1000;
    }

    function send(name) {
        if (!allowed) return;
        if (busy[name]) { queued[name] = true; return; }
        busy[name] = true;
        const argv = ["serpantinum-gamma", "set", "--output", name, "--brightness", String(brightness(name))];
        const started = plugin.exec(argv, code => {
            if (code === -1) missing = "serpantinum-gamma";
            else if (missing === "serpantinum-gamma") missing = "";
            busy[name] = false;
            if (queued[name]) { queued[name] = false; send(name); }
            else if (code === 0) failures = 0;
            else if (code !== -1 && failures++ < 3) retry.restart();
        });
        if (!started) busy[name] = false;
    }

    function reapply() {
        if (!stopping) for (const name of screens) if (brightness(name) < 1) send(name);
    }

    function refresh() {
        failures = 0;
        reapply();
    }

    function load() {
        const before = screens.map(name => brightness(name));
        outputs = plugin.setting("outputs", {}) || {};
        failures = 0;
        screens.forEach((name, i) => { if (brightness(name) !== before[i]) send(name); });
    }

    function path(name) {
        return "/outputs/" + name.replace(/[^A-Za-z0-9]/g, "_");
    }

    function watch() {
        if (listening && !monitor) {
            monitor = plugin.run(["env", "LC_ALL=C", "gdbus", "monitor", "--session", "--dest", "org.serpantinum.Gamma"], {
                onLine: line => heard(line),
                onExit: code => { if (code === 127) missing = "gdbus"; }
            });
        } else if (!listening && monitor) {
            monitor.stop();
            monitor = null;
        }
    }

    function heard(line) {
        if (missing === "gdbus") missing = "";
        const restarted = line.startsWith("The name org.serpantinum.Gamma is owned by");
        const reset = line.includes("'Brightness': <1.0>")
            ? dimmed.find(name => line.startsWith(path(name) + ":")) : undefined;
        if (!restarted && reset === undefined) return;
        if (!burstWindow.running) burstWindow.start();
        if (bursts++ >= 10) return;
        if (restarted) reapply();
        else send(reset);
    }

    function set(name, on, level) {
        const next = Object.assign({}, outputs);
        next[name] = { "on": on, "level": level };
        outputs = next;
        plugin.setSetting("outputs", next);
        failures = 0;
        send(name);
    }

    function turn(name, on) {
        const level = saved(name).level;
        set(name, on, on && level === 0 ? 50 : level);
    }

    function move(name, level) {
        const next = Math.min(Math.max(level, 0), 100);
        set(name, next > 0, next > 0 ? next : saved(name).level);
    }

    function number(text) {
        return String(text).trim() === "" ? NaN : Math.round(Number(String(text)));
    }

    function refuse(key, fallback) {
        return "error: " + plugin.t(key, fallback);
    }

    function unknown() {
        return refuse("unknown_screen", "Unknown screen, use one of:") + " " + screens.join(", ");
    }

    function each(output, action) {
        if (!allowed) return refuse("no_exec", "Allow running programs to use this");
        if (output !== undefined && screens.indexOf(String(output)) < 0) return unknown();
        for (const name of output === undefined ? screens : [String(output)]) action(name);
        return "ok";
    }

    onScreensChanged: refresh()
    onAllowedChanged: refresh()
    onListeningChanged: watch()
    onLoaded: load()

    onUnloading: {
        stopping = true;
        if (!allowed) return;
        for (const name of dimmed)
            Quickshell.execDetached(["serpantinum-gamma", "set", "--output", name, "--brightness", "1"]);
    }

    Ipc {
        function toggle(output) {
            const names = output === undefined ? root.screens : [String(output)];
            const on = !names.some(name => root.saved(name).on);
            return root.each(output, name => root.turn(name, on));
        }

        function on(output) {
            return root.each(output, name => root.turn(name, true));
        }

        function off(output) {
            return root.each(output, name => root.turn(name, false));
        }

        function set(level, output) {
            const value = root.number(level);
            if (isNaN(value)) return root.refuse("bad_level", "Give a level from 0 to 100");
            return root.each(output, name => root.move(name, value));
        }

        function step(delta, output) {
            const value = root.number(delta);
            if (isNaN(value)) return root.refuse("bad_step", "Give a step such as 10 or -10");
            return root.each(output, name => root.move(name, (root.saved(name).on ? root.saved(name).level : 0) + value));
        }

        function status(output) {
            if (output !== undefined && root.screens.indexOf(String(output)) < 0) return root.unknown();
            const names = output === undefined ? root.screens : [String(output)];
            return {
                "allowed": root.allowed,
                "missing": root.missing,
                "screens": names.map(name => Object.assign({ "name": name, "brightness": root.brightness(name) }, root.saved(name)))
            };
        }
    }

    Connections {
        target: root.plugin
        function onSettingsChanged() { root.load(); }
    }

    Timer {
        id: retry
        interval: 200
        onTriggered: if (root.dimmed.length) root.plugin.exec(["serpantinum", "gamma", "start"], () => root.reapply())
    }
    Timer { id: burstWindow; interval: 2000; onTriggered: root.bursts = 0 }
}
