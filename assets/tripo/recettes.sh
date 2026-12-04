# Exact settings used for each item. dl/<name>.glb = the Tripo model, the result goes to uploads/models/<name>.glb
bash essai.sh trone --n 34 --yaw -90 --pal ffc21e,9b30e0,28b8ff --zone "28b8ff>ffc21e:0,1,0,0.4,0,1" --decal star:0.5,0.83,0.19,fff3a8,1
bash essai.sh marteau --n 32 --yaw -90 --pal 2f7bff,ffc81e,19e6ff --zone "19e6ff>2f7bff:0,0.3,0.5,1,0,1" --zone "19e6ff>2f7bff:0.7,1,0.5,1,0,1" --zone "19e6ff>2f7bff:0,1,0.94,1,0,1" --zone "19e6ff>2f7bff:0,1,0.5,1,0.1,0.9" --zone "*>ffc81e:0,1,0,0.2,0,1" --zone "*>6b4230:0.35,0.65,0.2,0.5,0,1" --zone "19e6ff>2f7bff:0,1,0.48,0.56,0,1"
bash essai.sh canette --n 44 --yaw -90 --pal e8222a,eef2f6,ffcf1e,e08a00 \
 --zone "*>ffcf1e:0,1,0.06,0.46,0,1" --zone "*>eef2f6:0,1,0,0.07,0,1" --zone "*>eef2f6:0,1,0.46,0.52,0,1" --zone "*>e8222a:0,1,0.52,0.885,0,1" --zone "*>eef2f6:0,1,0.885,1,0,1" \
 --ressort 0.07,0.46,2.4,3,ffcf1e --decal rond:0.3,0.765,0.062,ffffff,0 --decal rond:0.7,0.765,0.062,ffffff,0 --decal rond:0.34,0.76,0.03,20202a,0 --decal rond:0.66,0.76,0.03,20202a,0 --decal bouche:0.5,0.64,0.085,20202a,0
bash essai.sh fourchette --n 34 --yaw -90 --pal e8222a,f4f6fa,2f7bff,b9c6d8 \
 --op del:0.35,0.65,0.41,0.8,0,1 --op flip:0.41,1 --op mir:g --op box:0.36,0.64,0.41,0.52,0.1,0.9,e8222a --op del:0,0.1,0.4,0.47,0,1 --op del:0.9,1,0.4,0.47,0,1 --op del:0,0.05,0.4,0.53,0,1 --op del:0.95,1,0.4,0.53,0,1 --op box:0.4,0.6,0.2,0.42,0.2,0.8,b9c6d8 --op box:0.4,0.6,0.5,0.94,0.22,0.78,b9c6d8 \
 --zone "*>e8222a:0,0.38,0.41,0.84,0,1" --zone "*>e8222a:0.62,1,0.41,0.84,0,1" --zone "*>e8222a:0,1,0.41,0.6,0,1" \
 --zone "*>f4f6fa:0,0.38,0.84,1,0,1" --zone "*>f4f6fa:0.62,1,0.84,1,0,1" --zone "*>2f7bff:0,1,0,0.2,0,1" --zone "*>b9c6d8:0,1,0.2,0.41,0,1"
bash essai.sh couverts --n 40 --yaw -90 --plat --pal ffc81e,2f9bff,e8222a,4a20d8 \
 --zone "4a20d8>2f9bff:0.5,1,0,1,0,1" --zone "e8222a>ffc81e:0,0.4,0.58,1,0,1" --zone "2f9bff>ffc81e:0,0.45,0.62,1,0,1" --op delc:0,0.5,0.5,1,0,1,4a20d8 \
 --op fente:0.262,0.815,0.09,1.03,2.3 --op fente:0.155,0.735,-0.02,0.95,2.3
bash essai.sh bonheur --n 34 --yaw -90 --pal ffc81e,2ed34a \
 --op fente:0.5,0.82,0.5,0.66,2.2 --op fente:0.5,0.17,0.5,0.27,2.2 --op fente:0.2,0.46,0.3,0.46,2.2 --op fente:0.8,0.46,0.7,0.46,2.2 \
 --zone "2ed34a>1b9c3c:0.47,0.53,0.1,0.85,0,1" --zone "2ed34a>1b9c3c:0.15,0.85,0.43,0.49,0,1" --decal rond:0.5,0.46,0.085,ffc81e,1
bash essai.sh cuisine --n 36 --yaw -82 --smooth 2 --pal ff8a1e,ffffff,3a3a46,c03020 \
 --zone "c03020>ff8a1e:0,1,0,1,0,1" --zone "3a3a46>ff8a1e:0,1,0,0.38,0,1" --zone "ffffff>ff8a1e:0,1,0,0.34,0,1" --zone "3a3a46>ffffff:0.3,0.75,0.38,0.64,0.7,1" --zone "*>3a3a46:0,0.8,0.7,1,0,1" --zone "*>3a3a46:0.8,1,0.72,1,0,1" \
 --decal rond:0.47,0.52,0.055,20202a,0 --decal rond:0.64,0.42,0.035,20202a,0 \
 --decal bouche:0.5,0.25,0.14,5a1018,0 --decal rect:0.5,0.29,0.12,ffffff,0
bash essai.sh robot --n 36 --yaw -90 --pal 5ac8ff,ffd21e,e8222a,4a4a58,d98a3a \
 --zone "ffd21e>f6cf8e:0,1,0.82,1,0,1" --decal rond:0.385,0.59,0.05,20202a,0 --decal rond:0.64,0.59,0.05,20202a,0 --decal bouche:0.51,0.36,0.075,20202a,0
