"""Hearthvale animation authoring toolkit (Animation team).

Clips are authored as Python pose keys on the KayKit Rig_Medium skeleton, evaluated by our own
curve engine (Catmull-Rom arcs, per-segment easing, per-channel overlap delays), solved with
Blender IK constraints for hands/feet, baked to per-frame FK and written to JSON, which
tools/anim/make_library.gd turns into the Godot AnimationLibrary assets/custom/animations/hv_anims.res.
"""
