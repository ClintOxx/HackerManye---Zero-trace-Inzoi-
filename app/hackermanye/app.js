/**
 * HackerManye: Zero Trace -- phone app (UI Mod, "mobileapp" trigger).
 * The game puts our icon in the native phone grid and shows this view when it is tapped.
 * We draw the app exactly over the phone's screen.
 *
 * Data:
 *   Lua (B2) -> app : send_to_client messages arrive as 'lua_message.<type>' events
 *                     with JSON content (zt_state, zt_alert, zt_minigame).
 *   app -> Lua      : commands are queued in this mod's cfg file (bridge/cmd);
 *                     B1/Main.lua polls it and forwards them to B2 as "zt_app" messages.
 *   Radar           : read directly with the entity.scan_* CLI commands.
 */
(function () {
    'use strict';

    var MOD = wf.MOD_ID;
    var root = wf.root;
    function $(id) { return document.getElementById(id); }
    function log(s) { try { inzoi.debug.log('[HackerManye] ' + s); } catch (e) {} }
    function esc(s) {
        return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    }
    function cli(cmd, params) {
        try { return Promise.resolve(wf.cli(cmd, params || {})).catch(function () { return null; }); }
        catch (e) { return Promise.resolve(null); }
    }
    // CLI results come back as { success, message, data } with data as an object or a JSON string.
    function dataOf(r) {
        if (!r) { return null; }
        var d = (r.data !== undefined) ? r.data : r;
        if (typeof d === 'string') { try { return JSON.parse(d); } catch (e) { return d; } }
        return d;
    }
    // Lua message payloads: send_to_client content must be JSON; the game merges its
    // fields into the event object ({event:"lua_message.<type>", ...fields}).
    function payload(d) {
        if (d == null) { return {}; }
        if (typeof d === 'string') { try { return JSON.parse(d); } catch (e) { return {}; } }
        var out = {};
        for (var k in d) { if (k !== 'event' && Object.prototype.hasOwnProperty.call(d, k)) { out[k] = d[k]; } }
        return out;
    }

    // ------------------------------------------------------------------ bridge to Lua
    // Entry: "<seq>|<command>|<argument>|<zoiId>". The Zoi id comes from here because
    // entity.get_possessed is a sim-thread command that game-thread Lua cannot call.
    var queue = [];
    var seq = Date.now();
    var lastSend = { key: '', at: 0 };
    function send(cmd, arg) {
        // Collapse bursts of the same command (several refresh paths can ask for state at once).
        var key = cmd + '|' + (arg || '');
        if (key === lastSend.key && Date.now() - lastSend.at < 1000) { return; }
        lastSend.key = key; lastSend.at = Date.now();
        withWho(function (id) {
            seq += 1;
            queue.push(seq + '|' + cmd + '|' + (arg || '') + '|' + id);
            if (queue.length > 6) { queue.shift(); }
            cli('uimod.cfg_save', { mod_id: MOD, section: 'bridge', key: 'cmd', value: queue.join(';') });
        });
    }

    // ------------------------------------------------------------------ placement over the phone
    var visible = false;      // the app screen is open
    var rect = null;          // last phone screen rect (screen px)

    function findWidget(name) {
        return cli('ui.find', { window: 'Smartphone', name: name, limit: 5 }).then(function (r) {
            var d = dataOf(r);
            var list = Array.isArray(d) ? d : (d && (d.matches || d.results || d.widgets || d.nodes)) || [];
            for (var i = 0; i < list.length; i++) {
                if (list[i] && list[i].rect && String(list[i].ref || '').indexOf(name) >= 0) { return list[i].rect; }
            }
            return null;
        });
    }

    // The phone's screen, derived from its app list (measured on the vanilla phone).
    function measurePhone() {
        return Promise.all([findWidget('ScrollBox_AppList'), findWidget('BW_Button_OpenWeatherEdit')]).then(function (r) {
            var sb = r[0], wb = r[1];
            if (!sb || sb[2] < 50) { return null; }
            var u = sb[2];
            var top = wb ? wb[1] - 0.1426 * u : sb[1] - 0.8574 * u;
            return { x: Math.round(sb[0] - 0.0673 * u), y: Math.round(top), w: Math.round(1.1314 * u), h: Math.round(2.434 * u) };
        });
    }

    function defaultRect() {
        var vw = window.innerWidth || 1920, vh = window.innerHeight || 1080;
        var w = Math.round(vw * 0.184), h = Math.round(w * 2.15);
        return { x: Math.round(vw * 0.762), y: Math.round((vh - h) / 2.6), w: w, h: h };
    }

    function place(r) {
        rect = r || rect || defaultRect();
        root.style.left = rect.x + 'px';
        root.style.top = rect.y + 'px';
        root.style.width = rect.w + 'px';
        root.style.height = rect.h + 'px';
        root.style.fontSize = (rect.w / 36) + 'px';
        try { inzoi.view.setContentRect(rect.x, rect.y, rect.w, rect.h); } catch (e) {}
    }

    function showView() { try { inzoi.view.show(); } catch (e) {} }
    function hideView() {
        try { inzoi.view.hover(false); } catch (e) {}
        // The documented call; inzoi.view.hide() alone does not always hide a mobileapp view.
        try { inzoi.view.command('hide'); } catch (e) { try { inzoi.view.hide(); } catch (e2) {} }
    }

    // ------------------------------------------------------------------ state
    var state = null;
    var who = { id: null, name: '' };

    function rankOf() { return (state && state.rank) || 1; }
    function radarRadius() { return 10 + 4 * rankOf(); }

    // The Zoi the player controls (re-read every time the app opens).
    function refreshWho(done) {
        cli('entity.get_possessed').then(function (r) {
            var d = dataOf(r);
            var id = d && d.entity_id;
            if (!id) { return; }
            if (id !== who.id) { who.name = ''; state = null; }
            who.id = id;
            if (done) { done(id); }
            return cli('entity.get_character_info', { entity_id: String(id) }).then(function (c) {
                var info = dataOf(c);
                who.name = (info && (info.first_name || info.name)) || '';
                $('hm-who').textContent = who.name ? '@' + who.name.toLowerCase() : '';
            });
        });
    }
    function withWho(fn) {
        if (who.id) { fn(who.id); } else { refreshWho(fn); }
    }

    // ------------------------------------------------------------------ tabs
    var tab = 'status';
    function setTab(name) {
        tab = name;
        var tabs = document.querySelectorAll('.hm-tab');
        for (var i = 0; i < tabs.length; i++) {
            tabs[i].className = 'hm-tab' + (tabs[i].getAttribute('data-tab') === name ? ' hm-on' : '');
        }
        ['status', 'jobs', 'radar', 'log'].forEach(function (n) {
            $('scr-' + n).className = 'hm-screen' + (n === name ? '' : ' hm-hidden');
        });
        render();
        if (name === 'radar') { scanRadar(); }
    }
    var tabEls = document.querySelectorAll('.hm-tab');
    for (var t = 0; t < tabEls.length; t++) {
        tabEls[t].addEventListener('click', function (e) { setTab(e.currentTarget.getAttribute('data-tab')); });
    }
    $('hm-close').addEventListener('click', function () { closeApp(); });

    function render() {
        if (tab === 'status') { renderStatus(); }
        else if (tab === 'jobs') { renderJobs(); }
        else if (tab === 'radar') { renderRadar(); }
        else { renderLog(); }
    }

    function bar(pct, cls) {
        pct = Math.max(0, Math.min(100, pct));
        return '<div class="hm-bar"><div class="hm-fill ' + cls + '" style="width:' + pct + '%"></div></div>';
    }
    function traceClass(trace) { return trace >= 75 ? 'rd' : (trace >= 40 ? 'am' : 'cy'); }

    function renderStatus() {
        var el = $('scr-status');
        if (!state) {
            el.innerHTML = '<div class="hm-card"><div class="hm-label">UPLINK</div><div class="hm-note">Connecting to the Dark Net...</div></div>';
            return;
        }
        var s = state;
        var xpPct = s.xp_next ? 100 * s.xp / s.xp_next : 100;
        var trace = Math.min(100, s.trace || 0);
        var heat = Math.round(s.heat || 0);
        var pips = '';
        for (var i = 0; i < 6; i++) { pips += '<div class="hm-pip' + (i < heat ? (i >= 2 ? ' hot' : ' on') : '') + '"></div>'; }
        var fail = Math.round((s.gov_fail_chance || 0) * 100);
        el.innerHTML =
            '<div class="hm-card"><div class="hm-rank"><div class="hm-badge"><b>' + s.rank + '</b></div><div>' +
            '<div class="hm-label">RANK ' + s.rank + ' / ' + s.max_rank + '</div>' +
            '<div class="hm-big">' + esc(s.title) + '</div></div></div>' +
            '<div class="hm-row"><span class="hm-label">XP</span><span>' + s.xp + (s.xp_next ? ' / ' + s.xp_next : ' MAX') + '</span></div>' +
            bar(xpPct, 'xp') + '</div>' +
            '<div class="hm-card"><div class="hm-row" style="margin-top:0"><span class="hm-label">TRACE</span><span class="c-' + traceClass(trace) + '">' + trace + ' / 100</span></div>' +
            bar(trace, traceClass(trace)) +
            '<div class="hm-note">' + (trace >= 100 ? '<span class="c-rd">You are traced. The police are looking for you.</span>'
                : (trace >= 75 ? '<span class="c-am">Lie low or wipe your record.</span>' : 'Cools by 3 every hour.')) + '</div></div>' +
            '<div class="hm-pair"><div class="hm-card"><div class="hm-label">STREET CRED</div><div class="hm-big c-mg">' + s.cred + '</div></div>' +
            '<div class="hm-card"><div class="hm-label">HEAT</div><div class="hm-pips">' + pips + '</div>' +
            '<div class="hm-note">' + (heat > 2 ? '<span class="c-am">Trace multiplied</span>' : 'Cool') + '</div></div></div>' +
            '<div class="hm-card">' +
            '<div class="hm-row" style="margin-top:0"><span class="hm-label">PAY MULTIPLIER</span><span>x' + Number(s.pay_multiplier || 1).toFixed(2) + '</span></div>' +
            '<div class="hm-row"><span class="hm-label">GOV FIREWALL FAIL</span><span>' + fail + '%</span></div>' +
            '<div class="hm-row"><span class="hm-label">CAMS BLIND</span><span>' + (s.ghost_hours > 0 ? s.ghost_hours + ' h' : '-') + '</span></div>' +
            '<div class="hm-row"><span class="hm-label">HACKS / JOBS / ARRESTS</span><span>' + s.hacks + ' / ' + s.contracts_done + ' / ' + s.arrests + '</span></div>' +
            '</div>';
    }

    var jobBusy = false;
    function renderJobs() {
        var el = $('scr-jobs');
        if (!state) { el.innerHTML = '<div class="hm-note">Connecting...</div>'; return; }
        var c = state.contract;
        var html = '';
        if (c) {
            var steps = '';
            (c.steps || []).forEach(function (st) {
                steps += '<div class="hm-step' + (st.done ? ' done' : '') + '"><i class="' + (st.done ? 'c-gr' : 'c-cy') + '">' +
                    (st.done ? '[x]' : '[ ]') + '</i><span>' + esc(st.text) + '</span></div>';
            });
            html += '<div class="hm-card"><div class="hm-label">ACTIVE CONTRACT</div>' + steps +
                '<div class="hm-row"><span class="hm-label">PAY</span><span class="c-gr">' + Number(c.pay).toLocaleString() + ' Mew</span></div>' +
                '<div class="hm-row"><span class="hm-label">REWARD</span><span>+' + c.xp + ' XP  +' + c.cred + ' cred</span></div>' +
                '<div class="hm-row"><span class="hm-label">DEADLINE</span><span class="' + (c.hours_left <= 4 ? 'c-am' : '') + '">' + c.hours_left + ' h</span></div>' +
                '</div><div class="hm-btn warn" id="hm-job-drop">' + (jobBusy ? '...' : 'ABANDON  (-3 CRED)') + '</div>';
        } else {
            html += '<div class="hm-card"><div class="hm-label">DARK NET BOARD</div>' +
                '<div class="hm-note">No active contract. Clients post 1-3 step jobs built from your hacks against real Zois and places nearby. ' +
                'Higher rank = more steps and better pay.</div></div>' +
                '<div class="hm-btn" id="hm-job-take">' + (jobBusy ? 'DECRYPTING...' : 'FIND A JOB') + '</div>';
        }
        html += '<div class="hm-note" style="margin-top:1.2em">Jobs done: ' + state.contracts_done + '. Pay x' + Number(state.pay_multiplier || 1).toFixed(2) + ' at your rank.</div>';
        el.innerHTML = html;
        var take = $('hm-job-take'), drop = $('hm-job-drop');
        if (take) { take.addEventListener('click', function () { if (!jobBusy) { jobBusy = true; send('accept'); renderJobs(); } }); }
        if (drop) { drop.addEventListener('click', function () { if (!jobBusy) { jobBusy = true; send('abandon'); renderJobs(); } }); }
    }

    // ------------------------------------------------------------------ radar
    var DEVICES = { TV01: 1, LGOLEDFlex: 1, Computer01: 1, Laptop01: 1, PCCafeComputer: 1, Microwave01: 1, Fridge01: 1,
        Fridge02: 1, Fridge04: 1, KitchenRange01: 1, Induction01: 1, WashingMachine01: 1, Dryer01: 1 };
    var REGISTERS = { POS01: 1, DEV_POS01: 1 };
    var CAMERAS = { CCTV01: 1, JailCCTV01: 1 };
    function classify(dt) {
        if (!dt) { return null; }
        if (DEVICES[dt]) { return { kind: 'dev', hack: 'Overload Device', weight: 10 }; }
        if (/^(Door0[1-49]|Gate0[1-4])$/.test(dt)) { return { kind: 'dev', hack: rankOf() >= 2 ? 'Bypass Lock / Lock Down' : 'Bypass Lock', weight: 15 }; }
        if (REGISTERS[dt]) { return { kind: 'dev', hack: 'Hack Register', weight: 40 }; }
        if (CAMERAS[dt]) { return { kind: 'dev', hack: 'Tap Camera Feed', weight: 15 }; }
        return null;
    }
    function zoiHacks(adult) {
        if (!adult) { return { hack: 'minor: off limits', weight: 0 }; }
        var r = rankOf(), list = ['Plant Messages'];
        if (r >= 2) { list.push('Frame for Cheating'); }
        if (r >= 3) { list.push('Plant Evidence'); }
        if (r >= 4) { list.push('Blackmail'); }
        return { hack: list.join(' / '), weight: r >= 4 ? 30 : 20 };
    }
    // Same formula as the Lua mini-game: harder for heavier hacks and lower rank.
    function iceLevel(weight) {
        var r = rankOf();
        var lvl = 1 + Math.floor(weight / 15) + (r <= 3 ? 1 : 0) - (r >= 8 ? 1 : 0);
        return Math.max(1, Math.min(4, lvl));
    }
    var ICE_NAMES = ['', 'ICE I', 'ICE II', 'ICE III', 'ICE IV'];
    var ICE_COLORS = ['', 'c-gr', 'c-cy', 'c-am', 'c-rd'];

    var dtCache = {};
    var targets = [];
    var scanning = false;
    var lastScan = 0;

    function scanRadar() {
        if (scanning) { return; }
        scanning = true;
        lastScan = Date.now();
        var radius = radarRadius();
        var found = [];
        var pObjects = cli('entity.scan_objects', { radius: radius, limit: 60, ref: 'pawn', sort: 'distance' }).then(function (r) {
            var d = dataOf(r);
            var objs = (d && d.objects) || [];
            var lookups = [], fresh = 0;
            objs.forEach(function (o) {
                if (dtCache[o.entity_id] === undefined && fresh < 30) {
                    fresh += 1;
                    lookups.push(cli('entity.get_object_info', { entity_id: String(o.entity_id) }).then(function (ri) {
                        var info = dataOf(ri);
                        dtCache[o.entity_id] = (info && info.object_data_table_id) || '';
                    }));
                }
            });
            return Promise.all(lookups).then(function () {
                objs.forEach(function (o) {
                    var c = classify(dtCache[o.entity_id]);
                    if (c) { found.push({ kind: c.kind, name: o.name, hack: c.hack, weight: c.weight, d: o.distance, a: o.angle }); }
                });
            });
        });
        var pZois = cli('entity.scan_characters', { radius: radius, limit: 12, ref: 'pawn', sort: 'distance' }).then(function (r) {
            var d = dataOf(r);
            ((d && d.characters) || []).forEach(function (c) {
                if (c.entity_id === who.id || c.distance < 0.3) { return; }
                var adult = ['Youth', 'Adult', 'Old', 'Elderly', 'HighTeen'].indexOf(c.age_group) >= 0 && c.age_group !== 'HighTeen';
                var z = zoiHacks(adult);
                found.push({ kind: 'zoi', name: (c.first_name || '') + ' ' + (c.last_name || ''), hack: z.hack, weight: z.weight,
                    d: c.distance, a: c.angle, sub: c.age_group_text });
            });
        });
        var pCars = cli('entity.scan_vehicles', { radius: radius, limit: 10, ref: 'pawn', sort: 'distance' }).then(function (r) {
            var d = dataOf(r);
            ((d && d.vehicles) || []).forEach(function (v) {
                if (/bicycle|motorcycle|scooter|kick/i.test(v.vehicle_type || '')) { return; }
                found.push({ kind: 'car', name: v.vehicle_type || 'Vehicle', hack: rankOf() >= 5 ? 'Hijack Car / Remote Drive' : 'Hijack Car (parked, owned)',
                    weight: 30, d: v.distance, a: v.angle });
            });
        });
        Promise.all([pObjects, pZois, pCars]).then(function () {
            found.sort(function (x, y) { return x.d - y.d; });
            targets = found;
            scanning = false;
            if (tab === 'radar') { renderRadar(); }
        }, function () { scanning = false; });
    }

    function renderRadar() {
        var el = $('scr-radar');
        var radius = radarRadius();
        var blips = '<div class="hm-blip me" style="left:50%;top:50%"></div>';
        targets.forEach(function (t) {
            var a = (t.a || 0) * Math.PI / 180;
            var k = Math.min(1, t.d / radius) * 46;
            blips += '<div class="hm-blip ' + t.kind + '" style="left:' + (50 + Math.sin(a) * k) + '%;top:' + (50 - Math.cos(a) * k) + '%"></div>';
        });
        var rings = '';
        [33, 66].forEach(function (p) {
            var off = (100 - p) / 2;
            rings += '<div class="hm-ring" style="left:' + off + '%;top:' + off + '%;width:' + p + '%;height:' + p + '%"></div>';
        });
        var list = '';
        targets.slice(0, 14).forEach(function (t) {
            var color = t.kind === 'zoi' ? '#ff2bd6' : (t.kind === 'car' ? '#ffb21e' : '#19f3ff');
            var ice = t.weight > 0 ? iceLevel(t.weight) : 0;
            list += '<div class="hm-target"><div class="dot" style="background:' + color + ';box-shadow:0 0 0.5em ' + color + '"></div>' +
                '<div class="nm">' + esc(t.name) + '<small>' + esc(t.hack) + '</small></div>' +
                (ice ? '<span class="hm-ice ' + ICE_COLORS[ice] + '">' + ICE_NAMES[ice] + '</span>' : '') +
                '<span class="ds">' + Math.round(t.d) + 'm</span></div>';
        });
        if (!list) { list = '<div class="hm-note">' + (scanning ? 'Scanning...' : 'Nothing hackable in range. Move closer to devices, doors, registers, cameras, cars or Zois.') + '</div>'; }
        el.innerHTML = '<div id="hm-radar">' + rings +
            '<div class="hm-axis" style="left:50%;top:0;bottom:0;width:0.08em"></div>' +
            '<div class="hm-axis" style="top:50%;left:0;right:0;height:0.08em"></div>' +
            '<div id="hm-sweep"></div>' + blips + '</div>' +
            '<div class="hm-row" style="margin:0 0 0.4em 0"><span class="hm-label">RANGE ' + radius + ' M  (+4 M PER RANK)</span><span class="c-cy">' + targets.length + ' TARGETS</span></div>' +
            '<div class="hm-card" style="padding:0.4em 1em">' + list + '</div>';
    }

    // ------------------------------------------------------------------ alerts
    var alerts = [];
    var bannerTimer = null;
    function alertLevel(text) {
        if (/BUSTED|traced!|police are|FIREWALL|ICE caught|arrest/i.test(text)) { return 'rd'; }
        if (/locked|needs rank|firewalled|expired|HEAT|dropped|not happy|couldn't|no one|nobody|first,/i.test(text)) { return 'am'; }
        return 'cy';
    }
    function pushAlert(text) {
        text = String(text || '').replace(/^\[ZERO TRACE\]\s*/, '');
        if (!text) { return; }
        var lvl = alertLevel(text);
        var now = new Date();
        var hh = ('0' + now.getHours()).slice(-2) + ':' + ('0' + now.getMinutes()).slice(-2);
        alerts.unshift({ text: text, lvl: lvl, t: hh });
        if (alerts.length > 30) { alerts.pop(); }
        if (visible) {
            var b = $('hm-banner');
            b.className = lvl;
            b.textContent = text;
            if (bannerTimer) { clearTimeout(bannerTimer); }
            bannerTimer = setTimeout(function () { b.className = 'hm-hidden'; }, 5000);
        }
        if (tab === 'log') { renderLog(); }
    }
    function renderLog() {
        var el = $('scr-log');
        if (!alerts.length) { el.innerHTML = '<div class="hm-note">No alerts yet. Every hack result, rank change and police warning shows up here.</div>'; return; }
        var html = '';
        alerts.forEach(function (a) {
            html += '<div class="hm-alert ' + a.lvl + '"><small>' + a.t + '  ' + (a.lvl === 'rd' ? 'ALERT' : (a.lvl === 'am' ? 'WARNING' : 'INFO')) + '</small>' + esc(a.text) + '</div>';
        });
        el.innerHTML = html;
    }

    // ------------------------------------------------------------------ mini-game: timed code match
    var game = null;
    var HEX = '0123456789ABCDEF';
    function hexPair() { return HEX[Math.floor(Math.random() * 16)] + HEX[Math.floor(Math.random() * 16)]; }
    function shuffle(a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)); var x = a[i]; a[i] = a[j]; a[j] = x; } return a; }

    // A mobileapp view can't show itself and gets no Lua messages while hidden, so B2 keeps a
    // pending mini-game and sends it again each time the open app asks for state.
    function startGame(d) {
        if (game || !visible) { return; }
        var len = Math.max(3, Math.min(7, parseInt(d.length, 10) || 4));
        var seconds = Math.max(4, parseFloat(d.seconds) || 9);
        var code = [];
        while (code.length < len) { var p = hexPair(); if (code.indexOf(p) < 0) { code.push(p); } }
        game = { bag: String(d.bag || ''), label: String(d.label || 'TARGET'), code: code, pos: 0, total: seconds, left: seconds,
            shuffleGrid: len >= 5, over: false };
        $('hm-game').className = '';
        buildGrid();
        drawGame();
        game.timer = setInterval(tickGame, 100);
        log('minigame ' + game.bag + ' len=' + len + ' t=' + seconds);
    }
    function buildGrid() {
        var cells = game.code.slice(game.pos);
        while (cells.length < 12) { var p = hexPair(); if (cells.indexOf(p) < 0) { cells.push(p); } }
        game.grid = shuffle(cells);
    }
    function drawGame() {
        if (!game) { return; }
        var g = $('hm-game');
        if (game.over) {
            g.innerHTML = '<div class="mg-title">' + (game.win ? 'ACCESS GRANTED' : 'ICE CAUGHT YOU') + '</div>' +
                '<div class="mg-result ' + (game.win ? 'c-gr' : 'c-rd') + '">' + (game.win ? 'CLEAN BREACH' : (game.skipped ? 'SKIPPED' : 'TRACED')) + '</div>' +
                '<div class="mg-sub" style="text-align:center;margin-top:1em">' +
                (game.win ? 'Half the trace of this hack is scrubbed.' : (game.skipped ? 'No bonus, no penalty.' : 'This hack leaves extra trace and heat.')) + '</div>';
            return;
        }
        var codeHtml = '';
        game.code.forEach(function (c, i) {
            codeHtml += '<div class="' + (i < game.pos ? 'ok' : (i === game.pos ? 'next' : '')) + '">' + c + '</div>';
        });
        var gridHtml = '';
        game.grid.forEach(function (c, i) { gridHtml += '<div class="mg-cell" data-i="' + i + '">' + c + '</div>'; });
        var pct = 100 * game.left / game.total;
        g.innerHTML = '<div class="mg-title">BREACH // ' + esc(game.label) + '</div>' +
            '<div class="mg-sub">Match the code in order before the ICE locks you out. Wrong picks cost time.</div>' +
            '<div class="mg-code">' + codeHtml + '</div>' +
            '<div class="mg-grid">' + gridHtml + '</div>' +
            '<div class="mg-timer">' + bar(pct, pct < 30 ? 'rd' : (pct < 60 ? 'am' : 'cy')) + '</div>' +
            '<div class="hm-btn" id="mg-skip" style="font-size:1.1em;padding:0.6em;margin-top:1.2em">SKIP (NO BONUS)</div>';
        var cells = g.querySelectorAll('.mg-cell');
        for (var i = 0; i < cells.length; i++) { cells[i].addEventListener('click', pick); }
        $('mg-skip').addEventListener('click', function () { endGame(false, true); });
    }
    function pick(e) {
        if (!game || game.over) { return; }
        var cell = e.currentTarget;
        var val = game.grid[parseInt(cell.getAttribute('data-i'), 10)];
        if (val === game.code[game.pos]) {
            game.pos += 1;
            if (game.pos >= game.code.length) { endGame(true); return; }
            if (game.shuffleGrid) { buildGrid(); } else { game.grid[parseInt(cell.getAttribute('data-i'), 10)] = '--'; }
            drawGame();
        } else {
            game.left = Math.max(0, game.left - 1.5);
            cell.className = 'mg-cell bad';
        }
    }
    function tickGame() {
        if (!game || game.over) { return; }
        game.left -= 0.1;
        if (game.left <= 0) { endGame(false); return; }
        var fill = document.querySelector('#hm-game .mg-timer .hm-fill');
        if (fill) {
            var pct = 100 * game.left / game.total;
            fill.style.width = pct + '%';
            fill.className = 'hm-fill ' + (pct < 30 ? 'rd' : (pct < 60 ? 'am' : 'cy'));
        }
    }
    function endGame(win, skipped) {
        if (!game || game.over) { return; }
        clearInterval(game.timer);
        game.over = true;
        game.win = !!win;
        game.skipped = !!skipped;
        send('mg', (skipped ? 'skip' : (win ? 'win' : 'lose')) + ':' + game.bag);
        drawGame();
        var g = game;
        setTimeout(function () {
            if (game !== g) { return; }
            game = null;
            $('hm-game').className = 'hm-hidden';
        }, 1800);
    }

    // ------------------------------------------------------------------ open / close
    var pollTimer = null;
    var stateTimer = 0;

    function openApp() {
        visible = true;
        showView();
        place(rect);
        measurePhone().then(function (r) { if (r) { place(r); } });
        refreshWho(function () { send('state'); });
        render();
        if (!pollTimer) { pollTimer = setInterval(poll, 600); }
    }
    function closeApp() {
        visible = false;
        $('hm-banner').className = 'hm-hidden';
        // Closing the phone mid-breach lets the ICE trace you.
        if (game && !game.over) { endGame(false); }
        hideView();
        if (pollTimer) { clearInterval(pollTimer); pollTimer = null; }
    }
    // While open: follow the phone (close with it), keep data fresh.
    function poll() {
        if (!visible) { return; }
        cli('phone.list_apps').then(function (r) {
            var d = dataOf(r);
            if (d && d.phone_open === false) { closeApp(); return; }
            measurePhone().then(function (pr) { if (pr && visible && (!rect || pr.x !== rect.x || pr.y !== rect.y || pr.w !== rect.w)) { place(pr); } });
        });
        stateTimer += 1;
        if (stateTimer % 8 === 0) { send('state'); }
        if (tab === 'radar' && Date.now() - lastScan > 3000) { scanRadar(); }
    }

    // ------------------------------------------------------------------ events
    inzoi.trigger.onActivated(function (t) {
        log('trigger ' + JSON.stringify(t));
        openApp();
    });
    inzoi.event.on('lua_message.zt_state', function (d) {
        var s = payload(d);
        if (!s || s.rank === undefined) { log('bad state'); return; }
        state = s;
        jobBusy = false;
        if (visible) { render(); }
    });
    inzoi.event.on('lua_message.zt_alert', function (d) { var t = payload(d).text; if (t) { pushAlert(String(t)); } });
    inzoi.event.on('lua_message.zt_minigame', function (d) { startGame(payload(d)); });

    root.addEventListener('wheel', function (e) { e.stopPropagation(); }, { passive: false });
    render();
    log('app ready (' + MOD + ')');
})();
