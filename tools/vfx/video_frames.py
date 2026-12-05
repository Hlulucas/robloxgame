# usage: blender -b --factory-startup --python frames.py -- video.mp4 outdir first last step cols
import bpy, sys, os, numpy
a = sys.argv[sys.argv.index("--") + 1:]
video, out, first, last, step, cols = a[0], a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5])
os.makedirs(out, exist_ok=True)
sc = bpy.context.scene
sc.sequence_editor_create()
seqs = sc.sequence_editor.strips if hasattr(sc.sequence_editor, "strips") else sc.sequence_editor.sequences
strip = seqs.new_movie("v", video, 1, 1)
W, H = strip.elements[0].orig_width, strip.elements[0].orig_height
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 25
sc.render.image_settings.file_format = "PNG"
sc.render.use_sequencer = True
tiles = []
for f in range(first, last + 1, step):
    sc.frame_set(f)
    path = os.path.join(out, "f%03d.png" % f)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    tiles.append(path)
tw, th = W // 4, H // 4
rows = (len(tiles) + cols - 1) // cols
sheet = numpy.zeros((rows * th, cols * tw, 4), dtype=numpy.float32)
for i, p in enumerate(tiles):
    img = bpy.data.images.load(p)
    px = numpy.array(img.pixels[:], dtype=numpy.float32).reshape(img.size[1], img.size[0], 4)[:th, :tw]
    r, c = rows - 1 - i // cols, i % cols
    sheet[r * th:r * th + px.shape[0], c * tw:c * tw + px.shape[1]] = px
o = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
o.pixels[:] = sheet.ravel()
o.filepath_raw = os.path.join(out, "sheet.png"); o.file_format = "PNG"; o.save()
print("SHEET", len(tiles), cols * tw, rows * th)
