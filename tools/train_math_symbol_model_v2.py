#!/usr/bin/env python3
"""Train a compact expanded glyph model on BHMSDS and pinned HF FEMNIST.

No private ink or network inference. See docs/recognition/math-symbol-model-v2.md.
Uses writer-ID-disjoint FEMNIST train/validation/test, with fixed class caps.
The historical BHMSDS split is unchanged, so the new model is measured both
on the old alphabet and its actual expanded vocabulary.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import pathlib
import re
import string

import numpy as np
import pyarrow.parquet as pq
from PIL import Image
from sklearn.neural_network import MLPClassifier
from train_math_symbol_model import (
    LABELS as OLD_LABELS, SOURCE_COMMIT as BHMSDS_COMMIT, load as load_bhmsds,
    N, INNER, quantize, accuracy,
)

FEMNIST_REVISION = "df739a2b09df2b5cc1ec93107659b9a9a8566487"
FEMNIST_SHA256 = "cdb389c8d41d5facab79a4a8d452724c30d9c629a1c1e0b1e9ae9de2c633522b"
BASELINE_SHA256 = "81e6a180bfbc82606aa0ae76698768728afbb9eef1c0e1034e018d221ebc24ea"
LATIN_LABELS = tuple(string.digits+string.ascii_uppercase+string.ascii_lowercase)
LABELS = LATIN_LABELS+("dot","minus","plus","slash")
HIDDEN = 96
# Fixed before evaluation.
CAPS = (2500, 400, 500)
SEED = 15071


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()


def writer_split(writer: str) -> int:
    value = int.from_bytes(hashlib.sha256(("swordnote-femnist-v2:"+writer).encode()).digest()[:8],"big") % 100
    return 0 if value < 70 else 1 if value < 85 else 2


def raster_features(encoded):
    ink = 255-np.asarray(Image.open(io.BytesIO(encoded)).convert("L"),dtype=np.uint8)
    ys,xs=np.where(ink>=80)
    if not len(xs):
        return None
    crop=Image.fromarray(ink[ys.min():ys.max()+1,xs.min():xs.max()+1])
    w,h=crop.size
    scale=INNER/max(w,h)
    size=(max(1,int(w*scale+.5)),max(1,int(h*scale+.5)))
    fit=crop.resize(size,Image.Resampling.BOX)
    canvas=Image.new("L",(N,N))
    canvas.paste(fit,((N-size[0])//2,(N-size[1])//2))
    return np.asarray(canvas,dtype=np.float32).flatten()/255


def load_femnist(path):
    if digest(path)!=FEMNIST_SHA256:
        raise ValueError("FEMNIST SHA-256 mismatch")
    f=pq.ParquetFile(path)
    metadata=json.loads(f.schema_arrow.metadata[b"huggingface"])
    if tuple(metadata["info"]["features"]["character"]["names"]) != LATIN_LABELS:
        raise ValueError("Unexpected FEMNIST vocabulary")
    meta=f.read(columns=["writer_id","character"])
    writers=np.array(meta.column("writer_id").to_pylist())
    labels=np.array(meta.column("character").to_numpy(),dtype=np.int16)
    split=np.array([writer_split(w) for w in writers],dtype=np.int8)
    rng=np.random.default_rng(SEED)
    chosen=[]
    for n,cap in enumerate(CAPS):
        for k in range(len(LATIN_LABELS)):
            indices=np.flatnonzero((split==n)&(labels==k))
            if len(indices)==0:
                raise ValueError(f"Missing class {LATIN_LABELS[k]} for {n}")
            chosen.extend(rng.choice(indices,min(cap,len(indices)),replace=False).tolist())
    selected=np.array(sorted(chosen),dtype=np.int64)
    X=[]; ys=[]; partitions=[]; owners=[]; hashes=[]
    pos=0
    for batch in f.iter_batches(batch_size=8192,columns=["image"]):
        limit=pos+batch.num_rows
        lo=np.searchsorted(selected,pos); hi=np.searchsorted(selected,limit)
        if lo!=hi:
            take=selected[lo:hi]
            imgs=batch.column(0).take(take-pos).to_pylist()
            for idx,img in zip(take,imgs):
                encoded=img["bytes"]
                feature=raster_features(encoded)
                if feature is None:
                    continue
                X.append(feature);ys.append(labels[idx]);partitions.append(split[idx]);owners.append(writers[idx])
                # Identical normalized features (e.g. quantized dots) are
                # removed from validation/test if they also occur in training.
                # No raw image paths or writer IDs exported.
                hashes.append(hashlib.sha256(feature.tobytes()).digest())
        pos=limit
    X=np.array(X,dtype=np.float32);ys=np.array(ys);partitions=np.array(partitions);owners=np.array(owners)
    if len(X)<10000: raise ValueError("Unexpectedly small dataset sample")
    train_hashes={h for h,p in zip(hashes,partitions) if p==0}
    keep=np.array([part==0 or h not in train_hashes for h,part in zip(hashes,partitions)])
    duplicates=int(sum(~keep))
    X=X[keep];ys=ys[keep];partitions=partitions[keep];owners=owners[keep]
    ws=[set(owners[partitions==n]) for n in range(3)]
    if any(ws[i]&ws[j] for i in range(3) for j in range(i)):
        raise AssertionError("Writer overlap")
    return X,ys,partitions,{"writers":[len(w) for w in ws],"duplicate_eval_features_removed":duplicates,
                           "source_rows":f.metadata.num_rows,"actual_classes":[len(set(ys[partitions==i])) for i in range(3)]}


def baseline_logits(path,X):
    if digest(path)!=BASELINE_SHA256: raise ValueError("Historical baseline source checksum mismatch")
    text=path.read_text()
    def packed(name,shape):
        chunk=re.search(r"const "+name+r"\s*=\s*(.*?);",text,re.S)[1]
        return np.frombuffer(base64.b64decode("".join(re.findall(r"'([^']+)'",chunk))),dtype=np.int8).reshape(shape).astype(np.float32)
    def value(name):
        return float(re.search(r"const "+name+r"\s*=\s*(.*?);",text,re.S)[1])
    def bias(name):
        raw=re.search(r"const "+name+r"\s*=\s*<double>\[(.*?)\];",text,re.S)[1]
        return np.array([float(x) for x in raw.split(",") if x.strip()],dtype=np.float32)
    return np.maximum(0,X@(packed("mathSymbolLayer1Weights",(N*N,48))*value("mathSymbolLayer1Scale"))+bias("mathSymbolLayer1Bias"))@(packed("mathSymbolLayer2Weights",(48,len(OLD_LABELS)))*value("mathSymbolLayer2Scale"))+bias("mathSymbolLayer2Bias")


def metrics(logits,y,labels):
    pred=np.argmax(logits,axis=1)
    sorted_logits=np.sort(logits,axis=1)
    max_score=1/np.exp(logits-sorted_logits[:,-1,None]).sum(axis=1)
    accept=(sorted_logits[:,-1]-sorted_logits[:,-2]>=1.2)&(max_score>=.75)
    # Also measure case-insensitive letters without pretending exact case.
    expected=np.array([labels[i] for i in y]);actual=np.array([labels[i] for i in pred])
    return {
        "samples":len(y),
        "exact_accuracy":float(np.mean(pred==y)),
        "case_insensitive_accuracy":float(np.mean(np.char.lower(expected)==np.char.lower(actual))),
        "top3_accuracy":float(np.mean(np.any(np.argsort(logits,axis=1)[:,-3:]==y[:,None],axis=1))),
        "score_gate_coverage":float(np.mean(accept)),
        "score_gate_accuracy":float(np.mean(pred[accept]==y[accept])) if any(accept) else None,
        "class_accuracy":{l:accuracy(logits[y==i],y[y==i]) for i,l in enumerate(labels) if any(y==i)},
    }


def export(path,q1,s1,q2,s2,b1,b2):
    encode=lambda v:base64.b64encode(v.tobytes()).decode("ascii")
    def literal(value,width=100):
        return "\n".join(f"    '{value[i:i+width]}'" for i in range(0,len(value),width))+";"
    arr=lambda x:"["+", ".join(f"{float(a):.12g}" for a in x)+"]"
    names="["+", ".join(repr(x) for x in LABELS)+"]"
    path.write_text(f"""// Generated by tools/train_math_symbol_model_v2.py. Do not edit by hand.
// Datasets: BHMSDS (MIT) and Flower Labs FEMNIST (BSD-2-Clause).
// See docs/recognition/math-symbol-model-v2.md and included license notices.
const mathSymbolLabels = {names};
const mathSymbolInputSize = {N};
const mathSymbolHiddenSize = {HIDDEN};
const mathSymbolLayer1Scale = {s1:.16g};
const mathSymbolLayer2Scale = {s2:.16g};
const mathSymbolLayer1Bias = <double>{arr(b1)};
const mathSymbolLayer2Bias = <double>{arr(b2)};
const mathSymbolLayer1Weights =
{literal(encode(q1))}
const mathSymbolLayer2Weights =
{literal(encode(q2))}
""")


def main():
    a=argparse.ArgumentParser()
    a.add_argument("bhmsds",type=pathlib.Path);a.add_argument("femnist",type=pathlib.Path)
    a.add_argument("--baseline",required=True,type=pathlib.Path)
    a.add_argument("--out",required=True,type=pathlib.Path);a.add_argument("--report",required=True,type=pathlib.Path)
    args=a.parse_args()
    print("Preprocessing FEMNIST writer split",flush=True)
    Xf,yf,sf,info=load_femnist(args.femnist)
    print("FEMNIST counts",np.bincount(sf),info,flush=True)
    Xb,yb,ids=load_bhmsds(args.bhmsds)
    old_to_new=np.array([LABELS.index(l) for l in OLD_LABELS])
    ybn=old_to_new[yb]
    trainb=ids<1050;validb=(ids>=1050)&(ids<1200);testb=ids>=1200
    X=np.concatenate([Xf[sf==0],Xb[trainb]]); y=np.concatenate([yf[sf==0],ybn[trainb]])
    # Classes with fewer native examples (notably arithmetic) get
    # inverse-frequency weighting; all original glyphs remain represented.
    sample_weight=np.bincount(y).mean()/np.bincount(y)[y]
    print("Training",len(X),"examples",flush=True)
    model=MLPClassifier(hidden_layer_sizes=(HIDDEN,),activation="relu",random_state=21,
                        max_iter=20,batch_size=256,learning_rate_init=.002,tol=0,n_iter_no_change=100,verbose=True)
    model.fit(X,y,sample_weight=sample_weight)
    q1,s1=quantize(model.coefs_[0]);q2,s2=quantize(model.coefs_[1])
    b1,b2=(np.array(b,dtype=np.float32) for b in model.intercepts_)
    pred=lambda v:np.maximum(0,v@(q1.astype(np.float32)*s1)+b1)@(q2.astype(np.float32)*s2)+b2
    bhmsds_test=pred(Xb[testb]); mask=bhmsds_test[:,old_to_new]
    report={
        "femnist_revision":FEMNIST_REVISION,"femnist_sha256":FEMNIST_SHA256,"bhmsds_commit":BHMSDS_COMMIT,
        "labels":LABELS,"parameter_count":int(q1.size+q2.size+b1.size+b2.size),
        "packed_weight_bytes":int(q1.size+q2.size+b1.nbytes+b2.nbytes),
        "train_examples":len(X),"train_femnist":int((sf==0).sum()),"train_bhmsds":int(trainb.sum()),
        "femnist_split_info":info,"femnist_validation":metrics(pred(Xf[sf==1]),yf[sf==1],LABELS),
        "femnist_test":metrics(pred(Xf[sf==2]),yf[sf==2],LABELS),
        "bhmsds_validation_expanded":metrics(pred(Xb[validb]),ybn[validb],LABELS),
        "bhmsds_test_expanded":metrics(bhmsds_test,ybn[testb],LABELS),
        "bhmsds_test_old_alphabet_masked":metrics(mask,yb[testb],OLD_LABELS),
        "bhmsds_test_stage150_baseline":metrics(baseline_logits(args.baseline,Xb[testb]),yb[testb],OLD_LABELS),
    }
    args.report.write_text(json.dumps(report,indent=2)+"\n")
    export(args.out,q1,s1,q2,s2,b1,b2)
    print(json.dumps({k:v for k,v in report.items() if k not in ('labels',)},indent=2),flush=True)


if __name__=="__main__": main()
