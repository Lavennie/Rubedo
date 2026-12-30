"""All picture work on the graphics card (OpenGL 3.3, through moderngl).

Textures are RGBA8, row 0 is the top of the picture, and uv (0,0) is the top left corner.
Each thread gets its own context (preview thread, export thread)."""
import sys
import threading
import weakref
from collections import OrderedDict

import moderngl
import numpy as np

_local = threading.local()

VERTEX = """#version 330
in vec2 in_pos;
out vec2 v_uv;
void main() { v_uv = in_pos * 0.5 + 0.5; gl_Position = vec4(in_pos, 0.0, 1.0); }
"""


class GPUError(RuntimeError):
    pass


def get():
    """The GPU of the calling thread."""
    gpu = getattr(_local, "gpu", None)
    if gpu is None:
        gpu = _local.gpu = GPU()
    return gpu


def release():
    gpu = getattr(_local, "gpu", None)
    if gpu is not None:
        gpu.close()
        _local.gpu = None


def _create_context():
    attempts = [{}] + ([{"backend": "egl"}] if sys.platform.startswith("linux") else [])
    errors = []
    for options in attempts:
        try:
            return moderngl.create_standalone_context(require=330, **options)
        except Exception as e:
            errors.append(str(e))
    raise GPUError("OpenGL 3.3 is not available. Update the graphics driver. (" + "; ".join(errors) + ")")


class Texture:
    """A pooled texture with its framebuffer."""

    def __init__(self, gpu, size):
        self.size = size
        self.tex = gpu.ctx.texture(size, 4)
        self.tex.repeat_x = self.tex.repeat_y = False
        self.fbo = gpu.ctx.framebuffer(color_attachments=[self.tex])

    def release(self):
        self.fbo.release()
        self.tex.release()


class GPU:
    def __init__(self):
        self.ctx = _create_context()
        self.name = self.ctx.info.get("GL_RENDERER", "?")
        self.quad = self.ctx.buffer(np.array([-1, -1, 1, -1, -1, 1, 1, 1], "f4").tobytes())
        self.programs = {}
        self.pool = {}                  # size -> free textures
        self.uploads = OrderedDict()    # key -> (source array ref, moderngl texture)
        self.busy = set()

    def close(self):
        self.ctx.release()

    # -- programs ---------------------------------------------------------------
    def program(self, source):
        entry = self.programs.get(source)
        if entry is None:
            try:
                prog = self.ctx.program(vertex_shader=VERTEX, fragment_shader=source)
            except Exception as e:
                text = str(e)
                entry = self.programs[source] = GPUError(text[text.find("error"):][:600] or text[:600])
                raise entry
            entry = self.programs[source] = (prog, self.ctx.vertex_array(prog, [(self.quad, "2f", "in_pos")]))
        if isinstance(entry, GPUError):
            raise entry
        return entry

    # -- textures ------------------------------------------------------------------
    def acquire(self, size):
        size = (max(1, int(size[0])), max(1, int(size[1])))
        free = self.pool.get(size)
        t = free.pop() if free else Texture(self, size)
        self.busy.add(t)
        return t

    def free(self, *textures):
        for t in textures:
            if t in self.busy:
                self.busy.discard(t)
                self.pool.setdefault(t.size, []).append(t)

    def end_frame(self):
        """Everything acquired goes back to the pool; old sizes are thrown away."""
        self.free(*list(self.busy))
        if len(self.pool) > 4:
            for size in list(self.pool)[:-4]:
                for t in self.pool.pop(size):
                    t.release()

    def upload(self, array, key=None, keep=None, mipmaps=False):
        """A texture with the contents of an array (HxW, HxWx3, HxWx4; uint8 or float32).

        With `keep` (the object the data came from) the texture is reused while that object lives."""
        if key is not None:
            hit = self.uploads.get(key)
            if hit and hit[0] is keep and keep is not None:
                self.uploads.move_to_end(key)
                return hit[1]
        if array.ndim == 2:
            array = array[..., None]
        h, w, n = array.shape
        dtype = "f4" if array.dtype == np.float32 else "f1"
        if n == 3:
            full = np.empty((h, w, 4), array.dtype)
            full[..., :3] = array
            full[..., 3] = 1.0 if dtype == "f4" else 255
            array, n = full, 4
        data = np.ascontiguousarray(array)
        hit = self.uploads.get(key) if key is not None else None
        if hit and hit[1].size == (w, h) and hit[1].components == n and hit[1].dtype == dtype:
            tex = hit[1]
            tex.write(data)
        else:
            if hit:
                hit[1].release()
            tex = self.ctx.texture((w, h), n, data, dtype=dtype, alignment=1)
            tex.repeat_x = tex.repeat_y = False
        if mipmaps:
            tex.build_mipmaps()
            tex.filter = (moderngl.LINEAR_MIPMAP_LINEAR, moderngl.LINEAR)
        if key is not None:
            self.uploads[key] = (keep, tex)
            self.uploads.move_to_end(key)
            while len(self.uploads) > 40:
                _, (_, old) = self.uploads.popitem(last=False)
                old.release()
        return tex

    def temporary(self, array):
        t = self.acquire((array.shape[1], array.shape[0]))
        if array.shape[2] == 3:
            full = np.empty((*array.shape[:2], 4), np.uint8)
            full[..., :3] = array
            full[..., 3] = 255
            array = full
        t.tex.write(np.ascontiguousarray(array))
        return t

    def filled(self, size, rgba):
        t = self.acquire(size)
        t.fbo.clear(*rgba)
        return t

    def read(self, texture, components=3):
        data = texture.fbo.read(components=components, alignment=1)
        w, h = texture.size
        return np.frombuffer(data, np.uint8).reshape(h, w, components).copy()

    # -- drawing ----------------------------------------------------------------------
    def draw(self, source, target, uniforms=None, textures=None, blend=False):
        """Runs a fragment shader over the target.

        uniforms: {name: value}; textures: {sampler name: Texture or moderngl texture}."""
        prog, vao = self.program(source)
        for unit, (name, tex) in enumerate((textures or {}).items()):
            member = prog.get(name, None)
            if member is not None:
                (tex.tex if isinstance(tex, Texture) else tex).use(unit)
                member.value = unit
        for name, value in (uniforms or {}).items():
            member = prog.get(name, None)
            if member is None:
                continue
            if isinstance(member.value, float):
                value = float(value)
            elif isinstance(member.value, int):
                value = int(value)
            member.value = value
        target.fbo.use()
        if blend:       # premultiplied "over"
            self.ctx.enable(moderngl.BLEND)
            self.ctx.blend_func = moderngl.ONE, moderngl.ONE_MINUS_SRC_ALPHA
        vao.render(moderngl.TRIANGLE_STRIP)
        if blend:
            self.ctx.disable(moderngl.BLEND)
        return target


MIX = """#version 330
uniform sampler2D u_base, u_effect, u_mask;
uniform float u_strength;
uniform int u_masked;
in vec2 v_uv; out vec4 f_color;
void main() {
    float m = u_strength * (u_masked == 1 ? texture(u_mask, v_uv).r : 1.0);
    f_color = vec4(mix(texture(u_base, v_uv).rgb, texture(u_effect, v_uv).rgb, m), 1.0);
}
"""

# one effect applied onto another: see Renderer.render_texture
ONTO = """#version 330
uniform sampler2D u_before, u_made, u_changed, u_plain;
uniform vec2 u_res;
uniform int u_how;
in vec2 v_uv; out vec4 f_color;
void main() {
    vec3 before = texture(u_before, v_uv).rgb, made = texture(u_made, v_uv).rgb, changed = texture(u_changed, v_uv).rgb;
    if (u_how == 0) {
        f_color = vec4(clamp(before + changed - texture(u_plain, v_uv).rgb, 0.0, 1.0), 1.0);
        return;
    }
    float cover = 0.0;                      // where the lower effect changed the picture, slightly widened
    for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
        vec2 at = v_uv + vec2(i, j) * 2.0 / u_res;
        vec3 d = abs(texture(u_made, at).rgb - texture(u_before, at).rgb);
        cover += smoothstep(0.02, 0.12, max(d.r, max(d.g, d.b)));
    }
    cover = clamp(cover / 8.0, 0.0, 1.0);
    if (u_how >= 3) {                       // the lower effect is hidden: u_plain is the picture so far
        f_color = vec4(mix(texture(u_plain, v_uv).rgb, changed, u_how == 3 ? cover : 1.0 - cover), 1.0);
        return;
    }
    f_color = vec4(mix(made, changed, u_how == 1 ? cover : 1.0 - cover), 1.0);
}
"""
