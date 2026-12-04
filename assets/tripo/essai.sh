# essai.sh name [voxeliser options]: converts dl/name.glb and puts the Tripo picture next to the cube version
N="$1"; shift
W="$(cygpath -m "$PWD")"
python -I voxeliser.py "$W/dl/$N.glb" "$W/../uploads/models/$N.glb" "$W/${N}_v.png" "$@" || exit 1
python -I comparer.py "$W" "$N"
