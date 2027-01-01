'use strict';

(() => {
    const canvas = document.querySelector('canvas');
    const palette = DD_PALETTES.map(colors => colors.map(hexToRgbTuple));
    const mix = (a, b, t) => a + (b - a) * t;
    const ease = t => t * t * (3 - 2 * t);
    const alert = id => id === 8 || id === 10;
    const notify = ready => window.webkit?.messageHandlers.assistantFrame.postMessage(ready);

    let renderer, target, lastPose, from, transitionStart, duration;
    let frame = null;
    let lastDraw = -Infinity;
    let started = false;
    let firstFrame = true;
    let lostContext = false;

    function draw(now) {
        const motion = computeDDStatePose({ id: target, timeSec: now / 1000, phaseOffset: target * 0.31 });
        let pose = { ...motion, color: palette[target - 1], expressionIndex: target - 1, faceOpacity: 1 };
        if (from) {
            const progress = Math.max(0, Math.min(1, (now - transitionStart) / duration));
            const t = ease(progress);
            const pulse = Math.sin(Math.PI * progress) ** 2;
            for (const key of ['x', 'y', 'w', 'pitch', 'yaw', 'roll', 'blink', 'light']) {
                pose[key] = mix(from[key], pose[key], t);
            }
            pose.color = mixColorTriplet(from.color, pose.color, t);
            pose.y -= pulse * (target === 15 || target === 16 ? 12 : 5);
            pose.w += pulse * (alert(target) ? 8 : -4);
            pose.yaw += pulse * (alert(target) ? Math.sin(progress * Math.PI * 4) * 0.13 : 0.12);
            if (from.expressionIndex !== pose.expressionIndex) {
                // Change the original eye outlines during a blink, without stacking two faces.
                pose.expressionIndex = progress < 0.5 ? from.expressionIndex : target - 1;
                pose.blink *= 1 - 0.82 * pulse;
                const reveal = ease(Math.min(1, Math.abs(progress - 0.5) / 0.24));
                pose.faceOpacity = progress < 0.5 ? mix(from.faceOpacity, 0, 1 - reveal) : reveal;
            } else {
                pose.faceOpacity = mix(from.faceOpacity, 1, t);
            }
            if (progress === 1) from = null;
        }
        renderer.render(pose);
        lastPose = pose;
        if (firstFrame) {
            firstFrame = false;
            notify(true);
        }
    }

    function schedule() {
        if (frame === null && renderer && !document.hidden && !lostContext) {
            frame = requestAnimationFrame(tick);
        }
    }

    function tick(now) {
        frame = null;
        // rAF runs at the screen refresh rate; keep this small avatar at about 30 fps.
        if (now - lastDraw >= 31) {
            draw(now);
            lastDraw = now;
        }
        schedule();
    }

    function resize() {
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const pixels = Math.max(32, Math.round(Math.min(innerWidth, innerHeight) * dpr));
        if (canvas.width !== pixels || canvas.height !== pixels) {
            canvas.width = canvas.height = pixels;
            lastDraw = -Infinity;
        }
        schedule();
    }

    function prepareRenderer() {
        try {
            renderer = new DDGelRenderer(canvas);
            firstFrame = true;
            resize();
        } catch {
            renderer = null;
            notify(false);
        }
    }

    window.setFinchAssistantExpression = id => {
        if (!Number.isInteger(id) || !palette[id - 1] || id === target) return;
        target = id;
        from = lastPose;
        transitionStart = performance.now();
        duration = alert(id) ? 360 : 500;
        if (!started) {
            started = true;
            prepareRenderer();
        }
    };

    window.addEventListener('resize', resize);
    document.addEventListener('visibilitychange', () => {
        if (document.hidden && frame !== null) {
            cancelAnimationFrame(frame);
            frame = null;
        } else {
            schedule();
        }
    });
    canvas.addEventListener('webglcontextlost', event => {
        event.preventDefault();
        lostContext = true;
        if (frame !== null) cancelAnimationFrame(frame);
        frame = null;
        notify(false);
    });
    canvas.addEventListener('webglcontextrestored', () => {
        lostContext = false;
        prepareRenderer();
    });
})();
