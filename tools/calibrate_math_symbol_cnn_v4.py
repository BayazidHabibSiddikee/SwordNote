"""Choose a conservative score gate using validation only.

The fixed test data is used only *after* a gate has been selected. This is a
raw-logit proxy, not the whole expression decoder. No promotion on scores
alone. The prior uncalibrated report revealed the expanded-math regression.
"""
import argparse
import json
import pathlib
import numpy as np
import torch
import train_math_symbol_model_v2 as data
from train_math_symbol_model import LABELS as OLD_LABELS, load as load_bhmsds
from evaluate_math_symbol_ensemble import logits
from evaluate_math_symbol_cnn_v4 import read_cnn
from train_math_symbol_cnn_v4 import infer


def prep(pred,y):
    order=np.sort(pred,axis=1)
    margin=order[:,-1]-order[:,-2]
    score=1/np.exp(pred-order[:,-1,None]).sum(axis=1)
    return score,margin,pred.argmax(axis=1)==y


def gate(prepared,p,m):
    score,margin,exact=prepared
    accept=(score>=p)&(margin>=m)
    return {"accuracy":float(exact.mean()),"coverage":float(accept.mean()),
            "accepted_exact":float(exact[accept].mean()) if accept.any() else 0.0,
            "accepted":int(accept.sum()),"wrong_accepted":int((accept&~exact).sum())}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("bhmsds",type=pathlib.Path);parser.add_argument("femnist",type=pathlib.Path)
    for name in ("v2","v3","cnn","report"):parser.add_argument("--"+name,type=pathlib.Path,required=True)
    a=parser.parse_args()
    torch.set_num_threads(4);torch.set_num_interop_threads(1)
    old,new,cnn=logits(a.v2),logits(a.v3),read_cnn(a.cnn)
    Xf,yf,sf,info=data.load_femnist(a.femnist)
    Xb,yb,ids=load_bhmsds(a.bhmsds);mapping=np.array([data.LABELS.index(l) for l in OLD_LABELS]);ybn=mapping[yb]
    validb=(ids>=1050)&(ids<1200);testb=ids>=1200
    def prepare(x,y):
        v2,v3,v4=old(x),new(x),infer(cnn,x)
        return prep((v2+v3)/2,y),prep((v3+v4)/2,y)
    validation={"femnist":prepare(Xf[sf==1],yf[sf==1]),"bhmsds":prepare(Xb[validb],ybn[validb])}
    baseline={name:gate(pair[0],.75,1.2) for name,pair in validation.items()}
    viable=[]
    # Predetermined grid, never lower the shipped thresholds. Require
    # *both* validation sets to match the shipped precision and coverage.
    for probability in np.arange(.75,.941,.01):
        for margin in np.arange(1.2,2.21,.05):
            p=round(float(probability),2);m=round(float(margin),2)
            result={name:gate(pair[1],p,m) for name,pair in validation.items()}
            if all(result[name]["accepted_exact"]>=baseline[name]["accepted_exact"] and
                   result[name]["coverage"]>=baseline[name]["coverage"]
                   for name in baseline):
                viable.append((sum(v["coverage"] for v in result.values()),p,m,result))
    report={"validation_baseline":baseline,"viable_validation_gates":len(viable),
            "selection_rule":"require both validation sets to match baseline accepted precision and coverage, maximize summed coverage; fixed grid"}
    if not viable:
        report["selected_gate"]=None
    else:
        _,p,m,v=max(viable,key=lambda row:(row[0],row[1],row[2]))
        report["selected_gate"]={"probability":p,"margin":m,"validation":v}
        print("Selected on validation only",report["selected_gate"],flush=True)
        test={"femnist":prepare(Xf[sf==2],yf[sf==2]),"bhmsds":prepare(Xb[testb],ybn[testb])}
        report["heldout_test"]={name:{"baseline":gate(pair[0],.75,1.2),"candidate":gate(pair[1],p,m)}
                               for name,pair in test.items()}
    a.report.write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2),flush=True)

if __name__=="__main__":main()
