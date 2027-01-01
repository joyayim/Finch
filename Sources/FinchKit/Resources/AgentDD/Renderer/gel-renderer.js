// Mesh, shading and face contours from the original Agent plugin.
const U_RADIUS = 95.5;
const N_CONTOUR = 384;
const GRID_U = 128;
const GRID_V = 52;
const TAU = Math.PI * 2;
const VIRTUAL_SIZE = 256;
const VERTEX_SHADER = `#version 300 es
precision highp float;
layout(location=0) in vec3 pos;
layout(location=1) in vec3 nrm;
uniform mat3 rotation;
uniform vec2 center;
uniform vec2 viewport;
uniform float width;
out vec3 sn;
out vec3 lp;
out vec3 wr;
void main() {
  vec3 p = rotation * pos;
  sn = rotation * nrm;
  lp = pos;
  wr = p;
  float d = 1.0 - p.z * 0.135;
  vec2 clip = center * d + p.xy * width / viewport;
  gl_Position = vec4(clip, -p.z * 0.3, d);
}`;
const FRAGMENT_SHADER = `#version 300 es
precision highp float;
in vec3 sn;
in vec3 lp;
in vec3 wr;
uniform vec3 base;
uniform vec3 rim;
uniform vec3 deep;
uniform vec3 ink;
uniform sampler2D face;
uniform float blink;
uniform float faceOpacity;
uniform float seam;
uniform float lightPhase;
out vec4 color;
void main() {
  vec3 n = normalize(sn);
  vec3 v = normalize(vec3(-0.03, 0.04, 7.4) - wr);
  vec3 key = normalize(vec3(-0.52 + 0.11 * sin(lightPhase), 0.75, 0.88));
  vec3 side = normalize(vec3(0.82, 0.20, 0.60));
  float ndv = max(0.0, dot(n, v));
  float edge = 1.0 - ndv;
  float top = 0.5 + 0.5 * n.y;
  float keyN = max(0.0, dot(n, key));
  vec3 R = reflect(-v, n);
  float s1 = pow(max(0.0, dot(R, key)), 11.0);
  float s2 = pow(max(0.0, dot(R, key)), 56.0);
  float s3 = pow(max(0.0, dot(R, side)), 33.0);
  float strip = exp(-pow((R.x - 0.62) * 10.0, 2.0) - pow((R.y + 0.39) * 2.8, 2.0)) * smoothstep(0.1, 0.53, R.z);
  float bleed = pow(edge, 1.54) * (0.75 + 0.24 * top);
  vec3 gel = mix(deep, base, 0.63 + 0.32 * keyN);
  gel = mix(gel, rim, clamp(bleed * 0.92 + pow(edge, 4.0) * 0.29, 0.0, 1.0));
  gel = mix(gel, mix(rim, vec3(1.0, 0.98, 0.95), 0.74), s1 * 0.32 + s2 * 0.27 + s3 * 0.105 + strip * 0.08);
  gel = mix(gel, mix(rim, vec3(1.0), 0.40), pow(edge, 11.0) * 0.32);
  float front = smoothstep(0.12, 0.26, lp.z);
  vec2 uv = vec2(lp.x * 0.373 + 0.5, (-lp.y * 0.373 + 0.5 - seam) / max(0.045, blink) + seam);
  vec4 m = texture(face, clamp(uv, 0.0, 1.0));
  float a = m.a * faceOpacity * front * step(0.0, uv.y) * step(uv.y, 1.0);
  vec3 painted = mix(vec3(0.011, 0.014, 0.033), ink, m.r);
  painted *= 0.86 + 0.14 * keyN;
  painted = mix(painted, vec3(1.0, 0.97, 0.95), s2 * 0.145 + s1 * 0.055);
  color = vec4(mix(gel, painted, a), 1.0);
}`;
function cross2d(a, b) {
    return a[0] * b[1] - a[1] * b[0];
}
function buildSmoothBodyGeometry() {
    const rings = DD_GEL_DATA.body.map(([x, y]) => [
        x / U_RADIUS,
        -y / U_RADIUS,
    ]);
    const raw = new Float32Array(N_CONTOUR);
    for (let idx = 0; idx < N_CONTOUR; idx += 1) {
        const angle = (idx / N_CONTOUR) * TAU;
        const vx = Math.cos(angle);
        const vy = Math.sin(angle);
        const vVec = [vx, vy];
        let maxR = 0;
        for (let k = 0; k < rings.length; k += 1) {
            const p = rings[k];
            const q = rings[(k + 1) % rings.length];
            const e = [q[0] - p[0], q[1] - p[1]];
            const den = cross2d(vVec, e);
            if (Math.abs(den) < 1e-8)
                continue;
            const t = cross2d(p, e) / den;
            const u = cross2d(p, vVec) / den;
            if (t > maxR && u >= -1e-7 && u <= 1 + 1e-7) {
                maxR = t;
            }
        }
        raw[idx] = maxR;
    }
    const kernel = [];
    let kernelSum = 0;
    for (let j = 0; j < 17; j += 1) {
        const w = Math.exp(-0.5 * Math.pow((j - 8) / 3.1, 2));
        kernel.push(w);
        kernelSum += w;
    }
    const samples = new Float32Array(N_CONTOUR);
    for (let idx = 0; idx < N_CONTOUR; idx += 1) {
        let acc = 0;
        for (let j = 0; j < 17; j += 1) {
            acc += kernel[j] * raw[(idx + j - 8 + N_CONTOUR) % N_CONTOUR];
        }
        samples[idx] = acc / kernelSum;
    }
    const samplePoint = (a, p) => {
        const at = (((a / TAU) % 1) + 1) % 1 * N_CONTOUR;
        const j = Math.floor(at);
        const f = at - j;
        const r = samples[j % N_CONTOUR] +
            (samples[(j + 1) % N_CONTOUR] - samples[j % N_CONTOUR]) * f;
        const x = Math.cos(a);
        const y = Math.sin(a);
        const c = Math.cos(p);
        const q = Math.pow(Math.max(0, Math.sin(p)), 0.67);
        const core = Math.pow(Math.pow(Math.abs(x) / (x < 0 ? 0.88 : 0.98), 3.9) +
            Math.pow(Math.abs(y) / (y > 0 ? 0.82 : 1.07), 3.9), -1 / 3.9);
        const radial = q * (core + (r - core) * Math.pow(q, 4.9));
        return [x * radial, y * radial, Math.sign(c) * Math.pow(Math.abs(c), 0.83) * 0.85];
    };
    const verts = [];
    const indices = [];
    const d = 0.005;
    for (let j = 0; j <= GRID_V; j += 1) {
        for (let i = 0; i <= GRID_U; i += 1) {
            const a = (TAU * i) / GRID_U;
            const p = (Math.PI * j) / GRID_V;
            const P = samplePoint(a, p);
            const A = samplePoint(a + d, p);
            const B = samplePoint(a - d, p);
            const C = samplePoint(a, Math.min(Math.PI, p + d));
            const E = samplePoint(a, Math.max(0, p - d));
            const ax = A[0] - B[0];
            const ay = A[1] - B[1];
            const az = A[2] - B[2];
            const bx = C[0] - E[0];
            const by = C[1] - E[1];
            const bz = C[2] - E[2];
            let nx = by * az - bz * ay;
            let ny = bz * ax - bx * az;
            let nz = bx * ay - by * ax;
            if (j === 0 || j === GRID_V) {
                nx = 0;
                ny = 0;
                nz = j === 0 ? 1 : -1;
            }
            const len = Math.hypot(nx, ny, nz) || 1;
            verts.push(P[0], P[1], P[2], nx / len, ny / len, nz / len);
        }
    }
    for (let j = 0; j < GRID_V; j += 1) {
        for (let i = 0; i < GRID_U; i += 1) {
            const a = j * (GRID_U + 1) + i;
            const b = a + GRID_U + 1;
            indices.push(a, b, a + 1, a + 1, b, b + 1);
        }
    }
    return {
        v: new Float32Array(verts),
        i: new Uint32Array(indices),
    };
}
function drawContourPath(ctx, points) {
    if (points.length === 0)
        return;
    const tr = ([x, y]) => [
        256 + (x * 512 * 0.373) / U_RADIUS,
        256 + (y * 512 * 0.373) / U_RADIUS,
    ];
    const pp = points.map(tr);
    const n = pp.length;
    const last = pp[n - 1];
    const first = pp[0];
    ctx.beginPath();
    ctx.moveTo((last[0] + first[0]) / 2, (last[1] + first[1]) / 2);
    for (let i = 0; i < n; i += 1) {
        const a = pp[i];
        const b = pp[(i + 1) % n];
        ctx.quadraticCurveTo(a[0], a[1], (a[0] + b[0]) / 2, (a[1] + b[1]) / 2);
    }
    ctx.closePath();
    ctx.fill();
}
function makeRotationMatrix(pitch, yaw, roll) {
    const cp = Math.cos(pitch);
    const sp = Math.sin(pitch);
    const cy = Math.cos(yaw);
    const sy = Math.sin(yaw);
    const cr = Math.cos(roll);
    const sr = Math.sin(roll);
    return new Float32Array([
        cr * cy,
        sr * cy,
        -sy,
        cr * sy * sp - sr * cp,
        sr * sy * sp + cr * cp,
        cy * sp,
        cr * sy * cp + sr * sp,
        sr * sy * cp - cr * sp,
        cy * cp,
    ]);
}
function compileShader(gl, type, source) {
    const shader = gl.createShader(type);
    if (!shader) {
        throw new Error('Failed to create WebGL2 shader');
    }
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
        const info = gl.getShaderInfoLog(shader) ?? 'Shader compile error';
        gl.deleteShader(shader);
        throw new Error(info);
    }
    return shader;
}
class DDGelRenderer {
    constructor(canvas) {
        this.canvas = canvas;
        const gl = this.canvas.getContext('webgl2', {
            alpha: true,
            antialias: true,
            premultipliedAlpha: false,
            powerPreference: 'default',
        });
        if (!gl) {
            throw new Error('WebGL2 unavailable');
        }
        this.gl = gl;
        const vs = compileShader(gl, gl.VERTEX_SHADER, VERTEX_SHADER);
        const fs = compileShader(gl, gl.FRAGMENT_SHADER, FRAGMENT_SHADER);
        const program = gl.createProgram();
        if (!program) {
            throw new Error('Failed to create WebGL2 program');
        }
        gl.attachShader(program, vs);
        gl.attachShader(program, fs);
        gl.linkProgram(program);
        if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
            throw new Error(gl.getProgramInfoLog(program) ?? 'Program link error');
        }
        gl.deleteShader(vs);
        gl.deleteShader(fs);
        this.program = program;
        this.uniforms = {
            rotation: gl.getUniformLocation(program, 'rotation'),
            center: gl.getUniformLocation(program, 'center'),
            viewport: gl.getUniformLocation(program, 'viewport'),
            width: gl.getUniformLocation(program, 'width'),
            base: gl.getUniformLocation(program, 'base'),
            rim: gl.getUniformLocation(program, 'rim'),
            deep: gl.getUniformLocation(program, 'deep'),
            ink: gl.getUniformLocation(program, 'ink'),
            face: gl.getUniformLocation(program, 'face'),
            blink: gl.getUniformLocation(program, 'blink'),
            faceOpacity: gl.getUniformLocation(program, 'faceOpacity'),
            seam: gl.getUniformLocation(program, 'seam'),
            lightPhase: gl.getUniformLocation(program, 'lightPhase'),
        };
        const geo = buildSmoothBodyGeometry();
        this.indexCount = geo.i.length;
        const vao = gl.createVertexArray();
        if (!vao) {
            throw new Error('Failed to create VAO');
        }
        this.vao = vao;
        gl.bindVertexArray(vao);
        const vb = gl.createBuffer();
        gl.bindBuffer(gl.ARRAY_BUFFER, vb);
        gl.bufferData(gl.ARRAY_BUFFER, geo.v, gl.STATIC_DRAW);
        gl.enableVertexAttribArray(0);
        gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 24, 0);
        gl.enableVertexAttribArray(1);
        gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 24, 12);
        const ib = gl.createBuffer();
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ib);
        gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, geo.i, gl.STATIC_DRAW);
        this.faces = DD_GEL_DATA.expressions.map((expr) => {
            const c = document.createElement('canvas');
            c.width = 512;
            c.height = 512;
            const ctx = c.getContext('2d');
            if (ctx) {
                ctx.clearRect(0, 0, 512, 512);
                ctx.fillStyle = '#FFFFFF';
                for (const s of expr.eyes)
                    drawContourPath(ctx, s);
                ctx.fillStyle = '#000000';
                for (const s of expr.pupils)
                    drawContourPath(ctx, s);
            }
            const tex = gl.createTexture();
            if (!tex) {
                throw new Error('Failed to create expression texture');
            }
            gl.bindTexture(gl.TEXTURE_2D, tex);
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, c);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            gl.generateMipmap(gl.TEXTURE_2D);
            const allEyePts = expr.eyes.flat();
            const meanY = allEyePts.length > 0
                ? allEyePts.reduce((sum, pt) => sum + pt[1], 0) / allEyePts.length
                : 0;
            return {
                tex,
                ink: hexToRgbTuple(expr.ink),
                seam: 0.5 + (meanY * 0.373) / U_RADIUS,
            };
        });
        gl.enable(gl.DEPTH_TEST);
        gl.depthFunc(gl.LEQUAL);
        gl.enable(gl.CULL_FACE);
        gl.cullFace(gl.BACK);
    }
    render(pose) {
        const gl = this.gl;
        const u = this.uniforms;
        gl.viewport(0, 0, this.canvas.width, this.canvas.height);
        gl.clearColor(0, 0, 0, 0);
        gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
        gl.useProgram(this.program);
        gl.bindVertexArray(this.vao);
        gl.uniform2f(u.viewport, VIRTUAL_SIZE, VIRTUAL_SIZE);
        const face = this.faces[pose.expressionIndex];
        if (!face)
            return;
        gl.uniformMatrix3fv(u.rotation, false, makeRotationMatrix(pose.pitch, pose.yaw, pose.roll));
        gl.uniform2f(u.center, (pose.x * 2) / VIRTUAL_SIZE - 1, 1 - (pose.y * 2) / VIRTUAL_SIZE);
        gl.uniform1f(u.width, pose.w);
        gl.uniform3fv(u.base, pose.color[0]);
        gl.uniform3fv(u.rim, pose.color[1]);
        gl.uniform3fv(u.deep, pose.color[2]);
        gl.uniform3fv(u.ink, face.ink);
        gl.uniform1f(u.blink, pose.blink);
        gl.uniform1f(u.faceOpacity, pose.faceOpacity);
        gl.uniform1f(u.seam, face.seam);
        gl.uniform1f(u.lightPhase, pose.light);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, face.tex);
        gl.uniform1i(u.face, 0);
        gl.drawElements(gl.TRIANGLES, this.indexCount, gl.UNSIGNED_INT, 0);
    }
}
