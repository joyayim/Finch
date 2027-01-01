// Original per-expression choreography. State transitions live in assistant.js.
function hexToRgbTuple(hex) {
    const clean = hex.replace('#', '');
    const r = parseInt(clean.slice(0, 2), 16) / 255;
    const g = parseInt(clean.slice(2, 4), 16) / 255;
    const b = parseInt(clean.slice(4, 6), 16) / 255;
    return [
        Number.isFinite(r) ? r : 0,
        Number.isFinite(g) ? g : 0,
        Number.isFinite(b) ? b : 0,
    ];
}
function mixColorTriplet(from, to, t) {
    const k = Math.max(0, Math.min(1, t));
    return [
        [
            from[0][0] + (to[0][0] - from[0][0]) * k,
            from[0][1] + (to[0][1] - from[0][1]) * k,
            from[0][2] + (to[0][2] - from[0][2]) * k,
        ],
        [
            from[1][0] + (to[1][0] - from[1][0]) * k,
            from[1][1] + (to[1][1] - from[1][1]) * k,
            from[1][2] + (to[1][2] - from[1][2]) * k,
        ],
        [
            from[2][0] + (to[2][0] - from[2][0]) * k,
            from[2][1] + (to[2][1] - from[2][1]) * k,
            from[2][2] + (to[2][2] - from[2][2]) * k,
        ],
    ];
}
const POSE_TAU = Math.PI * 2;
function periodicBlink(phase, doubleBlink) {
    const cycle = ((phase % 1) + 1) % 1;
    const first = Math.exp(-Math.pow((cycle - 0.14) / 0.022, 2));
    const second = doubleBlink
        ? Math.exp(-Math.pow((cycle - 0.25) / 0.022, 2))
        : 0;
    return 1 - 0.94 * Math.max(first, second);
}
/**
 * Computes bespoke, lively 3D pose dynamics for every one of the 16 DD verdict states.
 * Coordinates live in the original 256×256 avatar framing from canvasplay/source/film.js.
 */
function computeDDStatePose(input) {
    const { id, timeSec, phaseOffset } = input;
    const t = timeSec + phaseOffset;
    let x = 128;
    let y = 129;
    let w = 186;
    let pitch = -0.06;
    let yaw = 0;
    let roll = 0;
    let blink = 1;
    let light = t * 0.9;
    switch (id) {
        case 1: {
            // 待命 · 好奇左望: buoyant float, wide scouting yaw, playful double-blink
            const p = t * 1.45;
            y = 129 - 8 * Math.sin(p);
            x = 128 + 3 * Math.cos(p * 0.5);
            yaw = -0.14 + 0.34 * Math.sin(p * 0.8);
            pitch = -0.08 + 0.1 * Math.cos(p);
            roll = 0.06 * Math.sin(p * 0.9);
            w = 186 + 4 * Math.sin(p * 1.2);
            blink = periodicBlink(t / 3.8, true);
            light = t * 1.1;
            break;
        }
        case 2: {
            // 审阅中 · 专注下望: forward reading pitch + crisp L->R scanning sweep + micro-nods
            const scanPhase = ((t * 0.72) % 1 + 1) % 1;
            const sweep = Math.sin(scanPhase * POSE_TAU);
            yaw = sweep * 0.3;
            pitch = 0.14 + 0.07 * Math.sin(t * 4.2);
            y = 130 - 5 * Math.abs(Math.sin(t * 2.2));
            roll = 0.06 * Math.cos(scanPhase * POSE_TAU);
            w = 189 + 5 * Math.sin(t * 3.0);
            blink = periodicBlink(t / 2.9, false);
            light = t * 1.85;
            break;
        }
        case 3: {
            // 偏航关注 · 侧望: alert sideways glance with inquisitive tilt
            const p = t * 1.65;
            yaw = 0.22 + 0.18 * Math.sin(p * 0.95);
            pitch = -0.04 + 0.09 * Math.sin(p * 1.3);
            roll = 0.13 * Math.sin(p * 0.85);
            y = 129 - 6 * Math.sin(p);
            w = 187 + 4 * Math.cos(p * 1.4);
            blink = periodicBlink(t / 3.2, true);
            light = t * 1.3;
            break;
        }
        case 4: {
            // 稳健达标 · 平视: confident affirmative "Yes" nod + smooth yaw
            const cycle = ((t * 0.42) % 1 + 1) % 1;
            const nod = cycle < 0.38
                ? Math.sin((cycle / 0.38) * POSE_TAU) * Math.sin((cycle / 0.38) * Math.PI)
                : 0;
            pitch = -0.05 + 0.2 * nod + 0.05 * Math.sin(t * 1.3);
            yaw = 0.2 * Math.sin(t * 1.05);
            roll = 0.04 * Math.cos(t * 1.1);
            y = 129 - 5 * Math.sin(t * 1.8) + nod * 5;
            w = 186 + 3 * Math.sin(t * 1.8);
            blink = periodicBlink(t / 3.6, false);
            light = t * 1.15;
            break;
        }
        case 5: {
            // 琥珀预警 · 灵动下望: detective peering, leans closer with tilt
            const p = t * 1.7;
            roll = 0.15 * Math.sin(p * 0.85);
            pitch = 0.1 + 0.08 * Math.sin(p * 1.2);
            yaw = 0.28 * Math.sin(p * 0.65);
            y = 129 - 6 * Math.sin(p);
            w = 191 + 7 * (0.5 + 0.5 * Math.sin(p * 1.1));
            blink = periodicBlink(t / 2.7, true);
            light = t * 1.6;
            break;
        }
        case 6: {
            // 人工改分 · 轻松闭眼 ω: relieved metronome sway
            const p = t * 1.5;
            roll = 0.14 * Math.sin(p);
            yaw = 0.24 * Math.sin(p * 0.78);
            pitch = -0.08 + 0.08 * Math.cos(p * 1.1);
            y = 129 - 7 * Math.sin(p * 1.6);
            w = 186 + 4 * Math.sin(p * 1.6);
            blink = 1; // keep ω crisp
            light = t * 1.05;
            break;
        }
        case 7: {
            // 人工认同 · 满足闭眼 ω: warm rhythmic hop + cheerful wiggle
            const hop = Math.abs(Math.sin(t * 2.4));
            y = 132 - 10 * hop;
            roll = 0.12 * Math.sin(t * 2.4);
            yaw = 0.2 * Math.cos(t * 1.2);
            pitch = -0.1 + 0.09 * hop;
            w = 185 + 7 * hop;
            blink = 1; // keep ω crisp
            light = t * 1.25;
            break;
        }
        case 8: {
            // 硬约束驳回 · 生气: fierce indignant 3D "NO!" head-shake bursts + brow squint
            const burstCycle = ((t * 0.52) % 1 + 1) % 1;
            const shakeEnv = burstCycle < 0.44
                ? Math.sin((burstCycle / 0.44) * Math.PI)
                : 0;
            const shake = Math.sin(t * 18.0) * shakeEnv * 0.36;
            const squintEnv = burstCycle < 0.52 ? Math.sin((burstCycle / 0.52) * Math.PI) : 0;
            yaw = shake + 0.12 * Math.sin(t * 2.8);
            pitch = 0.13 + 0.07 * Math.sin(t * 5.0) * shakeEnv;
            roll = -0.09 * shake + 0.06 * Math.sin(t * 3.8);
            y = 129 - 5 * Math.abs(Math.sin(t * 3.4));
            w = 188 + 9 * (0.5 + 0.5 * Math.sin(t * 4.4));
            blink = 1 - 0.24 * squintEnv;
            light = t * 2.4;
            break;
        }
        case 9: {
            // 良好合规 · 乖巧注视: springy bob + polite double-nod
            const cycle = ((t * 0.48) % 1 + 1) % 1;
            const dNod = cycle < 0.42
                ? Math.sin((cycle / 0.42) * POSE_TAU * 1.5) *
                    Math.sin((cycle / 0.42) * Math.PI)
                : 0;
            y = 130 - 7 * Math.abs(Math.sin(t * 2.0));
            pitch = -0.06 + 0.16 * dNod;
            yaw = 0.22 * Math.sin(t * 1.25);
            roll = 0.07 * Math.sin(t * 1.6);
            w = 186 + 5 * Math.abs(Math.sin(t * 2.0));
            blink = periodicBlink(t / 3.4, false);
            light = t * 1.2;
            break;
        }
        case 10: {
            // 安全红线熔断 · 叉叉眼 ✕: emergency rock + heartbeat scale throb + neon rim sweep
            const p = t * 4.2;
            const beatCycle = ((t * 1.35) % 1 + 1) % 1;
            const beat = Math.exp(-Math.pow((beatCycle - 0.16) / 0.06, 2)) +
                0.65 * Math.exp(-Math.pow((beatCycle - 0.34) / 0.07, 2));
            roll = 0.18 * Math.sin(p);
            yaw = 0.27 * Math.sin(p * 0.85);
            pitch = 0.06 + 0.1 * Math.cos(p * 1.15);
            y = 129 - 6 * Math.abs(Math.sin(p * 0.7));
            w = 185 + 14 * Math.min(1, beat);
            blink = 1; // keep neon ✕ razor crisp
            light = t * 3.4;
            break;
        }
        case 11: {
            // 临界黄灯 · 呆萌注视: puzzled head-cock left, pause, tilt right
            const p = t * 1.15;
            const cock = Math.tanh(Math.sin(p) * 2.6);
            roll = 0.22 * cock;
            yaw = 0.16 * cock + 0.12 * Math.sin(p * 1.7);
            pitch = -0.05 + 0.08 * Math.cos(p * 2.0);
            y = 129 - 5 * Math.sin(p * 1.8);
            w = 187 + 4 * Math.abs(cock);
            blink = periodicBlink(t / 3.0, true);
            light = t * 1.1;
            break;
        }
        case 12: {
            // 静默巡航 · 悠闲闭眼: serene figure-8 drift
            const p = t * 0.95;
            x = 128 + 5 * Math.sin(p);
            y = 129 - 7 * Math.sin(p * 2);
            yaw = 0.22 * Math.sin(p);
            roll = 0.08 * Math.cos(p);
            pitch = -0.08 + 0.07 * Math.sin(p * 2);
            w = 185 + 3 * Math.cos(p * 1.5);
            blink = 1;
            light = t * 0.75;
            break;
        }
        case 13: {
            // 耗时偏慢 · 困困低眉: slow drowsy head-droop, then quick startle awake
            const cycle = ((t * 0.34) % 1 + 1) % 1;
            let droop = 0;
            if (cycle < 0.72) {
                const u = cycle / 0.72;
                droop = u * u * (3 - 2 * u);
            }
            else {
                const u = (cycle - 0.72) / 0.28;
                droop = Math.max(0, 1 - u * 2.4) + Math.sin(u * Math.PI * 2) * 0.18 * (1 - u);
            }
            pitch = -0.07 + 0.33 * droop;
            yaw = 0.12 * Math.sin(t * 0.8);
            roll = 0.1 * Math.sin(t * 0.9) * droop;
            y = 128 + 8 * droop;
            w = 186 - 3 * droop;
            blink = 1;
            light = t * 0.65;
            break;
        }
        case 14: {
            // 放松 · 高眉: proud chin-up glossy specular sweep
            const p = t * 1.1;
            pitch = -0.15 + 0.07 * Math.sin(p);
            yaw = 0.28 * Math.sin(p * 0.85);
            roll = 0.06 * Math.cos(p);
            y = 129 - 7 * Math.sin(p * 1.15);
            w = 187 + 4 * Math.sin(p);
            blink = 1;
            light = t * 1.4;
            break;
        }
        case 15: {
            // 完美通过 · 开心弯眼 ∩∩: celebratory 3D jelly dance!
            const hop = Math.abs(Math.sin(t * 3.1));
            y = 134 - 14 * hop;
            roll = 0.16 * Math.sin(t * 3.1);
            yaw = 0.3 * Math.sin(t * 1.55);
            pitch = -0.12 + 0.14 * hop;
            w = 184 + 13 * hop;
            blink = 1; // keep happy arcs crisp
            light = t * 2.1;
            break;
        }
        case 16: {
            // 微笑放行 · 微笑弯眼 ∩∩: upbeat joyful bounce & friendly sway
            const hop = Math.abs(Math.sin(t * 2.3));
            y = 132 - 9 * hop;
            roll = 0.1 * Math.sin(t * 2.3);
            yaw = 0.24 * Math.sin(t * 1.35);
            pitch = -0.09 + 0.1 * hop;
            w = 185 + 9 * hop;
            blink = 1; // keep smiling arcs crisp
            light = t * 1.55;
            break;
        }
    }
    return { x, y, w, pitch, yaw, roll, blink, light };
}
