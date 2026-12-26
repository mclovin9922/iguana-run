import torch,json,sys,time,numpy as np,soundfile as sf,os
from transformers import AutoProcessor,BarkModel
torch.set_num_threads(4);torch.manual_seed(4)
os.makedirs('vo',exist_ok=True)
pr=AutoProcessor.from_pretrained('bark');m=BarkModel.from_pretrained('bark',torch_dtype=torch.float32).eval();print('ready',flush=True)
L={'nooo':["NOOOOOOOO! NOOOOOOO!","Nooooooo! NOT LIKE THIIIIS!","AAAAAAAH! NOOOOOOOOO!","Noooooo! TELL MY MOM I LOVE HER!"],
'caught':["AAAH! IT'S GOT ME!","AAAH! GET IT OFF ME!","OH NO NO NO NO!"],
'run':["GO! GO! GO! GO!","RUN! JUST KEEP RUNNING!","I JUST HATCHED! COME ON!","Why is EVERYTHING eating us?!","DON'T LOOK BACK!","Every lizard for himself!"],
'snake':["SNAKE! SNAKE! SNAKE!","IT'S RIGHT BEHIND ME!","Nope! Nope! Nope! NOPE!"],
'swim':["I CAN'T SWIM! I CAN'T SWIM!","Something touched my leg!","SHARK! SHARK!"],
'ow':["OW! My tail!","Oof! Ohhh, that hurt."],
'arrow':["INCOMING! INCOMING!","Who gave that guy a BOW?!","GET DOWN! GET DOWN!"],
'bump':["Hey! Watch it!","MOVE IT! MOVE!"],
'shark':["FIN! FIN! I SEE A FIN!"],
'win':["WE MADE IT! WOOO!","I'm alive! [laughs] I'm ALIVE!"]}
i=0;todo=[]
for k,v in L.items():
    for n,q in enumerate(v):
        for take in range(2):todo.append((take,k,n,q,[6,1,3,5,9,2,0,8][(i+take*3)%8]))
        i+=1
t0=time.time()
todo=[(k,n,q) for k,v in L.items() for n,q in enumerate(v) if not os.path.exists(f'vo/{k}{n}_0.wav')]
todo.sort(key=lambda x:(x[1],x[0]))
for b in range(0,len(todo),5):
    B=todo[b:b+5];sp=[6,3,9,1,5][b//5%5]
    vp={a:np.load(f'bark/speaker_embeddings/v2/en_speaker_{sp}_{a}.npy') for a in('semantic_prompt','coarse_prompt','fine_prompt')}
    x=pr([q for _,_,q in B],voice_preset=vp)
    with torch.inference_mode(),torch.autocast('cpu',dtype=torch.bfloat16):a,ln=m.generate(**x,do_sample=True,semantic_max_new_tokens=165,semantic_temperature=.8,coarse_temperature=.7,fine_temperature=.5,return_output_lengths=True)
    for i,(k,n,q) in enumerate(B):
        sf.write(f'vo/{k}{n}_0.wav',a[i][:int(ln[i])].float().cpu().numpy().squeeze(),24000);print(f'vo/{k}{n}_0.wav',round(time.time()-t0),flush=True)
