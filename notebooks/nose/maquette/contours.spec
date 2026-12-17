# The lists the nose's maquette reads, each from a contour Measure traced (parts/nose.md, section 3).
# `just parts lists nose` writes them into nose.toml. Tools/parts/Sources/PartsKit/Contours.swift says the form.

# the front: the wall's foot and the wing's outer line, and the back's edge, each the mean of its two sides
fside front by y 0.08 0.84 0.02 left-side right-side
fback front by y -0.20 0.42 0.02 back-left-edge back-right-edge
fnost front raw left-nostril

# the profile: the outline, root to lip; the wing's lobe; the nostril
pout profile by y -3.20 1.26 0.02 outline
pwing profile raw wing
pnost profile raw nostril

# from below: the outline round the wings and tip, and a nostril
bout below raw outline
bnost below raw left-nostril
