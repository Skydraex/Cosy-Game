#!/bin/bash
# Install the engine queue on the cloud box (idempotent). Real engine -> godot.real; godot.bin + godot -> queue wrapper.
T=/home/claude/tools; H=/home/claude/hearthvale
[ -e $T/godot.real ] || ln $T/godot.bin $T/godot.real
cp $H/tools/ci/godot.bin.sh $T/godot.bin.new && chmod +x $T/godot.bin.new && mv -f $T/godot.bin.new $T/godot.bin
cat > $T/godot.new <<'W'
#!/bin/bash
# old name, kept for compatibility -> queue wrapper. Only tools/godot.sh used this (it holds the cache lock).
export HV_VIA_SH=1
exec /home/claude/tools/godot.bin "$@"
W
chmod +x $T/godot.new && mv -f $T/godot.new $T/godot
$T/godot.real --version
