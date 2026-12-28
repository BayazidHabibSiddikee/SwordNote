#!/usr/bin/env python3
"""CPU-only robust glyph candidate. Same pinned writer/file splits as v2.

Augments training images only, picks a checkpoint on validation, evaluates
quantized exports against the exact v2 weights on the fixed untouched test
partitions. Never writes into app source unless an explicit output path is used.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import pathlib
import re

import numpy as np
from scipy.ndimage import map_coordinates, maximum_filter, minimum_filter
from sklearn.neural_network import MLPClassifier

import train_math_symbol_model_v2 as v2
from train_math_symbol_model import LABELS as OLD_LABELS, load as load_bhmsds, quantize

HIDDEN = 192
EPOCHS = 24
SEED = 16819
V2_SHA256 = "0246d66d09432ee5c67719d76aee7fcdd4133b303f6482fcc259257b9eeeb9b6"


def previous_model(path):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != V2_SHA256:
        raise ValueError("Unexpected v2 weights")
    text = raw.decode()
    def array(name):
        return np.array([float(a) for a in re.search(
            rf"const {name}\s*=\s*<double>\[(.*?)\];", text, re.S)[1].split(",")
            if a.strip()], dtype=np.float32)
    def packed(name, shape, scale):
        code = re.search(rf"const {name}\s*=\s*(.*?);", text, re.S)[1]
        data = np.frombuffer(base64.b64decode("".join(re.findall(r"'([^']+)'", code))),
                             dtype=np.int8).reshape(shape).astype(np.float32)
        return data * float(re.search(rf"const {scale}\s*=\s*(.*?);", text)[1])
    w1 = packed("mathSymbolLayer1Weights", (256, 96), "mathSymbolLayer1Scale")
    w2 = packed("mathSymbolLayer2Weights", (96, 66), "mathSymbolLayer2Scale")
    b1, b2 = array("mathSymbolLayer1Bias"), array("mathSymbolLayer2Bias")
    return lambda x: np.maximum(0, x @ w1 + b1) @ w2 + b2


def augment(x, rng):
    """Moderate affine, centering, and line-thickness changes on training only."""
    result = x.copy()
    indices = rng.choice(len(x), int(len(x) * .45), replace=False)
    yy, xx = np.mgrid[:16, :16].astype(np.float32)
    xx -= 7.5; yy -= 7.5
    for i in range(0, len(indices), 1024):
        take = indices[i:i + 1024]
        img = x[take].reshape(-1, 16, 16)
        shape = (len(take), 1, 1)
        theta = rng.uniform(-.13, .13, shape).astype(np.float32)
        a = rng.uniform(.88, 1.12, shape).astype(np.float32)
        b = rng.uniform(.88, 1.12, shape).astype(np.float32)
        shear = rng.uniform(-.10, .10, shape).astype(np.float32)
        xp = (np.cos(theta)*xx + (np.sin(theta)+shear)*yy) / a
        yp = (-np.sin(theta)*xx + np.cos(theta)*yy) / b
        xp += 7.5 + rng.uniform(-.7, .7, shape).astype(np.float32)
        yp += 7.5 + rng.uniform(-.7, .7, shape).astype(np.float32)
        z = np.broadcast_to(np.arange(len(take), dtype=np.float32)[:, None, None], xp.shape)
        aug = map_coordinates(img, [z, yp, xp], order=1, mode="constant", cval=0,
                              prefilter=False)
        thickness = rng.integers(0, 3, size=len(take))
        thin = thickness == 1
        thick = thickness == 2
        if thin.any():
            aug[thin] = .8 * aug[thin] + .2 * minimum_filter(aug[thin], size=(1, 3, 3))
        if thick.any():
            aug[thick] = .8 * aug[thick] + .2 * maximum_filter(aug[thick], size=(1, 3, 3))
        result[take] = aug.reshape(-1, 256)
    return result


def quantized(model):
    q1,s1 = quantize(model.coefs_[0]); q2,s2 = quantize(model.coefs_[1])
    b1,b2 = (np.array(b, dtype=np.float32) for b in model.intercepts_)
    return q1,s1,q2,s2,b1,b2


def infer(weights, matrix):
    q1,s1,q2,s2,b1,b2 = weights
    return np.maximum(0, matrix @ (q1.astype(np.float32)*s1) + b1) @ (q2.astype(np.float32)*s2) + b2


def main():
    a=argparse.ArgumentParser()
    a.add_argument("bhmsds",type=pathlib.Path);a.add_argument("femnist",type=pathlib.Path)
    a.add_argument("--baseline",required=True,type=pathlib.Path)
    a.add_argument("--out",required=True,type=pathlib.Path);a.add_argument("--report",required=True,type=pathlib.Path)
    args=a.parse_args()
    baseline=previous_model(args.baseline)
    print("Preprocessing pinned datasets",flush=True)
    Xf,yf,sf,info=v2.load_femnist(args.femnist)
    Xb,yb,ids=load_bhmsds(args.bhmsds)
    old_to_new=np.array([v2.LABELS.index(l) for l in OLD_LABELS])
    ybn=old_to_new[yb]
    trainb=ids<1050;validb=(ids>=1050)&(ids<1200);testb=ids>=1200
    X=np.concatenate([Xf[sf==0],Xb[trainb]]); y=np.concatenate([yf[sf==0],ybn[trainb]])
    w=np.bincount(y).mean()/np.bincount(y)[y]
    rng=np.random.default_rng(SEED)
    clf=MLPClassifier(hidden_layer_sizes=(HIDDEN,),activation="relu",random_state=SEED,
                      max_iter=1,batch_size=512,learning_rate_init=.0015,alpha=.0002,
                      tol=0,n_iter_no_change=100)
    best=None; history=[]
    for epoch in range(EPOCHS):
        clf.partial_fit(augment(X,rng),y,sample_weight=w,classes=np.arange(len(v2.LABELS)))
        weights=quantized(clf)
        f= infer(weights,Xf[sf==1]); b=infer(weights,Xb[validb])
        # Validation-only scoring; exact case is important. Retain the
        # arithmetic vocabulary rather than sacrificing it for general letters.
        fa=float(np.mean(f.argmax(axis=1)==yf[sf==1]))
        ba=float(np.mean(b.argmax(axis=1)==ybn[validb]))
        ma=float(np.mean(b[:,old_to_new].argmax(axis=1)==yb[validb]))
        score=.6*fa+.2*ba+.2*ma
        history.append({'epoch':epoch+1,'femnist_exact':fa,'bhmsds_expanded':ba,'bhmsds_basic':ma,'validation_score':score})
        print(json.dumps(history[-1]),flush=True)
        if best is None or score>best[0]:
            best=(score,epoch+1,weights)
    _,epoch,weights=best
    report={'femnist_revision':v2.FEMNIST_REVISION,'femnist_sha256':v2.FEMNIST_SHA256,
            'bhmsds_commit':v2.BHMSDS_COMMIT,'baseline_v2_sha256':V2_SHA256,
            'train_examples':len(X),'seed':SEED,'epochs':EPOCHS,'selected_epoch':epoch,
            'writer_split':info,'validation_history':history,'train_augmentation_fraction':.45}
    for name, data, expected, mask in [
      ('femnist_validation',Xf[sf==1],yf[sf==1],None),
      ('femnist_test',Xf[sf==2],yf[sf==2],None),
      ('bhmsds_validation_expanded',Xb[validb],ybn[validb],None),
      ('bhmsds_test_expanded',Xb[testb],ybn[testb],None),
      ('bhmsds_test_basic',Xb[testb],yb[testb],old_to_new),
    ]:
        old=baseline(data); new=infer(weights,data)
        labels=v2.LABELS if mask is None else OLD_LABELS
        if mask is not None: old=old[:,mask];new=new[:,mask]
        report[name]={'baseline':v2.metrics(old,expected,labels),'candidate':v2.metrics(new,expected,labels)}
    q1,s1,q2,s2,b1,b2=weights
    report['parameter_count']=int(q1.size+q2.size+b1.size+b2.size)
    report['packed_weight_bytes']=int(q1.size+q2.size+b1.nbytes+b2.nbytes)
    v2.HIDDEN=HIDDEN
    v2.export(args.out,*weights)
    text=args.out.read_text().replace('Generated by tools/train_math_symbol_model_v2.py','Generated by tools/train_math_symbol_model_v3.py')
    args.out.write_text(text)
    args.report.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:{m:{'exact':v['exact_accuracy'],'top3':v['top3_accuracy'],'gate_coverage':v['score_gate_coverage'],'gate_accuracy':v['score_gate_accuracy']} for m,v in report[k].items()} for k in ('femnist_test','bhmsds_test_expanded','bhmsds_test_basic')}),flush=True)

if __name__=='__main__': main()
