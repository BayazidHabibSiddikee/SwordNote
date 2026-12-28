"""Evaluate the full local OCR pipeline on *composed* held-out handwriting.

Individual glyph images come from pinned FEMNIST writers excluded from our
training. Each equation is assembled from one writer's glyphs, with artificial
operators. These are not naturally handwritten equations or phone measurements.
Only aggregate results are exported, never glyphs, writer IDs, or notebook ink.
"""
import argparse
import io
import json
import pathlib
import random
import sys
import types
from collections import defaultdict

import numpy as np
import pyarrow.parquet as pq
from PIL import Image, ImageDraw, ImageOps

from evaluate_pleias_math import module, normalize
from train_math_symbol_model_v2 import digest, FEMNIST_SHA256, LATIN_LABELS, writer_split

CASES = ['F=mg', 'V=IR', 'p=mv', 'x=2+3', 'y=3x+2', 'a=F/m']
PER_CASE = 12

def crop_glyph(encoded):
    image = Image.open(io.BytesIO(encoded)).convert('L')
    bounds = ImageOps.invert(image).point(lambda a: 255 if a >= 80 else 0).getbbox()
    if bounds is None:
        raise ValueError('Empty glyph')
    return image.crop(bounds)

def compose(expression, glyphs):
    baseline = 70
    tiles = []
    for ch in expression:
        if ch.isalnum():
            g = glyphs[ch]
            height = 49 if ch.isupper() or ch.isdigit() or ch in 'bdfhklt' else 39
            g = g.resize((max(1,round(g.width * height/g.height)), height),
                         Image.Resampling.LANCZOS)
            offset = baseline-height+(10 if ch in 'gjpqy' else 0)
        else:
            g = Image.new('L', (36, 34), 255)
            draw = ImageDraw.Draw(g)
            if ch == '=':
                draw.line((3,10,33,10), fill=0, width=4)
                draw.line((3,23,33,23), fill=0, width=4)
            elif ch == '+':
                draw.line((3,17,33,17), fill=0, width=4)
                draw.line((18,3,18,31), fill=0, width=4)
            elif ch == '/':
                draw.line((5,30,31,3), fill=0, width=4)
            offset = baseline-39
        tiles.append((g,offset))
    image = Image.new('L',(20+sum(g.width+8 for g,_ in tiles), 92),255)
    left=10
    for g,y in tiles:
        image.paste(g,(left,y))
        left+=g.width+8
    return np.asarray(image)

def main():
    p=argparse.ArgumentParser()
    p.add_argument('model_dir',type=pathlib.Path)
    p.add_argument('femnist',type=pathlib.Path)
    args=p.parse_args()
    if digest(args.femnist)!=FEMNIST_SHA256:
        raise ValueError('FEMNIST checksum mismatch')
    parquet=pq.ParquetFile(args.femnist)
    data=parquet.read(columns=['writer_id','character'])
    writers=data.column('writer_id').to_pylist()
    labels=data.column('character').to_numpy()
    wanted=set(''.join(CASES)) & set(LATIN_LABELS)
    pools=defaultdict(lambda: defaultdict(list))
    for i,(writer,label) in enumerate(zip(writers,labels)):
        ch=LATIN_LABELS[label]
        if ch in wanted and writer_split(writer)==2:
            pools[writer][ch].append(i)
    rng=random.Random(17200)
    cases=[]
    owners=set()
    for expression in CASES:
        letters=set(expression)&wanted
        eligible=sorted(w for w,pool in pools.items() if letters<=pool.keys() and w not in owners)
        for writer in rng.sample(eligible,PER_CASE):
            owners.add(writer)
            chosen={ch:rng.choice(pools[writer][ch]) for ch in sorted(letters)}
            cases.append((expression,chosen))
    wanted_ids=sorted({i for _,mapping in cases for i in mapping.values()})
    images={}
    pos=0
    for batch in parquet.iter_batches(batch_size=8192,columns=['image']):
        lo=np.searchsorted(wanted_ids,pos)
        hi=np.searchsorted(wanted_ids,pos+batch.num_rows)
        for idx,img in zip(wanted_ids[lo:hi],batch.column(0).take(
                np.array(wanted_ids[lo:hi],dtype=np.int64)-pos).to_pylist()):
            images[idx]=crop_glyph(img['bytes'])
        pos+=batch.num_rows
    package=types.ModuleType('pleias_ocr')
    package.__path__=[str(args.model_dir/'pleias_ocr')]
    sys.modules['pleias_ocr']=package
    engine=module(args.model_dir,'engine')
    pipeline=engine.PleiasOCR(args.model_dir/'onnx',threads=4)
    totals={expr:{'cases':0,'auto_exact':0,'forced_handwriting_exact':0} for expr in CASES}
    latency=[]
    for expr,mapping in cases:
        image=compose(expr,{ch:images[i] for ch,i in mapping.items()})
        auto=pipeline.predict_image(image)
        handwriting=pipeline.predict_image(image,handwriting=True,single_line=True,script='base')
        entry=totals[expr]
        entry['cases']+=1
        entry['auto_exact']+=normalize(auto['markdown'])==expr
        entry['forced_handwriting_exact']+=normalize(handwriting['markdown'])==expr
        latency.append(auto['latency_s']*1000)
    print(json.dumps({'unique_heldout_writers':len(owners),'cases':len(cases),
        'auto_exact':sum(x['auto_exact'] for x in totals.values()),
        'forced_handwriting_exact':sum(x['forced_handwriting_exact'] for x in totals.values()),
        'auto_median_ms':float(np.median(latency)),
        'by_expression':totals},indent=2))
if __name__=='__main__':
    main()
