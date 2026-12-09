/**
 * Zero Trace Network -- Computer / Battlestation Terminal Website UI.
 * Displays hacker rank, XP progress, unlockable perks/skills by rank,
 * active/available Dark Net contracts, and recent completed missions.
 */
(function () {
    'use strict';

    var MOD = wf.MOD_ID;
    var root = wf.root;
    function $(id) { return document.getElementById(id); }
    function esc(s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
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

    var RANKS = [
        { r: 1, title: 'Script Kiddie', xp: 0, perks: 'Skim Funds, Overload Device, Bypass Lock, Tap Camera, Hack Register, Hijack Car, Plant Messages, Boost on Bubbly, Wipe Record (Gov).' },
        { r: 2, title: 'Lurker', xp: 100, perks: 'Unlocks Lock Down Door, Smear on Bubbly, Frame for Cheating, Pay Raise/Cut, Hack School Grades. +15% Payouts, +4m Radar.' },
        { r: 3, title: 'Phreaker', xp: 250, perks: 'Unlocks Plant Evidence (Gov) & Get Them Fired. +30% Payouts, lower Gov firewall risk.' },
        { r: 4, title: 'Intruder', xp: 450, perks: 'Unlocks Blackmail & 2-step Dark Net Contracts. +45% Payouts, stronger police evade chance.' },
        { r: 5, title: 'Deck Jockey', xp: 700, perks: 'Unlocks Remote Drive & Tip Off Police. +60% Payouts, 30m Radar range.' },
        { r: 6, title: 'Cipher', xp: 1000, perks: 'Unlocks Seal Court Records (Gov). +75% Payouts, higher ICE Breach time bonus.' },
        { r: 7, title: 'Shadow', xp: 1400, perks: 'Unlocks 3-step High-Value Dark Net Contracts. +90% Payouts, 38m Radar range.' },
        { r: 8, title: 'Netrunner', xp: 1900, perks: 'Reduced ICE Breach difficulty (-1 tier). +105% Payouts, 10% Gov firewall risk.' },
        { r: 9, title: 'Ghost', xp: 2500, perks: '+120% Payouts, 46m Radar range, elite police evade bonus.' },
        { r: 10, title: 'Zero Trace', xp: 3200, perks: '0% Gov firewall failure, +135% Payouts, 50m Radar range, maximum evade mastery.' }
    ];

    var visible = false;
    var page = 'overview';
    var state = null;
    var who = { id: null, name: '' };
    var history = [];
    var queue = [];
    var seq = Date.now();

    function send(cmd, arg) {
        if (!who.id) { return; }
        seq += 1;
        queue.push(seq + '|' + cmd + '|' + (arg || '') + '|' + who.id);
        if (queue.length > 6) { queue.shift(); }
        cli('uimod.cfg_save', { mod_id: 'HackerManyeApp', section: 'bridge', key: 'cmd', value: queue.join(';') });
    }

    function place() {
        var vw = window.innerWidth || 1920, vh = window.innerHeight || 1080;
        var w = Math.min(Math.round(vw * 0.62), 1120);
        var h = Math.min(Math.round(vh * 0.76), 740);
        var x = Math.round((vw - w) / 2);
        var y = Math.round((vh - h) / 2);
        root.style.left = x + 'px'; root.style.top = y + 'px';
        root.style.width = w + 'px'; root.style.height = h + 'px';
        try { inzoi.view.setContentRect(x, y, w, h); } catch (e) {}
    }

    function setPage(p) {
        page = p;
        var items = document.querySelectorAll('.zt-nav-item');
        for (var i = 0; i < items.length; i++) {
            items[i].className = 'zt-nav-item' + (items[i].getAttribute('data-page') === p ? ' on' : '');
        }
        ['overview', 'perks', 'missions', 'history'].forEach(function (n) {
            $('pg-' + n).className = 'zt-page' + (n === p ? '' : ' hidden');
        });
        render();
    }

    function render() {
        if (page === 'overview') { renderOverview(); }
        else if (page === 'perks') { renderPerks(); }
        else if (page === 'missions') { renderMissions(); }
        else { renderHistory(); }
    }

    function renderOverview() {
        var el = $('pg-overview');
        if (!state) {
            el.innerHTML = '<div class="zt-card"><div class="zt-lbl">STATUS</div><div class="zt-note">Establishing encrypted link to Zero Trace Network...</div></div>';
            return;
        }
        var s = state;
        var xpPct = s.xp_next ? Math.min(100, Math.round(100 * s.xp / s.xp_next)) : 100;
        var trace = Math.min(100, s.trace || 0);
        var tCls = trace >= 75 ? 'rd' : (trace >= 40 ? 'am' : '');
        el.innerHTML =
            '<div class="zt-grid">' +
              '<div class="zt-col-2">' +
                '<div class="zt-card"><div class="zt-lbl">OPERATOR RANK (' + s.rank + ' / ' + s.max_rank + ')</div>' +
                '<div class="zt-big c-gr">' + esc(s.title) + '</div>' +
                '<div class="zt-row"><span class="zt-lbl">EXPERIENCE TO NEXT RANK</span><span>' + s.xp + (s.xp_next ? ' / ' + s.xp_next + ' XP' : ' MAX') + '</span></div>' +
                '<div class="zt-bar"><div class="zt-fill" style="width:' + xpPct + '%"></div></div></div>' +
                '<div class="zt-card"><div class="zt-lbl">TRACE &amp; SECURITY</div>' +
                '<div class="zt-row"><span>Trace Level</span><span class="' + (tCls ? 'c-' + tCls : 'c-cy') + '">' + trace + ' / 100</span></div>' +
                '<div class="zt-bar"><div class="zt-fill ' + tCls + '" style="width:' + trace + '%"></div></div>' +
                '<div class="zt-row"><span>Network Heat</span><span>' + Math.round(s.heat || 0) + ' / 6</span></div>' +
                '<div class="zt-row"><span>Disguise Stealth</span><span class="c-cy">' + (s.disguise_pct ? ('-' + s.disguise_pct + '% Trace') : 'None') + '</span></div></div>' +
              '</div>' +
              '<div class="zt-col-2">' +
                '<div class="zt-card"><div class="zt-lbl">NETWORK METRICS</div>' +
                '<div class="zt-row"><span>Street Cred</span><span class="c-gr">' + s.cred + '</span></div>' +
                '<div class="zt-row"><span>Payout Multiplier</span><span>x' + Number(s.pay_multiplier || 1).toFixed(2) + '</span></div>' +
                '<div class="zt-row"><span>Gov Firewall Risk</span><span>' + Math.round((s.gov_fail_chance || 0) * 100) + '%</span></div>' +
                '<div class="zt-row"><span>Radar Range</span><span>' + (10 + 4 * s.rank) + ' m</span></div>' +
                '<div class="zt-row"><span>Total Hacks</span><span>' + s.hacks + '</span></div>' +
                '<div class="zt-row"><span>Contracts Completed</span><span>' + s.contracts_done + '</span></div>' +
                '<div class="zt-row"><span>Arrests</span><span>' + s.arrests + '</span></div></div>' +
              '</div>' +
            '</div>';
    }

    function renderPerks() {
        var r = (state && state.rank) || 1;
        var html = '<div class="zt-note" style="margin-top:0;margin-bottom:12px">Earn XP from hacks and Dark Net Contracts to unlock higher ranks, new exploits, bigger payouts, and stronger stealth.</div>';
        RANKS.forEach(function (rk) {
            var unlocked = r >= rk.r;
            html += '<div class="zt-perk' + (unlocked ? '' : ' locked') + '">' +
                '<div class="zt-perk-rk">RANK ' + rk.r + '</div>' +
                '<div class="zt-perk-body"><div class="zt-perk-title">' + esc(rk.title) + ' <span style="font-weight:normal;color:#7fa89a">(' + rk.xp + ' XP)</span> ' +
                (unlocked ? '<span class="c-gr">[UNLOCKED]</span>' : '<span class="c-am">[LOCKED]</span>') + '</div>' +
                '<div class="zt-perk-desc">' + esc(rk.perks) + '</div></div></div>';
        });
        $('pg-perks').innerHTML = html;
    }

    function renderMissions() {
        var el = $('pg-missions');
        if (!state) { el.innerHTML = '<div class="zt-note">Connecting...</div>'; return; }
        var c = state.contract;
        if (c) {
            var steps = '';
            (c.steps || []).forEach(function (st) {
                steps += '<div class="zt-step' + (st.done ? ' done' : '') + '"><i class="' + (st.done ? 'c-gr' : 'c-cy') + '">' + (st.done ? '[x]' : '[ ]') + '</i><span>' + esc(st.text) + '</span></div>';
            });
            el.innerHTML = '<div class="zt-card"><div class="zt-lbl">ACCEPTED CONTRACT</div>' + steps +
                '<div class="zt-row" style="margin-top:14px"><span>Payout</span><span class="c-gr">' + Number(c.pay).toLocaleString() + ' Mew</span></div>' +
                '<div class="zt-row"><span>Bonus</span><span>+' + c.xp + ' XP / +' + c.cred + ' Cred</span></div>' +
                '<div class="zt-row"><span>Time Remaining</span><span>' + c.hours_left + ' hours</span></div>' +
                '<div class="zt-btn warn" id="zt-drop">ABANDON CONTRACT (-3 CRED)</div></div>';
            $('zt-drop').addEventListener('click', function () { send('abandon'); });
        } else {
            el.innerHTML = '<div class="zt-card"><div class="zt-lbl">AVAILABLE DARK NET OFFERS</div>' +
                '<div class="zt-note">Request a fresh procedural 1–3 step contract matched to your current Hacker Rank and nearby city targets.</div>' +
                '<div class="zt-btn" id="zt-take">ACCEPT NEW CONTRACT</div></div>';
            $('zt-take').addEventListener('click', function () { send('accept'); });
        }
    }

    function renderHistory() {
        var el = $('pg-history');
        if (!history.length) {
            el.innerHTML = '<div class="zt-card"><div class="zt-lbl">RECENT COMPLETED MISSIONS</div><div class="zt-note">Completed contracts this session will be logged here. Total career contracts completed: <b>' + ((state && state.contracts_done) || 0) + '</b>.</div></div>';
            return;
        }
        var html = '<div class="zt-lbl" style="margin-bottom:10px">RECENT COMPLETED MISSIONS</div>';
        history.forEach(function (h) {
            html += '<div class="zt-card"><div class="zt-row" style="margin-top:0"><span class="c-gr">' + esc(h.title) + '</span><span>' + esc(h.time) + '</span></div></div>';
        });
        el.innerHTML = html;
    }

    var navs = document.querySelectorAll('.zt-nav-item');
    for (var i = 0; i < navs.length; i++) {
        navs[i].addEventListener('click', function (e) { setPage(e.currentTarget.getAttribute('data-page')); });
    }
    $('zt-close').addEventListener('click', function () {
        visible = false;
        try { inzoi.view.command('hide'); } catch (e) { try { inzoi.view.hide(); } catch (e2) {} }
    });

    root.addEventListener('wheel', function (e) {
        var sc = $('pg-' + page);
        if (sc) { sc.scrollTop += (e.deltaY || 0); }
        e.preventDefault(); e.stopPropagation();
    }, { passive: false });

    inzoi.trigger.onActivated(function () {
        visible = true;
        try { inzoi.view.show(); } catch (e) {}
        place();
        cli('entity.get_possessed').then(function (r) {
            var d = dataOf(r);
            if (d && d.entity_id) {
                who.id = d.entity_id;
                $('zt-who').textContent = 'OPERATOR #' + who.id;
                send('state');
            }
        });
        render();
    });

    inzoi.event.on('lua_message.zt_state', function (d) {
        var s = payload(d);
        if (s && s.rank !== undefined) {
            state = s;
            $('zt-foot-stat').textContent = 'RANK ' + s.rank + ' // ' + s.title.toUpperCase();
            if (visible) { render(); }
        }
    });
    inzoi.event.on('lua_message.zt_alert', function (d) {
        var t = payload(d).text;
        if (t && /JOB COMPLETE/i.test(t)) {
            var now = new Date();
            history.unshift({ title: String(t).replace(/^\[ZERO TRACE\]\s*/, ''), time: ('0' + now.getHours()).slice(-2) + ':' + ('0' + now.getMinutes()).slice(-2) });
            if (history.length > 10) { history.pop(); }
            if (visible && page === 'history') { renderHistory(); }
        }
    });
})();
