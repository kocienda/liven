# What `just parts check nose` holds the maquette's stills to: for each view, where the traced contour's origin and
# unit fall on the still (px, from the view's movie: 0.818 px a model unit at size 200), and which traced curves the
# model shows there as an edge against the ground.

ground #2f4f5a
inside #2c1812

# profile: the origin is the base, the unit the tip's stand-off (nose_tip * len = 60 model units at size 890).
view profile 543 705 218 218
edge profile outline nostril

# front: the origin is the middle of the eyes' line, the unit the width across the wings (at size 960).
view front 500 130 573 573
edge front left-nostril right-nostril

# below: the origin is the strip's foot, the unit the width across the wings (at size 2100).
view below 500 900 1254 1254
edge below outline left-nostril right-nostril

# three-quarter: no traced curve is an edge of the model there.
view three-quarter 500 500 100 100
