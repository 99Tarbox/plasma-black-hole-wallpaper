#!/bin/bash
# Compiles src/*.frag into package/contents/shaders/*.qsb
set -e
cd "$(dirname "$0")"; T=$(mktemp -d); trap 'rm -r "$T"' EXIT
python3 src/make_blackbody.py > src/blackbody.glsl
for f in src/*.frag src/*.vert; do n=$(basename "$f")
  awk '/^\/\/@include/{p="src/"$2".glsl"; while((getline l < p)>0) print l; close(p); next}{print}' "$f" > "$T/$n"
  /usr/lib/qt6/bin/qsb --glsl "300 es,330" -o "package/contents/shaders/$n.qsb" "$T/$n"
done
echo "shaders built"
