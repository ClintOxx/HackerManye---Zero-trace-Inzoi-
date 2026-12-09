/**
 * HackerManye: Zero Trace -- phone app (UI Mod, "mobileapp" trigger).
 * Features:
 *   - Compact Phone overlay + Expanded Wide Mode toggle
 *   - Explicit Cohtml wheel & drag scrolling
 *   - First-time New-User Onboarding Guide (reopenable via '?')
 *   - Unified HACKS tab with rank gates, clear descriptions & multi-target picker
 *   - Sticky Radar / Ping cache (moving Zois/cars stay targetable for 20s)
 *   - Dark Net Contracts, Status, Alert Log & ICE Breach mini-game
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
    function dataOf(r) {
        if (!r) { return null; }
        var d = (r.data !== undefined) ? r.data : r;
        if (typeof d === 'string') { try { return JSON.parse(d); } catch (e) { return d; } }
        return d;
    }
    function payload(d) {
        if (d == null) { return {}; }
        if (typeof d === 'string') { try { return JSON.parse(d); } catch (e) { return {}; } }
        var out = {};
        for (var k in d) { if (k !== 'event' && Object.prototype.hasOwnProperty.call(d, k)) { out[k] = d[k]; } }
        return out;
    }

    // ------------------------------------------------------------------ bridge to Lua
    var queue = [];
    var seq = Date.now();
    var lastSend = { key: '', at: 0 };
    function send(cmd, arg) {
        var key = cmd + '|' + (arg || '');
        if (key === lastSend.key && Date.now() - lastSend.at < 900) { return; }
        lastSend.key = key; lastSend.at = Date.now();
        withWho(function (id) {
            seq += 1;
            queue.push(seq + '|' + cmd + '|' + (arg || '') + '|' + id);
            if (queue.length > 6) { queue.shift(); }
            cli('uimod.cfg_save', { mod_id: MOD, section: 'bridge', key: 'cmd', value: queue.join(';') });
        });
    }

    // ------------------------------------------------------------------ placement + Expand Mode
    var visible = false;
    var expanded = false;
    var phoneRect = null;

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

    function measurePhone() {
        return Promise.all([findWidget('ScrollBox_AppList'), findWidget('BW_Button_OpenWeatherEdit')]).then(function (r) {
            var sb = r[0], wb = r[1];
            if (!sb || sb[2] < 50) { return null; }
            var u = sb[2];
            var top = wb ? wb[1] - 0.1426 * u : sb[1] - 0.8574 * u;
            return { x: Math.round(sb[0] - 0.0673 * u), y: Math.round(top), w: Math.round(1.1314 * u), h: Math.round(2.434 * u) };
        });
    }

    function defaultPhoneRect() {
        var vw = window.innerWidth || 1920, vh = window.innerHeight || 1080;
        var w = Math.round(vw * 0.19), h = Math.round(w * 2.15);
        return { x: Math.round(vw * 0.76), y: Math.round((vh - h) / 2.6), w: w, h: h };
    }

    function expandedRect() {
        var vw = window.innerWidth || 1920, vh = window.innerHeight || 1080;
        var w = Math.min(Math.round(vw * 0.44), 820);
        var h = Math.min(Math.round(vh * 0.82), 880);
        var x = Math.max(24, Math.round(vw - w - vw * 0.04));
        var y = Math.max(24, Math.round((vh - h) / 2));
        return { x: x, y: y, w: w, h: h };
    }

    function applyLayout() {
        var r = expanded ? expandedRect() : (phoneRect || defaultPhoneRect());
        root.style.left = r.x + 'px';
        root.style.top = r.y + 'px';
        root.style.width = r.w + 'px';
        root.style.height = r.h + 'px';
        root.style.fontSize = (expanded ? Math.max(11, Math.min(14, r.w / 58)) : (r.w / 36)) + 'px';
        root.className = expanded ? 'hm-wide' : '';
        var pill = $('hm-mode-pill');
        if (pill) { pill.textContent = expanded ? 'EXPANDED' : 'PHONE'; }
        var eb = $('hm-expand-btn');
        if (eb) {
            eb.innerHTML = expanded ? '&#8601;' : '&#8599;';
            eb.className = 'hm-tool' + (expanded ? ' active' : '');
        }
        try { inzoi.view.setContentRect(r.x, r.y, r.w, r.h); } catch (e) {}
    }

    function toggleExpand() {
        expanded = !expanded;
        applyLayout();
        render();
    }

    function showView() { try { inzoi.view.show(); } catch (e) {} }
    function hideView() {
        try { inzoi.view.hover(false); } catch (e) {}
        try { inzoi.view.command('hide'); } catch (e) { try { inzoi.view.hide(); } catch (e2) {} }
    }

    // ------------------------------------------------------------------ state
    var state = null;
    var who = { id: null, name: '' };

    function rankOf() { return (state && state.rank) || 1; }
    function radarRadius() { return 10 + 4 * rankOf(); }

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

    // ------------------------------------------------------------------ Hack Catalog
    var HACK_CATALOG = [
        // Phone / Self
        { cat: 'PHONE & REMOTE', id: 'ZT_Phone_Skim', name: 'Skim Funds', rank: 1, trace: 25, target: 'self',
          desc: 'Siphon Mew from unguarded accounts straight into your household funds. Payout scales with Rank.' },
        { cat: 'PHONE & REMOTE', id: 'ZT_Phone_Grades', name: 'Hack School Grades', rank: 2, trace: 25, target: 'student_or_self', bridge: 'grades',
          desc: 'Break into school servers and boost exam prep (+30) & study bonus (+15) for a nearby student, your household, or town students.' },
        { cat: 'PHONE & REMOTE', id: 'ZT_Phone_TipOff', name: 'Tip Off Police', rank: 5, trace: 20, target: 'self',
          desc: 'Send an anonymous tip about the last Zoi you framed, maxing their trace and alerting police.' },
        { cat: 'PHONE & REMOTE', id: 'ZT_Phone_RemoteDrive', name: 'Remote Drive', rank: 5, trace: 25, target: 'self',
          desc: 'Hijack the controls of a nearby driven car (within 100m). Press C -> Exit Vehicle to disconnect.' },
        // Government (Range-locked)
        { cat: 'GOVERNMENT (WITHIN 25M OF POLICE / COURT)', id: 'ZT_Phone_WipeSelf', name: 'Wipe My Record', rank: 1, trace: 30, target: 'self',
          desc: 'Erase your crime score and active wanted tags. Must be near Police Station, Courthouse, or City Hall.' },
        { cat: 'GOVERNMENT (WITHIN 25M OF POLICE / COURT)', id: 'ZT_Phone_Court', name: 'Seal Court Records', rank: 6, trace: 40, target: 'self',
          desc: 'Drop open police charges and pending court sentences. Must be within 25m of a government lot.' },
        // Devices, Doors, Cameras, Registers
        { cat: 'DEVICES, DOORS & BUSINESS', id: 'ZT_Device_Overload', name: 'Overload Device', rank: 1, trace: 10, target: 'device',
          desc: 'Short-circuit a nearby TV, computer, fridge, microwave, or appliance to break it.' },
        { cat: 'DEVICES, DOORS & BUSINESS', id: 'ZT_Door_Bypass', name: 'Bypass Lock', rank: 1, trace: 15, target: 'door',
          desc: 'Clone a digital Master Key from a nearby door or gate, granting full door access for 3 hours.' },
        { cat: 'DEVICES, DOORS & BUSINESS', id: 'ZT_Door_LockDown', name: 'Lock Down Door', rank: 2, trace: 20, target: 'door',
          desc: 'Lock a nearby door so nobody can enter for 6 hours (use again to unlock).' },
        { cat: 'DEVICES, DOORS & BUSINESS', id: 'ZT_Cam_Feed', name: 'Tap Camera Feed', rank: 1, trace: 15, target: 'camera',
          desc: 'Tap a nearby CCTV camera to spy on Zois in the area and cut your trace gain in half for 3 hours.' },
        { cat: 'DEVICES, DOORS & BUSINESS', id: 'ZT_Biz_HackRegister', name: 'Hack Register', rank: 1, trace: 40, target: 'register',
          desc: 'Drain cash from a nearby shop POS register (+1,000+ Mew, scales with Rank).' },
        // Vehicles
        { cat: 'VEHICLES', id: 'ZT_Car_Hijack', name: 'Hijack Parked Car', rank: 1, trace: 30, target: 'car',
          desc: 'Bypass immobilizer on a nearby parked car — drives off if drivable, or clones ECU/keyfob for Mew via phone fallback.' },
        // Social / Zois
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Messages', name: 'Plant Messages', rank: 1, trace: 20, target: 'zoi',
          desc: 'Spoof messages from a nearby Zoi\'s phone to sabotage their friendships.' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Boost', name: 'Boost on Bubbly', rank: 1, trace: 15, target: 'zoi',
          desc: 'Run a bot fan campaign on Bubbly to boost a nearby Zoi\'s public reputation.' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Smear', name: 'Smear on Bubbly', rank: 2, trace: 25, target: 'zoi',
          desc: 'Leak fake scandals on Bubbly to tank a nearby Zoi\'s public reputation.' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Cheating', name: 'Frame for Cheating', rank: 2, trace: 25, target: 'zoi',
          desc: 'Send fake affair evidence to a nearby Zoi\'s partner, wrecking their romance.' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Idol_Sabotage', name: 'Sabotage Idol Stage', rank: 3, trace: 35, target: 'zoi', bridge: 'idol_sabotage',
          desc: 'Wipe stage-ready buffs, leak a Bubbly scandal, tank reputation, and drain fans (RemoveFan).' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Frame', name: 'Plant Evidence', rank: 3, trace: 35, target: 'zoi',
          desc: 'Plant hacking logs on a nearby Zoi so they take the fall. Must be near a government lot.' },
        { cat: 'SOCIAL & SABOTAGE (ADULT ZOIS)', id: 'ZT_Talk_Blackmail', name: 'Blackmail', rank: 4, trace: 30, target: 'zoi',
          desc: 'Extort Mew directly from a nearby Zoi\'s household (payout scales with Rank).' }
    ];

    function matchingTargets(targetType) {
        if (targetType === 'self') { return [{ id: who.id, name: who.name || 'You', d: 0 }]; }
        if (targetType === 'student_or_self') {
            var stus = targets.filter(function (t) { return t.kind === 'zoi' && t.student; });
            stus.push({ id: who.id, name: 'Auto (Household / Town Students)', d: 0 });
            return stus;
        }
        return targets.filter(function (t) {
            if (targetType === 'device') { return t.subKind === 'device'; }
            if (targetType === 'door') { return t.subKind === 'door'; }
            if (targetType === 'camera') { return t.subKind === 'camera'; }
            if (targetType === 'register') { return t.subKind === 'register'; }
            if (targetType === 'car') { return t.kind === 'car'; }
            if (targetType === 'zoi') { return t.kind === 'zoi' && t.adult; }
            return false;
        });
    }

    function executeHack(hack, targetEntityId, targetLabel) {
        if (!who.id) { pushAlert('No active Zoi detected. Try again in a moment.'); return; }
        var tid = targetEntityId || who.id;
        if (hack.bridge) {
            send(hack.bridge, tid === who.id ? '' : String(tid));
            pushAlert('Transmitting ' + hack.name + (targetLabel && tid !== who.id ? ' -> ' + targetLabel : '') + '...');
            return;
        }
        cli('interaction.execute', {
            entity_id: String(who.id),
            interaction_bag_id: hack.id,
            target_entity_id: String(tid),
            insert_front: true
        }).then(function (r) {
            if (r && r.success === false) {
                if (hack.id === 'ZT_Car_Hijack') {
                    send('hijack_car', String(tid));
                    pushAlert('Direct unlock blocked — running remote ECU / keyfob breach on ' + (targetLabel || 'parked car') + '...');
                    return;
                }
                pushAlert('Could not queue ' + hack.name + ' from phone. Move closer or click ' + (targetLabel || 'your Zoi') + ' directly.');
            } else {
                pushAlert('Queued: ' + hack.name + (targetLabel && hack.target !== 'self' ? ' -> ' + targetLabel : '') + '.');
            }
        });
    }

    function triggerHack(hack) {
        if (rankOf() < hack.rank) {
            pushAlert(hack.name + ' is locked until Rank ' + hack.rank + '.');
            return;
        }
        if (hack.target === 'self') {
            executeHack(hack, who.id, who.name);
            return;
        }
        var matches = matchingTargets(hack.target);
        if (!matches.length) {
            pushAlert('No valid target in range for ' + hack.name + '. Move closer or check the Radar tab.');
            return;
        }
        if (matches.length === 1) {
            executeHack(hack, matches[0].id, matches[0].name);
            return;
        }
        openTargetPicker(hack, matches);
    }

    function openTargetPicker(hack, matches) {
        var el = $('hm-picker');
        var list = '';
        matches.forEach(function (m, idx) {
            list += '<div class="hm-target" data-pi="' + idx + '">' +
                '<div class="dot" style="background:#19f3ff;box-shadow:0 0 0.5em #19f3ff"></div>' +
                '<div class="nm">' + esc(m.name) + '<small>' + (m.stale ? 'Signal fading (moved out of range)' : 'In range') + '</small></div>' +
                '<span class="ds">' + Math.round(m.d) + 'm</span></div>';
        });
        el.innerHTML =
            '<div class="hm-ov-head"><div class="hm-ov-title">SELECT TARGET</div>' +
            '<div class="hm-btn sm warn" id="hm-pick-cancel">CANCEL</div></div>' +
            '<div class="hm-note" style="margin:0.5em 0">Choose which target to run <b class="c-cy">' + esc(hack.name) + '</b> on:</div>' +
            '<div class="hm-ov-scroll" id="hm-pick-scroll">' + list + '</div>';
        el.className = 'hm-overlay';
        $('hm-pick-cancel').addEventListener('click', function () { el.className = 'hm-overlay hm-hidden'; });
        var rows = el.querySelectorAll('.hm-target');
        for (var i = 0; i < rows.length; i++) {
            rows[i].addEventListener('click', function (e) {
                var m = matches[parseInt(e.currentTarget.getAttribute('data-pi'), 10)];
                el.className = 'hm-overlay hm-hidden';
                if (m) { executeHack(hack, m.id, m.name); }
            });
        }
    }

    // ------------------------------------------------------------------ New-User Guide Popup
    var guideChecked = false;
    function showGuide() {
        var el = $('hm-guide');
        el.innerHTML =
            '<div class="hm-ov-head"><div class="hm-ov-title">ZERO TRACE // FIELD GUIDE</div>' +
            '<div class="hm-btn sm" id="hm-guide-x">CLOSE</div></div>' +
            '<div class="hm-ov-scroll" id="hm-guide-scroll">' +
              '<div class="hm-guide-sec"><h3>1. WELCOME TO ZERO TRACE</h3>' +
              '<p>You are connected to the Zero Trace Network. Pull off hacks to earn <b>XP</b>, climb <b>10 Hacker Ranks</b>, build <b>Street Cred</b>, and unlock stronger exploits and higher payouts.</p></div>' +
              '<div class="hm-guide-sec"><h3>2. HOW TO RUN HACKS</h3>' +
              '<p>Use the <b>HACKS</b> tab right here in the app to launch hacks on yourself or nearby targets, OR click directly on devices, doors, CCTV cameras, shop registers, parked cars, and adult Zois (under <i>Conflict</i> / <i>Business</i>).</p></div>' +
              '<div class="hm-guide-sec"><h3>3. TRACE, HEAT &amp; POLICE</h3>' +
              '<p>Every hack adds <b>Trace</b> (cools by 3/hr). Hitting <b>100 Trace</b> triggers a police report and arrest (which drops your Rank by 1). Hacking too fast builds <b>Heat</b>, multiplying Trace. Government hacks (Wipe Record, Plant Evidence, Seal Court) require standing within <b>25m</b> of the Police Station, Courthouse, or City Hall.</p></div>' +
              '<div class="hm-guide-sec"><h3>4. ICE BREACH MINI-GAME</h3>' +
              '<p>Major hacks trigger an <b>ICE Breach</b> alert. Open this app within 60 seconds and match the hex sequence in order to scrub <b>50% of the Trace</b>. Failing adds extra Trace and Heat.</p></div>' +
              '<div class="hm-guide-sec"><h3>5. RADAR, JOBS &amp; EXPANDED VIEW</h3>' +
              '<p>Use <b>JOBS</b> to accept 1–3 step Dark Net Contracts for bonus Mew and XP. Use <b>RADAR</b> to scan nearby targets (range grows +4m per Rank). Tap <b>&#8599;</b> in the bottom bar anytime to expand the app into Wide Mode, or <b>?</b> to reopen this guide.</p></div>' +
            '</div>' +
            '<div class="hm-ov-foot"><div class="hm-btn" id="hm-guide-ok">GOT IT — ENTER ZERO TRACE</div></div>';
        el.className = 'hm-overlay';
        function dismiss() {
            el.className = 'hm-overlay hm-hidden';
            cli('uimod.cfg_save', { mod_id: MOD, section: 'ui', key: 'guide_seen', value: '1' });
        }
        $('hm-guide-ok').addEventListener('click', dismiss);
        $('hm-guide-x').addEventListener('click', dismiss);
    }

    function maybeShowFirstTimeGuide() {
        if (guideChecked) { return; }
        guideChecked = true;
        cli('uimod.cfg_load', { mod_id: MOD, section: 'ui', key: 'guide_seen' }).then(function (r) {
            var d = dataOf(r);
            var val = (d && (d.value !== undefined ? d.value : d)) || '';
            if (String(val) !== '1') { showGuide(); }
        });
    }

    // ------------------------------------------------------------------ tabs
    var tab = 'status';
    function setTab(name) {
        tab = name;
        var tabs = document.querySelectorAll('.hm-tab');
        for (var i = 0; i < tabs.length; i++) {
            tabs[i].className = 'hm-tab' + (tabs[i].getAttribute('data-tab') === name ? ' hm-on' : '');
        }
        ['status', 'hacks', 'jobs', 'radar', 'log'].forEach(function (n) {
            $('scr-' + n).className = 'hm-screen' + (n === name ? '' : ' hm-hidden');
        });
        render();
        if (name === 'radar' || name === 'hacks') { scanRadar(); }
    }
    var tabEls = document.querySelectorAll('.hm-tab');
    for (var t = 0; t < tabEls.length; t++) {
        tabEls[t].addEventListener('click', function (e) { setTab(e.currentTarget.getAttribute('data-tab')); });
    }
    $('hm-guide-btn').addEventListener('click', function () { showGuide(); });
    $('hm-expand-btn').addEventListener('click', function () { toggleExpand(); });
    $('hm-close').addEventListener('click', function () { closeApp(); });

    function render() {
        if (tab === 'status') { renderStatus(); }
        else if (tab === 'hacks') { renderHacks(); }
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
            el.innerHTML = '<div class="hm-card"><div class="hm-label">UPLINK</div><div class="hm-note">Connecting to the Zero Trace Network...</div></div>';
            return;
        }
        var s = state;
        var xpPct = s.xp_next ? 100 * s.xp / s.xp_next : 100;
        var trace = Math.min(100, s.trace || 0);
        var heat = Math.round(s.heat || 0);
        var pips = '';
        for (var i = 0; i < 6; i++) { pips += '<div class="hm-pip' + (i < heat ? (i >= 2 ? ' hot' : ' on') : '') + '"></div>'; }
        var fail = Math.round((s.gov_fail_chance || 0) * 100);
        var cRank = '<div class="hm-card"><div class="hm-rank"><div class="hm-badge"><b>' + s.rank + '</b></div><div>' +
            '<div class="hm-label">HACKER RANK ' + s.rank + ' / ' + s.max_rank + '</div>' +
            '<div class="hm-big">' + esc(s.title) + '</div></div></div>' +
            '<div class="hm-row"><span class="hm-label">EXPERIENCE</span><span>' + s.xp + (s.xp_next ? ' / ' + s.xp_next + ' XP' : ' MAX') + '</span></div>' +
            bar(xpPct, 'xp') + '</div>';
        var cTrace = '<div class="hm-card"><div class="hm-row" style="margin-top:0"><span class="hm-label">TRACE LEVEL</span><span class="c-' + traceClass(trace) + '">' + trace + ' / 100</span></div>' +
            bar(trace, traceClass(trace)) +
            '<div class="hm-note">' + (trace >= 100 ? '<span class="c-rd">TRACED! Police are looking for you — lay low or wipe your record.</span>'
                : (trace >= 75 ? '<span class="c-am">High risk! Wipe your record near a Police Station or wait for cooldown.</span>'
                : 'Cools down by 3 every in-game hour.')) + '</div></div>';
        var cPair = '<div class="hm-pair"><div class="hm-card"><div class="hm-label">STREET CRED</div><div class="hm-big c-mg">' + s.cred + '</div><div class="hm-note">Earned from hacks &amp; jobs.</div></div>' +
            '<div class="hm-card"><div class="hm-label">NETWORK HEAT</div><div class="hm-pips">' + pips + '</div>' +
            '<div class="hm-note">' + (heat > 2 ? '<span class="c-am">Hot! Extra Trace per hack.</span>' : 'Cool — normal Trace rate.') + '</div></div></div>';
        var cStats = '<div class="hm-card">' +
            '<div class="hm-row" style="margin-top:0"><span class="hm-label">PAYOUT BONUS</span><span>x' + Number(s.pay_multiplier || 1).toFixed(2) + '</span></div>' +
            '<div class="hm-row"><span class="hm-label">GOV FIREWALL RISK</span><span>' + fail + '% fail chance</span></div>' +
            '<div class="hm-row"><span class="hm-label">RADAR RANGE</span><span>' + radarRadius() + ' m</span></div>' +
            '<div class="hm-row"><span class="hm-label">CAMERA COVER</span><span>' + (s.ghost_hours > 0 ? s.ghost_hours + ' h (50% Trace)' : 'Inactive') + '</span></div>' +
            '<div class="hm-row"><span class="hm-label">CAREER (HACKS / JOBS / ARRESTS)</span><span>' + s.hacks + ' / ' + s.contracts_done + ' / ' + s.arrests + '</span></div>' +
            '</div>';
        el.innerHTML = '<div class="hm-grid-2"><div class="hm-col">' + cRank + cTrace + '</div><div class="hm-col">' + cPair + cStats + '</div></div>';
    }

    function renderHacks() {
        var el = $('scr-hacks');
        var r = rankOf();
        var html = '<div class="hm-note" style="margin-top:0;margin-bottom:0.7em">Tap any available hack to run it. Hacks that need a nearby device, door, camera, car, or Zoi light up in <span class="c-gr">green</span> when a target is in range (' + radarRadius() + 'm).</div>';
        var lastCat = '';
        HACK_CATALOG.forEach(function (h, idx) {
            if (h.cat !== lastCat) {
                lastCat = h.cat;
                html += '<div class="hm-cat">' + esc(h.cat) + '</div>';
            }
            var locked = r < h.rank;
            var matches = locked ? [] : matchingTargets(h.target);
            var hasTarget = h.target === 'self' || h.target === 'student_or_self' || matches.length > 0;
            var disabled = locked || !hasTarget;
            var tagCls = locked ? 'locked' : (hasTarget ? 'ready' : 'need');
            var tagTxt = locked ? ('RANK ' + h.rank) : (h.target === 'self' ? 'READY'
                : (h.target === 'student_or_self' ? (matches.length > 1 ? ((matches.length - 1) + ' NEARBY / AUTO') : 'AUTO-SCAN')
                : (matches.length ? (matches.length + ' IN RANGE') : 'NO TARGET')));
            html += '<div class="hm-hack' + (disabled ? ' disabled' : '') + '" data-hi="' + idx + '">' +
                '<div class="hm-hack-top"><span class="hm-hack-name">' + esc(h.name) + '</span>' +
                '<span class="hm-hack-tag ' + tagCls + '">' + tagTxt + '</span></div>' +
                '<div class="hm-hack-desc">' + esc(h.desc) + '</div>' +
                '<div class="hm-hack-meta">TRACE +' + h.trace + '  //  MIN RANK ' + h.rank + '</div></div>';
        });
        el.innerHTML = html;
        var cards = el.querySelectorAll('.hm-hack');
        for (var i = 0; i < cards.length; i++) {
            cards[i].addEventListener('click', function (e) {
                var h = HACK_CATALOG[parseInt(e.currentTarget.getAttribute('data-hi'), 10)];
                if (h) { triggerHack(h); }
            });
        }
    }

    var jobBusy = false;
    function renderJobs() {
        var el = $('scr-jobs');
        if (!state) { el.innerHTML = '<div class="hm-note">Connecting to Dark Net Board...</div>'; return; }
        var c = state.contract;
        var html = '';
        if (c) {
            var steps = '';
            (c.steps || []).forEach(function (st) {
                steps += '<div class="hm-step' + (st.done ? ' done' : '') + '"><i class="' + (st.done ? 'c-gr' : 'c-cy') + '">' +
                    (st.done ? '[x]' : '[ ]') + '</i><span>' + esc(st.text) + '</span></div>';
            });
            html += '<div class="hm-card"><div class="hm-label">ACTIVE DARK NET CONTRACT</div>' + steps +
                '<div class="hm-row"><span class="hm-label">PAYOUT</span><span class="c-gr">' + Number(c.pay).toLocaleString() + ' Mew</span></div>' +
                '<div class="hm-row"><span class="hm-label">BONUS REWARD</span><span>+' + c.xp + ' XP  /  +' + c.cred + ' Cred</span></div>' +
                '<div class="hm-row"><span class="hm-label">TIME LEFT</span><span class="' + (c.hours_left <= 4 ? 'c-am' : '') + '">' + c.hours_left + ' hours</span></div>' +
                '</div><div class="hm-btn warn" id="hm-job-drop">' + (jobBusy ? 'UPDATING...' : 'ABANDON CONTRACT (-3 CRED)') + '</div>';
        } else {
            html += '<div class="hm-card"><div class="hm-label">DARK NET CONTRACT BOARD</div>' +
                '<div class="hm-note">No active contract. Accept a procedural 1–3 step hacking job targeting real Zois, devices, and locations nearby. Higher Hacker Rank unlocks bigger jobs and higher payouts.</div></div>' +
                '<div class="hm-btn" id="hm-job-take">' + (jobBusy ? 'DECRYPTING...' : 'FIND A NEW CONTRACT') + '</div>';
        }
        html += '<div class="hm-note" style="margin-top:1.1em">Completed contracts: <b>' + state.contracts_done + '</b>  //  Current payout multiplier: <b>x' + Number(state.pay_multiplier || 1).toFixed(2) + '</b></div>';
        el.innerHTML = html;
        var take = $('hm-job-take'), drop = $('hm-job-drop');
        if (take) { take.addEventListener('click', function () { if (!jobBusy) { jobBusy = true; send('accept'); renderJobs(); } }); }
        if (drop) { drop.addEventListener('click', function () { if (!jobBusy) { jobBusy = true; send('abandon'); renderJobs(); } }); }
    }

    // ------------------------------------------------------------------ Sticky Radar
    var DEVICES = { TV01: 1, LGOLEDFlex: 1, Computer01: 1, Laptop01: 1, PCCafeComputer: 1, Microwave01: 1, Fridge01: 1,
        Fridge02: 1, Fridge04: 1, KitchenRange01: 1, Induction01: 1, WashingMachine01: 1, Dryer01: 1 };
    var REGISTERS = { POS01: 1, DEV_POS01: 1 };
    var CAMERAS = { CCTV01: 1, JailCCTV01: 1 };
    function classify(dt) {
        if (!dt) { return null; }
        if (DEVICES[dt]) { return { kind: 'dev', subKind: 'device', hack: 'Overload Device', weight: 10 }; }
        if (/^(Door0[1-49]|Gate0[1-4])$/.test(dt)) { return { kind: 'dev', subKind: 'door', hack: rankOf() >= 2 ? 'Bypass Lock / Lock Down' : 'Bypass Lock', weight: 15 }; }
        if (REGISTERS[dt]) { return { kind: 'dev', subKind: 'register', hack: 'Hack Register', weight: 40 }; }
        if (CAMERAS[dt]) { return { kind: 'dev', subKind: 'camera', hack: 'Tap Camera Feed', weight: 15 }; }
        return null;
    }
    function zoiHacks(adult, student) {
        if (student) { return { hack: 'Hack School Grades (Student)', weight: 25 }; }
        if (!adult) { return { hack: 'Minor (off limits)', weight: 0 }; }
        var r = rankOf(), list = ['Plant Messages', 'Boost'];
        if (r >= 2) { list.push('Smear', 'Frame Cheating'); }
        if (r >= 3) { list.push('Sabotage Stage', 'Plant Evidence'); }
        if (r >= 4) { list.push('Blackmail'); }
        return { hack: list.join(' / '), weight: r >= 4 ? 30 : 20 };
    }
    function iceLevel(weight) {
        var r = rankOf();
        var lvl = 1 + Math.floor(weight / 15) + (r <= 3 ? 1 : 0) - (r >= 8 ? 1 : 0);
        return Math.max(1, Math.min(4, lvl));
    }
    var ICE_NAMES = ['', 'ICE I', 'ICE II', 'ICE III', 'ICE IV'];
    var ICE_COLORS = ['', 'c-gr', 'c-cy', 'c-am', 'c-rd'];

    var dtCache = {};
    var stickyMap = {};   // id -> { ...target, seenAt, stale }
    var STICKY_MS = 20000;
    var targets = [];
    var scanning = false;
    var lastScan = 0;

    function scanRadar() {
        if (scanning) { return; }
        scanning = true;
        lastScan = Date.now();
        var radius = radarRadius();
        var now = Date.now();
        var seenNow = {};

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
                    if (c) {
                        var key = 'o:' + o.entity_id;
                        seenNow[key] = 1;
                        stickyMap[key] = { id: o.entity_id, kind: c.kind, subKind: c.subKind, name: o.name, hack: c.hack,
                            weight: c.weight, d: o.distance, a: o.angle, seenAt: now, stale: false };
                    }
                });
            });
        });
        var pZois = cli('entity.scan_characters', { radius: radius, limit: 16, ref: 'pawn', sort: 'distance' }).then(function (r) {
            var d = dataOf(r);
            ((d && d.characters) || []).forEach(function (c) {
                if (c.entity_id === who.id || c.distance < 0.3) { return; }
                var adult = ['Youth', 'Adult', 'Old', 'Elderly'].indexOf(c.age_group) >= 0;
                var student = ['Child', 'LowTeen', 'HighTeen'].indexOf(c.age_group) >= 0;
                var z = zoiHacks(adult, student);
                var key = 'z:' + c.entity_id;
                seenNow[key] = 1;
                stickyMap[key] = { id: c.entity_id, kind: 'zoi', subKind: student ? 'student' : 'zoi', adult: adult, student: student,
                    name: ((c.first_name || '') + ' ' + (c.last_name || '')).trim() || 'Zoi',
                    hack: z.hack, weight: z.weight, d: c.distance, a: c.angle, seenAt: now, stale: false };
            });
        });
        var pCars = cli('entity.scan_vehicles', { radius: radius, limit: 12, ref: 'pawn', sort: 'distance' }).then(function (r) {
            var d = dataOf(r);
            ((d && d.vehicles) || []).forEach(function (v) {
                if (/bicycle|motorcycle|scooter|kick/i.test(v.vehicle_type || '')) { return; }
                var key = 'v:' + (v.entity_id || v.vehicle_type);
                seenNow[key] = 1;
                stickyMap[key] = { id: v.entity_id, kind: 'car', subKind: 'car', name: v.vehicle_type || 'Vehicle',
                    hack: rankOf() >= 5 ? 'Hijack Car / Remote Drive' : 'Hijack Car (parked, owned)',
                    weight: 30, d: v.distance, a: v.angle, seenAt: now, stale: false };
            });
        });
        Promise.all([pObjects, pZois, pCars]).then(function () {
            var merged = [];
            for (var k in stickyMap) {
                if (!Object.prototype.hasOwnProperty.call(stickyMap, k)) { continue; }
                var item = stickyMap[k];
                if (!seenNow[k]) {
                    if (now - item.seenAt > STICKY_MS) { delete stickyMap[k]; continue; }
                    item.stale = true;
                }
                merged.push(item);
            }
            merged.sort(function (x, y) { return (x.stale === y.stale) ? (x.d - y.d) : (x.stale ? 1 : -1); });
            targets = merged;
            scanning = false;
            if (tab === 'radar') { renderRadar(); }
            else if (tab === 'hacks') { renderHacks(); }
        }, function () { scanning = false; });
    }

    var pingUntil = 0;
    var selectedTargetId = null;

    function triggerPing() {
        pingUntil = Date.now() + 8000;
        send('ping', String(targets.length));
        scanRadar();
        renderRadar();
        setTimeout(function () { if (tab === 'radar') { renderRadar(); } }, 8200);
    }

    function openTargetHackPicker(t) {
        var r = rankOf();
        var hacks = HACK_CATALOG.filter(function (h) {
            if (r < h.rank) { return false; }
            if (t.subKind === 'student') { return h.target === 'student_or_self'; }
            if (t.kind === 'zoi') { return t.adult && h.target === 'zoi'; }
            if (t.kind === 'car') { return h.target === 'car'; }
            return h.target === t.subKind;
        });
        if (!hacks.length) {
            pushAlert('No unlocked hacks available for ' + t.name + '.');
            return;
        }
        if (hacks.length === 1) {
            executeHack(hacks[0], t.id, t.name);
            return;
        }
        var el = $('hm-picker');
        var list = '';
        hacks.forEach(function (h, idx) {
            list += '<div class="hm-target" data-hi="' + idx + '">' +
                '<div class="dot" style="background:#39ff9c;box-shadow:0 0 0.5em #39ff9c"></div>' +
                '<div class="nm">' + esc(h.name) + '<small>Trace +' + h.trace + ' // ' + esc(h.desc) + '</small></div></div>';
        });
        el.innerHTML =
            '<div class="hm-ov-head"><div class="hm-ov-title">HACK // ' + esc(t.name) + '</div>' +
            '<div class="hm-btn sm warn" id="hm-pick-cancel">CANCEL</div></div>' +
            '<div class="hm-ov-scroll" id="hm-pick-scroll">' + list + '</div>';
        el.className = 'hm-overlay';
        $('hm-pick-cancel').addEventListener('click', function () { el.className = 'hm-overlay hm-hidden'; });
        var rows = el.querySelectorAll('.hm-target');
        for (var i = 0; i < rows.length; i++) {
            rows[i].addEventListener('click', function (e) {
                var h = hacks[parseInt(e.currentTarget.getAttribute('data-hi'), 10)];
                el.className = 'hm-overlay hm-hidden';
                if (h) { executeHack(h, t.id, t.name); }
            });
        }
    }

    function renderRadar() {
        var el = $('scr-radar');
        var radius = radarRadius();
        var pingActive = Date.now() < pingUntil;
        var blips = '<div class="hm-blip me" style="left:50%;top:50%"></div>';
        var linesSvg = '';
        targets.forEach(function (t) {
            var a = (t.a || 0) * Math.PI / 180;
            var k = Math.min(1, t.d / radius) * 46;
            var bx = 50 + Math.sin(a) * k;
            var by = 50 - Math.cos(a) * k;
            var blipCls = t.student ? 'stu' : t.kind;
            var color = t.student ? '#39ff9c' : (t.kind === 'zoi' ? '#ff2bd6' : (t.kind === 'car' ? '#ffb21e' : '#19f3ff'));
            var isSel = selectedTargetId && selectedTargetId === t.id;
            if (pingActive || isSel) {
                linesSvg += '<line class="hm-trace-line' + (isSel ? ' sel' : '') + (t.stale ? ' stale' : '') +
                    '" x1="50" y1="50" x2="' + bx.toFixed(1) + '" y2="' + by.toFixed(1) +
                    '" stroke="' + (isSel ? '#ffffff' : color) + '" />';
            }
            blips += '<div class="hm-blip ' + blipCls + (t.stale ? ' stale' : '') + (isSel ? ' sel' : '') +
                '" style="left:' + bx + '%;top:' + by + '%"></div>';
        });
        var rings = '';
        [33, 66].forEach(function (p) {
            var off = (100 - p) / 2;
            rings += '<div class="hm-ring" style="left:' + off + '%;top:' + off + '%;width:' + p + '%;height:' + p + '%"></div>';
        });
        var list = '';
        targets.forEach(function (t, idx) {
            var color = t.student ? '#39ff9c' : (t.kind === 'zoi' ? '#ff2bd6' : (t.kind === 'car' ? '#ffb21e' : '#19f3ff'));
            var ice = t.weight > 0 ? iceLevel(t.weight) : 0;
            list += '<div class="hm-target' + (t.stale ? ' stale' : '') + '" data-ti="' + idx + '">' +
                '<div class="dot" style="background:' + color + ';box-shadow:0 0 0.5em ' + color + '"></div>' +
                '<div class="nm">' + esc(t.name) + '<small>' + esc(t.hack) + (t.stale ? ' · Signal fading' : '') + '</small></div>' +
                (ice ? '<span class="hm-ice ' + ICE_COLORS[ice] + '">' + ICE_NAMES[ice] + '</span>' : '') +
                '<span class="ds">' + Math.round(t.d) + 'm</span></div>';
        });
        if (!list) { list = '<div class="hm-note">' + (scanning ? 'Scanning area...' : 'No hackable targets in range. Move closer to devices, doors, registers, cameras, cars, or Zois.') + '</div>'; }
        var svgOverlay = '<svg class="hm-trace-svg" viewBox="0 0 100 100" preserveAspectRatio="none">' + linesSvg + '</svg>';
        var pingWave = pingActive ? '<div class="hm-ping-wave"></div>' : '';
        var radarBox = '<div id="hm-radar" class="' + (pingActive ? 'ping-on' : '') + '">' + rings +
            '<div class="hm-axis" style="left:50%;top:0;bottom:0;width:0.08em"></div>' +
            '<div class="hm-axis" style="top:50%;left:0;right:0;height:0.08em"></div>' +
            svgOverlay + pingWave +
            '<div id="hm-sweep"></div>' + blips + '</div>' +
            '<div class="hm-btn" id="hm-ping-btn" style="margin:0 0 0.7em 0;padding:0.55em 0.7em;font-size:1.12em">' +
            (pingActive ? 'PING ACTIVE // TRACING NODES...' : '&#9889; PING NETWORK (TRACE LINES)') + '</div>' +
            '<div class="hm-row" style="margin:0 0 0.5em 0"><span class="hm-label">RANGE ' + radius + 'M (+4M/RANK)</span><span class="c-cy">' + targets.length + ' TARGETS</span></div>';
        var listBox = '<div class="hm-card" style="padding:0.4em 0.9em">' + list + '</div>';
        el.innerHTML = '<div class="hm-radar-wrap"><div class="hm-radar-left">' + radarBox + '</div><div class="hm-radar-right">' + listBox + '</div></div>';
        var pingBtn = $('hm-ping-btn');
        if (pingBtn) { pingBtn.addEventListener('click', triggerPing); }
        var rows = el.querySelectorAll('.hm-target');
        for (var i = 0; i < rows.length; i++) {
            rows[i].addEventListener('click', function (e) {
                var t = targets[parseInt(e.currentTarget.getAttribute('data-ti'), 10)];
                if (t) {
                    selectedTargetId = t.id;
                    openTargetHackPicker(t);
                }
            });
        }
    }

    // ------------------------------------------------------------------ alerts
    var alerts = [];
    var bannerTimer = null;
    function alertLevel(text) {
        if (/BUSTED|traced!|police are|FIREWALL|ICE caught|arrest/i.test(text)) { return 'rd'; }
        if (/locked|needs rank|firewalled|expired|HEAT|dropped|not happy|couldn't|no one|nobody|first,|Could not|No valid/i.test(text)) { return 'am'; }
        return 'cy';
    }
    function pushAlert(text) {
        text = String(text || '').replace(/^\[ZERO TRACE\]\s*/, '');
        if (!text) { return; }
        var lvl = alertLevel(text);
        var now = new Date();
        var hh = ('0' + now.getHours()).slice(-2) + ':' + ('0' + now.getMinutes()).slice(-2);
        alerts.unshift({ text: text, lvl: lvl, t: hh });
        if (alerts.length > 40) { alerts.pop(); }
        if (visible) {
            var b = $('hm-banner');
            b.className = lvl;
            b.textContent = text;
            if (bannerTimer) { clearTimeout(bannerTimer); }
            bannerTimer = setTimeout(function () { b.className = 'hm-hidden'; }, 4500);
        }
        if (tab === 'log') { renderLog(); }
    }
    function renderLog() {
        var el = $('scr-log');
        if (!alerts.length) { el.innerHTML = '<div class="hm-note">No activity yet. Hack results, contract updates, rank-ups, and police warnings appear here.</div>'; return; }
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
                (game.win ? 'Half of this hack\'s Trace has been scrubbed.' : (game.skipped ? 'No bonus, no penalty.' : 'Extra Trace and Heat added.')) + '</div>';
            return;
        }
        var codeHtml = '';
        game.code.forEach(function (c, i) {
            codeHtml += '<div class="' + (i < game.pos ? 'ok' : (i === game.pos ? 'next' : '')) + '">' + c + '</div>';
        });
        var gridHtml = '';
        game.grid.forEach(function (c, i) { gridHtml += '<div class="mg-cell" data-i="' + i + '">' + c + '</div>'; });
        var pct = 100 * game.left / game.total;
        g.innerHTML = '<div class="mg-title">ICE BREACH // ' + esc(game.label) + '</div>' +
            '<div class="mg-sub">Click the hex pairs in order before the timer runs out. Wrong picks cost 1.5s.</div>' +
            '<div class="mg-code">' + codeHtml + '</div>' +
            '<div class="mg-grid">' + gridHtml + '</div>' +
            '<div class="mg-timer">' + bar(pct, pct < 30 ? 'rd' : (pct < 60 ? 'am' : 'cy')) + '</div>' +
            '<div class="hm-btn" id="mg-skip" style="font-size:1.1em;padding:0.6em;margin-top:1.1em">SKIP (NO BONUS)</div>';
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

    // ------------------------------------------------------------------ Cohtml-safe wheel scrolling
    function activeScrollContainer() {
        var g = $('hm-guide');
        if (g && g.className.indexOf('hm-hidden') < 0) { return $('hm-guide-scroll'); }
        var p = $('hm-picker');
        if (p && p.className.indexOf('hm-hidden') < 0) { return $('hm-pick-scroll'); }
        return $('scr-' + tab);
    }
    root.addEventListener('wheel', function (e) {
        var sc = activeScrollContainer();
        if (sc) {
            var dy = e.deltaY || 0;
            if (e.deltaMode === 1) { dy *= 32; }
            else if (e.deltaMode === 2) { dy *= sc.clientHeight; }
            sc.scrollTop += dy;
        }
        e.preventDefault();
        e.stopPropagation();
    }, { passive: false });

    // ------------------------------------------------------------------ open / close
    var pollTimer = null;
    var stateTimer = 0;

    function openApp() {
        visible = true;
        showView();
        applyLayout();
        measurePhone().then(function (r) { if (r) { phoneRect = r; if (!expanded) { applyLayout(); } } });
        refreshWho(function () { send('state'); scanRadar(); });
        maybeShowFirstTimeGuide();
        render();
        if (!pollTimer) { pollTimer = setInterval(poll, 600); }
    }
    function closeApp() {
        visible = false;
        $('hm-banner').className = 'hm-hidden';
        $('hm-picker').className = 'hm-overlay hm-hidden';
        if (game && !game.over) { endGame(false); }
        hideView();
        if (pollTimer) { clearInterval(pollTimer); pollTimer = null; }
    }
    function poll() {
        if (!visible) { return; }
        cli('phone.list_apps').then(function (r) {
            var d = dataOf(r);
            if (d && d.phone_open === false && !expanded) { closeApp(); return; }
            if (!expanded) {
                measurePhone().then(function (pr) {
                    if (pr && visible && (!phoneRect || pr.x !== phoneRect.x || pr.y !== phoneRect.y || pr.w !== phoneRect.w)) {
                        phoneRect = pr;
                        applyLayout();
                    }
                });
            }
        });
        stateTimer += 1;
        if (stateTimer % 8 === 0) { send('state'); }
        if ((tab === 'radar' || tab === 'hacks') && Date.now() - lastScan > 3000) { scanRadar(); }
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

    render();
    log('app ready (' + MOD + ')');
})();
