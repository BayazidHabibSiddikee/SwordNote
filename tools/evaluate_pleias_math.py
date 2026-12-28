"""Compare pinned Pleias line-math ONNX on original synthetic ink.
Run after obtaining the model's official runtime.py, math1d.py and ONNX
math files at the revision documented in PLEIAS_OCR_EVALUATION.md.
No network, user ink, or automatic model replacement.
"""
import argparse
import importlib.util
import json
import pathlib
import sys
import time
import types

import numpy as np
from PIL import Image, ImageDraw

def module(root, name):
    path = root / 'pleias_ocr' / (name + '.py')
    spec = importlib.util.spec_from_file_location('pleias_ocr.' + name, path)
    loaded = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = loaded
    spec.loader.exec_module(loaded)
    return loaded

def raster(ink):
    points = [p for stroke in ink for p in stroke]
    x0, y0 = map(min, zip(*points))
    x1, y1 = map(max, zip(*points))
    scale = 5
    pad = 8
    image = Image.new('L', (round((x1-x0)*scale)+2*pad+1,
                             round((y1-y0)*scale)+2*pad+1), 255)
    draw = ImageDraw.Draw(image)
    for stroke in ink:
        coords = [(round((x-x0)*scale)+pad, round((y-y0)*scale)+pad)
                  for x,y in stroke]
        if len(coords) == 1:
            x,y = coords[0]
            draw.ellipse((x-2,y-2,x+2,y+2),fill=0)
        else:
            draw.line(coords, fill=0, width=6, joint='curve')
    return np.asarray(image)

def normalize(text):
    # Only formatting neutral to mathematical meaning. Retain case, digits,
    # operators and exponent structure.
    return ''.join(text.replace('$', '').split())

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('model_dir', type=pathlib.Path)
    parser.add_argument('fixtures', type=pathlib.Path)
    parser.add_argument('--pipeline', action='store_true', help='Also exercise automatic full-bundle routing')
    args = parser.parse_args()
    package = types.ModuleType('pleias_ocr')
    package.__path__ = [str(args.model_dir / 'pleias_ocr')]
    sys.modules['pleias_ocr'] = package
    runtime = module(args.model_dir, 'runtime')
    math = module(args.model_dir, 'math1d')
    path = args.model_dir / 'onnx'
    config = json.loads((path/'math1d_v2_config.json').read_text())
    reader = math.Math1DReader(
        runtime.OrtSession(path/'math1d_v2_enc.onnx', threads=4),
        runtime.OrtSession(path/'math1d_v2_dec_step_kv.onnx', threads=4),
        path/'math1d_v2_vocab.json', config, None, None, {})
    pipeline = None
    if args.pipeline:
        engine = module(args.model_dir, 'engine')
        pipeline = engine.PleiasOCR(path, threads=4)
    cases = json.loads(args.fixtures.read_text())
    for case in cases:
        image = raster(case.pop('ink'))
        crop = math.prep_h(image, H=96)
        start = time.perf_counter()
        [(text, score)] = reader.read_crops([crop])
        case.update(pleias=text, pleias_token_mean=score,
                    pleias_exact=normalize(text)==case['expected'],
                    latency_ms=round((time.perf_counter()-start)*1000,2))
        if pipeline is not None:
            # Render a single selected ink strip with no forced math or handwriting mode.
            result = pipeline.predict_image(image)
            draft = result["markdown"].strip()
            case.update(pipeline=draft,
                        pipeline_exact=normalize(draft) == case['expected'],
                        pipeline_latency_ms=result["latency_s"] * 1000)
    summary = { 'cases': len(cases),
       'baseline_exact': sum(c['baseline']==c['expected'] for c in cases),
       'baseline_retained': sum(c['expected'] in [c['baseline'], *c['baseline_alternatives']] for c in cases),
       'baseline_declined': sum(c['baseline_declined'] for c in cases),
       'pleias_exact': sum(c['pleias_exact'] for c in cases),
       'median_latency_ms': float(np.median([c['latency_ms'] for c in cases])),
       'details': cases}
    if pipeline is not None:
        summary['pipeline_exact'] = sum(c['pipeline_exact'] for c in cases)
        summary['pipeline_median_latency_ms'] = float(np.median(
            [c['pipeline_latency_ms'] for c in cases]))
    print(json.dumps(summary, indent=2))

if __name__ == '__main__':
    main()
