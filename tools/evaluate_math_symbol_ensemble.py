#!/usr/bin/env python3
"""Evaluate fixed equal-logit ensemble of the pinned v2/v3 exports."""
import argparse
import base64
import hashlib
import json
import pathlib
import re
import numpy as np

import train_math_symbol_model_v2 as data
from train_math_symbol_model import LABELS as OLD_LABELS, load as load_bhmsds
from train_math_symbol_model_v3 import previous_model


def logits(path):
    text=path.read_text()
    hidden=int(re.search(r"const mathSymbolHiddenSize\s*=\s*(\d+);",text)[1])
    def packed(name,scale,shape):
        encoded=re.search(rf"const {name}\s*=\s*(.*?);",text,re.S)[1]
        raw=base64.b64decode("".join(re.findall(r"'([^']+)'",encoded)))
        return np.frombuffer(raw,dtype=np.int8).reshape(shape).astype(np.float32)*float(
            re.search(rf"const {scale}\s*=\s*(.*?);",text)[1])
    def bias(name):
        return np.array([float(v) for v in re.search(
            rf"const {name}\s*=\s*<double>\[(.*?)\];",text,re.S)[1].split(",") if v.strip()],dtype=np.float32)
    w1=packed("mathSymbolLayer1Weights","mathSymbolLayer1Scale",(256,hidden))
    w2=packed("mathSymbolLayer2Weights","mathSymbolLayer2Scale",(hidden,66))
    b1,b2=bias("mathSymbolLayer1Bias"),bias("mathSymbolLayer2Bias")
    return lambda x: np.maximum(0,x@w1+b1)@w2+b2


def main():
    p=argparse.ArgumentParser()
    p.add_argument("bhmsds",type=pathlib.Path);p.add_argument("femnist",type=pathlib.Path)
    p.add_argument("--v2",required=True,type=pathlib.Path);p.add_argument("--v3",required=True,type=pathlib.Path)
    p.add_argument("--report",required=True,type=pathlib.Path);a=p.parse_args()
    old=previous_model(a.v2);new=logits(a.v3)
    Xf,yf,sf,info=data.load_femnist(a.femnist)
    Xb,yb,ids=load_bhmsds(a.bhmsds)
    ybn=np.array([data.LABELS.index(l) for l in OLD_LABELS])[yb]
    report={"v2_sha256":hashlib.sha256(a.v2.read_bytes()).hexdigest(),
            "v3_sha256":hashlib.sha256(a.v3.read_bytes()).hexdigest(),
            "writer_split":info,"ensemble":"equal average of raw logits, no trained router"}
    for name,x,y in [("femnist_validation",Xf[sf==1],yf[sf==1]),("femnist_test",Xf[sf==2],yf[sf==2]),
                     ("bhmsds_validation",Xb[(ids>=1050)&(ids<1200)],ybn[(ids>=1050)&(ids<1200)]),
                     ("bhmsds_test",Xb[ids>=1200],ybn[ids>=1200])]:
        v2,v3=old(x),new(x)
        report[name]={k:data.metrics(v,y,data.LABELS) for k,v in
                      [("v2",v2),("v3",v3),("ensemble",(v2+v3)/2)]}
        print(name,{k:{m:round(v[m],6) for m in ("exact_accuracy","top3_accuracy","score_gate_coverage","score_gate_accuracy")} for k,v in report[name].items()},flush=True)
    a.report.write_text(json.dumps(report,indent=2)+"\n")

if __name__=="__main__": main()
