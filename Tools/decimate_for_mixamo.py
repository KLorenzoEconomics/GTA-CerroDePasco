#!/usr/bin/env python3
"""Reduce un personaje pesado de Meshy para que Mixamo lo acepte.

Lee el FBX original (una malla con textura 4096), la decima con
decimacion cuadratica que conserva las UV (pymeshlab) hasta ~40 000 triangulos,
baja la textura a 2048x2048 y escribe en una carpeta nueva:

    <salida>/<nombre>_mixamo.fbx          FBX con la textura incrustada
    <salida>/<nombre>_mixamo.obj/.mtl     respaldo (Mixamo tambien acepta OBJ)
    <salida>/<nombre>_mixamo.png          textura 2048x2048
    <salida>/reporte.txt                  triangulos, pesos, error y UV
    <salida>/comparacion_*.png            original | reducido (vistas de verificacion)

No toca el original. Necesita Python 3.13 con: pymeshlab, bpy, numpy, pillow.
Entorno ya preparado en Tools/out/venv_mesh:

    Tools/out/venv_mesh/Scripts/python.exe Tools/decimate_for_mixamo.py ^
        "C:/ruta/Meshy_xxx_texture.fbx" --name lucia

bpy y pymeshlab no conviven bien en un mismo proceso, asi que cada etapa de
bpy corre en un subproceso de este mismo archivo (--stage ...).
"""
import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT / "Tools" / "out" / "lucia_mixamo"


# ---------------------------------------------------------------- bpy ----

def _bpy_clean():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return bpy


def _bpy_import_fbx(bpy, path):
    bpy.ops.import_scene.fbx(filepath=str(path))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        raise SystemExit("el FBX no trae mallas")
    # Une todo en una malla y hornea la transformacion (escala cm -> m, ejes).
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def _bpy_set_material(bpy, obj, texture):
    mat = bpy.data.materials.new("Lucia")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(texture))
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def stage_to_obj(args):
    bpy = _bpy_clean()
    obj = _bpy_import_fbx(bpy, args.src)
    bpy.ops.wm.obj_export(
        filepath=str(args.dst), export_materials=False, export_normals=False,
        forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=False)
    d = obj.dimensions
    print(f"DIMS {d.x:.4f} {d.y:.4f} {d.z:.4f}")


def stage_to_fbx(args):
    bpy = _bpy_clean()
    bpy.ops.wm.obj_import(filepath=str(args.src), forward_axis="NEGATIVE_Z", up_axis="Y")
    obj = bpy.context.selected_objects[0]
    obj.name = args.name
    obj.data.name = args.name
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_smooth()
    _bpy_set_material(bpy, obj, args.texture)
    out = Path(args.dst)
    bpy.ops.export_scene.fbx(
        filepath=str(out.with_suffix(".fbx")), use_selection=True,
        path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y",
        mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False)
    bpy.ops.wm.obj_export(
        filepath=str(out.with_suffix(".obj")), export_selected_objects=True,
        export_materials=True, path_mode="COPY", forward_axis="NEGATIVE_Z", up_axis="Y")


def stage_stats(args):
    """Importa un FBX y escribe: triangulos, vertices, UV y tamanos."""
    bpy = _bpy_clean()
    obj = _bpy_import_fbx(bpy, args.src)
    me = obj.data
    me.calc_loop_triangles()
    print(f"STATS tris={len(me.loop_triangles)} verts={len(me.vertices)} "
          f"uv={len(me.uv_layers)} mats={len(me.materials)} "
          f"dims={obj.dimensions.x:.3f},{obj.dimensions.y:.3f},{obj.dimensions.z:.3f}")


def stage_render(args):
    """Vistas del modelo (Workbench, color de textura) para comparar a ojo."""
    import math
    bpy = _bpy_clean()
    obj = _bpy_import_fbx(bpy, args.src)
    if args.texture and not obj.data.materials:
        _bpy_set_material(bpy, obj, args.texture)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "FLAT"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = args.res
    sc.render.film_transparent = False
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.5, 0.5, 0.5)
    # Caja del modelo (Blender: Z arriba tras la importacion de FBX con Y arriba).
    import mathutils
    pts = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
    lo = mathutils.Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = mathutils.Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    cam_data = bpy.data.cameras.new("c")
    cam_data.type = "ORTHO"
    cam_data.clip_start = 1e-5  # el FBX de Meshy mide ~1.7 cm en unidades de Blender
    cam_data.clip_end = 10.0
    cam = bpy.data.objects.new("c", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    height = hi.z - lo.z
    # (nombre, centro, escala ortografica, azimut)
    views = [("frente", ctr, height * 1.15, 0), ("espalda", ctr, height * 1.15, 180)]
    # Manos: puntas laterales de la caja (T-pose) a la altura de los hombros.
    wing = max(hi.x - lo.x, hi.y - lo.y)
    side_axis = "x" if (hi.x - lo.x) >= (hi.y - lo.y) else "y"
    for sign, nm in ((1, "mano_izq"), (-1, "mano_der")):
        c = ctr.copy()
        if side_axis == "x":
            c.x = ctr.x + sign * wing * 0.45
        else:
            c.y = ctr.y + sign * wing * 0.45
        c.z = lo.z + height * 0.78
        views.append((nm, c, height * 0.22, 0))
    # Cara.
    c = ctr.copy()
    c.z = lo.z + height * 0.9
    views.append(("cara", c, height * 0.2, 0))
    out = Path(args.dst)
    out.mkdir(parents=True, exist_ok=True)
    # La camara mira a lo largo de -Y (frente = -Y en Blender para Y-up exportado -Z).
    for name, c, scale, az in views:
        cam_data.ortho_scale = scale
        r = max(hi.x - lo.x, hi.y - lo.y, height) * 2
        a = math.radians(az)
        cam.location = (c.x + math.sin(a) * r, c.y - math.cos(a) * r, c.z)
        direction = c - mathutils.Vector(cam.location)
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)


# ------------------------------------------------------------ pymeshlab ----

def decimate(src_obj, dst_obj, target_tris, texture_name):
    import pymeshlab
    ms = pymeshlab.MeshSet()
    ms.load_new_mesh(str(src_obj))
    m = ms.current_mesh()
    print(f"original: {m.face_number()} caras, {m.vertex_number()} vertices, "
          f"wedge UV: {m.has_wedge_tex_coord()}")
    ms.meshing_remove_duplicate_vertices()
    ms.meshing_remove_unreferenced_vertices()
    ms.meshing_decimation_quadric_edge_collapse_with_texture(
        targetfacenum=target_tris, targetperc=0.0, qualitythr=0.5,
        extratcoordw=1.0, preserveboundary=True, boundaryweight=1.0,
        optimalplacement=True, preservenormal=True)
    # Despues del colapso pueden quedar caras degeneradas / huerfanas.
    ms.meshing_remove_duplicate_faces()
    ms.meshing_remove_unreferenced_vertices()
    m = ms.current_mesh()
    print(f"reducida: {m.face_number()} caras, {m.vertex_number()} vertices")
    ms.save_current_mesh(str(dst_obj), save_vertex_normal=False, save_vertex_color=False,
                         save_wedge_texcoord=True, save_wedge_normal=False)
    return m.face_number()


def hausdorff(orig_obj, new_obj):
    """Error geometrico en % de la diagonal de la caja del modelo."""
    import pymeshlab
    ms = pymeshlab.MeshSet()
    ms.load_new_mesh(str(orig_obj))
    ms.load_new_mesh(str(new_obj))
    r = ms.get_hausdorff_distance(sampledmesh=1, targetmesh=0, samplenum=300000)
    r2 = ms.get_hausdorff_distance(sampledmesh=0, targetmesh=1, samplenum=300000)
    r["max"] = max(r["max"], r2["max"])
    r["mean"] = max(r["mean"], r2["mean"])
    r["RMS"] = max(r["RMS"], r2["RMS"])
    return r, ms.mesh(0).bounding_box().diagonal()


def uv_seam_edges(obj_path):
    """Costuras UV (aristas cuyo UV no coincide entre sus dos caras), su largo
    total en 3D y las aristas abiertas. Se lee directo del OBJ."""
    import numpy as np
    pos, uvs, faces = [], [], []
    with open(obj_path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            if line.startswith("v "):
                pos.append(line.split()[1:4])
            elif line.startswith("vt "):
                uvs.append(line.split()[1:3])
            elif line.startswith("f "):
                faces.append([tuple(int(i) if i else 0 for i in t.split("/")[:2]) for t in line.split()[1:]])
    pos = np.array(pos, dtype=np.float64)
    uvs = np.array(uvs, dtype=np.float64)
    edges = {}
    for fc in faces:
        for i in range(len(fc)):
            (v0, t0), (v1, t1) = fc[i], fc[(i + 1) % len(fc)]
            key = (v0, v1) if v0 < v1 else (v1, v0)
            val = (t0, t1) if v0 < v1 else (t1, t0)
            edges.setdefault(key, []).append(val)
    seams = 0
    seam_len = 0.0
    open_edges = []
    for key, vals in edges.items():
        if len(vals) == 1:
            open_edges.append(key)
        elif len(vals) >= 2:
            a, b = vals[0], vals[1]
            if a != b and not (np.allclose(uvs[a[0] - 1], uvs[b[0] - 1], atol=1e-6)
                               and np.allclose(uvs[a[1] - 1], uvs[b[1] - 1], atol=1e-6)):
                seams += 1
                seam_len += float(np.linalg.norm(pos[key[0] - 1] - pos[key[1] - 1]))
    return {"aristas": len(edges), "costuras_uv": seams, "largo_costuras": seam_len,
            "bordes_abiertos": len(open_edges), "caras": len(faces), "uv": len(uvs),
            "vertices": len(pos), "_abiertas": open_edges, "_pos": pos}


# ----------------------------------------------------------------- main ----

def run_stage(stage, **kw):
    cmd = [sys.executable, str(Path(__file__).resolve()), "--stage", stage]
    for k, v in kw.items():
        cmd += [f"--{k}", str(v)]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"fallo la etapa {stage}:\n{r.stdout[-1500:]}\n{r.stderr[-1500:]}")
    return r.stdout


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source", nargs="?", help="FBX original de Meshy (la textura .png va al lado)")
    ap.add_argument("--texture", help="PNG de color si no es <fbx>.png")
    ap.add_argument("--out", default=str(DEFAULT_OUT))
    ap.add_argument("--name", default="lucia")
    ap.add_argument("--tris", type=int, default=40000, help="triangulos objetivo")
    ap.add_argument("--tex-size", type=int, default=2048)
    ap.add_argument("--no-render", action="store_true", help="omite las vistas de comparacion")
    # uso interno
    ap.add_argument("--stage")
    ap.add_argument("--src")
    ap.add_argument("--dst")
    ap.add_argument("--res", type=int, default=900)
    args = ap.parse_args()

    if args.stage:
        {"to_obj": stage_to_obj, "to_fbx": stage_to_fbx, "stats": stage_stats,
         "render": stage_render}[args.stage](args)
        return

    if not args.source:
        ap.error("falta el FBX original")
    from PIL import Image
    src = Path(args.source)
    tex = Path(args.texture) if args.texture else src.with_suffix(".png")
    if not src.is_file() or not tex.is_file():
        raise SystemExit(f"no encuentro {src} o {tex}")
    out = Path(args.out)
    if out.resolve() == src.parent.resolve():
        raise SystemExit("la carpeta de salida no puede ser la del original")
    work = out / "_trabajo"
    work.mkdir(parents=True, exist_ok=True)
    name = f"{args.name}_mixamo"
    log = []

    def say(s):
        print(s)
        log.append(s)

    say(f"original: {src.name}  ({src.stat().st_size / 1e6:.1f} MB) + {tex.name} ({tex.stat().st_size / 1e6:.1f} MB)")
    say("1/5 leyendo el FBX y pasandolo a OBJ ...")
    o = run_stage("to_obj", src=src, dst=work / "original.obj")
    say("    " + o.strip().splitlines()[-1])

    say(f"2/5 decimando a ~{args.tris} triangulos con las UV ...")
    new_obj = work / "decimada.obj"
    faces = decimate(work / "original.obj", new_obj, args.tris, tex.name)

    say(f"3/5 textura {args.tex_size}x{args.tex_size} ...")
    img = Image.open(tex).convert("RGB")
    say(f"    original {img.size[0]}x{img.size[1]}")
    img.resize((args.tex_size, args.tex_size), Image.LANCZOS).save(out / f"{name}.png", optimize=True)

    say("4/5 escribiendo FBX y OBJ+MTL+PNG ...")
    run_stage("to_fbx", src=new_obj, dst=out / name, texture=out / f"{name}.png", name=args.name)

    say("5/5 verificando ...")
    res = {}
    for label, path in (("original", src), ("FBX reducido", out / f"{name}.fbx")):
        s = run_stage("stats", src=path).strip().splitlines()[-1]
        res[label] = s
        say(f"    {label}: {s}")
    for ext in (".fbx", ".obj", ".mtl", ".png"):
        p = out / f"{name}{ext}"
        say(f"    {p.name}: {p.stat().st_size / 1e6:.2f} MB")
    total = sum(p.stat().st_size for p in out.iterdir() if p.is_file() and p.suffix in {".fbx", ".obj", ".mtl", ".png"})
    say(f"    TOTAL {total / 1e6:.1f} MB (limite de Mixamo: 50 MB por archivo)")

    r, diag = hausdorff(work / "original.obj", out / f"{name}.obj")
    say(f"    error geometrico: medio {r['mean']:.5f}, RMS {r['RMS']:.5f}, maximo {r['max']:.5f} "
        f"({100 * r['mean'] / diag:.3f} % / {100 * r['max'] / diag:.3f} % de la diagonal)")
    a = uv_seam_edges(work / "original.obj")
    b = uv_seam_edges(out / f"{name}.obj")
    for label, x in (("original", a), ("reducida", b)):
        say(f"    UV {label}: {x['costuras_uv']} aristas con costura, largo total {x['largo_costuras']:.6f}, "
            f"{x['uv']} coordenadas UV, {x['bordes_abiertos']} aristas abiertas")
    say(f"    largo de costuras UV: {100 * b['largo_costuras'] / a['largo_costuras']:.1f} % del original "
        f"(~100 % = mismas costuras, sin costuras nuevas)")
    for k in b["_abiertas"]:
        p0, p1 = b["_pos"][k[0] - 1], b["_pos"][k[1] - 1]
        say(f"    arista abierta en {p0.round(5).tolist()} - {p1.round(5).tolist()}")

    if not args.no_render:
        for label, path, t in (("orig", src, None), ("nuevo", out / f"{name}.fbx", None)):
            run_stage("render", src=path, dst=work / f"vista_{label}", res=args.res)
        names = ["frente", "espalda", "mano_izq", "mano_der", "cara"]
        for n in names:
            try:
                a_ = Image.open(work / "vista_orig" / f"{n}.png").convert("RGB")
                b_ = Image.open(work / "vista_nuevo" / f"{n}.png").convert("RGB")
            except FileNotFoundError:
                continue
            sheet = Image.new("RGB", (a_.width * 2, a_.height))
            sheet.paste(a_, (0, 0))
            sheet.paste(b_, (a_.width, 0))
            sheet.save(out / f"comparacion_{n}.png")
        say("    vistas: comparacion_*.png (izquierda original, derecha reducida)")

    (out / "reporte.txt").write_text("\n".join(log) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
