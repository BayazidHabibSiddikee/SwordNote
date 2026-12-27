"""Evaluate the selected quantized CNN against shipped v2/v3 on fixed splits."""
import argparse
import base64
import hashlib
import json
import pathlib
import re
import numpy as np
import torch
import train_math_symbol_model_v2 as data
from train_math_symbol_model import LABELS as OLD_LABELS, load as load_bhmsds
from evaluate_math_symbol_ensemble import logits
from train_math_symbol_cnn_v4 import C1,C2,HIDDEN,quantized_model,infer

def read_cnn(path):
    text=path.read_text()
    result={}
    for name,shape in [('conv1',(C1,1,3,3)),('conv2',(C2,C1,3,3)),
                       ('dense1',(HIDDEN,C2*4*4)),('dense2',(66,HIDDEN))]:
        raw=re.search(rf'const {name}Weights\s*=\s*(.*?);',text,re.S)[1]
        q=np.frombuffer(base64.b64decode(''.join(re.findall(r"'([^']+)'",raw))),dtype=np.int8).reshape(shape)
        scale=float(re.search(rf'const {name}Scale\s*=\s*(.*?);',text)[1])
        bias=np.array([float(v) for v in re.search(
            rf'const {name}Bias\s*=\s*<double>\[(.*?)\];',text,re.S)[1].split(',') if v.strip()],dtype=np.float32)
        result[name]=(q,scale,bias)
    return quantized_model(result)

def main():
    p=argparse.ArgumentParser()
    p.add_argument('bhmsds',type=pathlib.Path);p.add_argument('femnist',type=pathlib.Path)
    p.add_argument('--v2',type=pathlib.Path,required=True);p.add_argument('--v3',type=pathlib.Path,required=True)
    p.add_argument('--cnn',type=pathlib.Path,required=True);p.add_argument('--report',type=pathlib.Path,required=True)
    a=p.parse_args()
    torch.set_num_threads(4);torch.set_num_interop_threads(1)
    old,new,cnn=logits(a.v2),logits(a.v3),read_cnn(a.cnn)
    Xf,yf,sf,info=data.load_femnist(a.femnist)
    Xb,yb,ids=load_bhmsds(a.bhmsds)
    mask=np.array([data.LABELS.index(l) for l in OLD_LABELS]);ybn=mask[yb]
    report={'writer_split':info,'cnn_sha256':hashlib.sha256(a.cnn.read_bytes()).hexdigest()}
    # Selection on validation only; keep test results separate.
    cases=[('femnist_validation',Xf[sf==1],yf[sf==1],None),
           ('bhmsds_validation',Xb[(ids>=1050)&(ids<1200)],ybn[(ids>=1050)&(ids<1200)],None),
           ('bhmsds_basic_validation',Xb[(ids>=1050)&(ids<1200)],yb[(ids>=1050)&(ids<1200)],mask),
           ('femnist_test',Xf[sf==2],yf[sf==2],None),
           ('bhmsds_test',Xb[ids>=1200],ybn[ids>=1200],None),
           ('bhmsds_basic_test',Xb[ids>=1200],yb[ids>=1200],mask)]
    for name,x,y,restricted in cases:
        v2,v3,v4=old(x),new(x),infer(cnn,x)
        current=(v2+v3)/2 if restricted is None else v3
        candidates={'current':current,'cnn':v4,'cnn_v3_average':(v4+v3)/2}
        labels=data.LABELS
        if restricted is not None:
            candidates={k:v[:,restricted] for k,v in candidates.items()};labels=OLD_LABELS
        report[name]={k:data.metrics(v,y,labels) for k,v in candidates.items()}
        print(name,{k:{n:round(v[n],5) for n in ('exact_accuracy','top3_accuracy','score_gate_coverage','score_gate_accuracy')} for k,v in report[name].items()},flush=True)
    a.report.write_text(json.dumps(report,indent=2)+'\n')

if __name__=='__main__':main()
