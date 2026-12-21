"""Encode RGB24 player output and verify duration and decoded frame colors."""
from PIL import Image, ImageChops, ImageStat
import sys, math, json

project, target = sys.argv[1:]
with open(project) as file:
    doc = json.load(file)
w,h,fps = doc['width'], doc['height'], doc['fps']
count = math.ceil(doc['duration']*fps)
if fps > 100 or w*h*count > 40000000:
    raise ValueError('Use a smaller canvas, duration or frame rate for the reference GIF exporter')
frames = [Image.frombytes('RGB',(w,h),sys.stdin.buffer.read(w*h*3)) for _ in range(count)]
if sys.stdin.buffer.read(1):
    raise ValueError('Unexpected extra frame data')
ticks = [round(100*i/fps) for i in range(count+1)]
frames[0].save(target,save_all=True,append_images=frames[1:],loop=0,
               duration=[10*(b-a) for a,b in zip(ticks,ticks[1:])],optimize=False)
with Image.open(target) as result:
    k,elapsed,worst = 0,0,0
    for i in range(result.n_frames):
        result.seek(i)
        elapsed += result.info['duration']
        while k < count and ticks[k]*10 < elapsed:
            diff = ImageChops.difference(frames[k],result.convert('RGB'))
            worst = max(worst,max(ImageStat.Stat(diff).mean))
            k += 1
    if k!=count or elapsed!=ticks[-1]*10 or worst>5:
        raise ValueError((k,elapsed,worst))
    print(f'{k} source frames, {result.n_frames} GIF frames, {elapsed} ms, worst channel MAE {worst:.3f}/255')
