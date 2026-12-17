# The nose's maquette as a grid: thirteen rows from above the root down to the lip, eight points a row from the
# middle line out to the cheek. `just parts cage nose` writes the cage into nose.toml.
#
# Columns: 0 the middle line; 1 the back's edge, then the tip's and the strip's side; 2 the wall, then the
# nostril's front; 3 the wall's foot, then the groove above the wing and the wing's rim; 4 the wing's crest;
# 5 the crease behind the wing; 6 and 7 the cheek. The nostril is the two-by-two hole at rows 7 to 9.
#
# A coordinate that calls zc, side, backx, wz, wt, nz or nt is read from a traced contour. A bare number of z is
# placed by eye, since no contour gives a depth off the middle line; those are the ones to doubt first.

row 0 ; Y(-0.30) ; zc(0.03) + 16 | 0.20 * wide ; Y(-0.30) ; zc(0.03) + 13 | 0.30 * wide ; Y(-0.30) ; zc(0.03) + 8 | 0.42 * wide ; Y(-0.30) ; zc(0.03) + 2 | 0.56 * wide ; Y(-0.30) ; zc(0.03) - 6 | 0.72 * wide ; Y(-0.30) ; zc(0.03) - 16 | 0.95 * wide ; Y(-0.30) ; zc(0.03) - 34 | 1.40 * wide ; Y(-0.30) ; zc(0.03) - 70
row 0 ; Y(0.03) ; zc(0.03) | backx(0.03) ; Y(0.03) ; zc(0.03) - 4 | mix(backx(0.03), side(0.03), 0.55) ; Y(0.03) ; mix(zc(0.03), footz(0.03), 0.5) | side(0.03) ; Y(0.03) ; footz(0.03) + 3 | side(0.03) + 0.10 * wide ; Y(0.03) ; footz(0.03) - 2 | side(0.03) + 0.26 * wide ; Y(0.03) ; footz(0.03) - 8 | 0.95 * wide ; Y(0.03) ; footz(0.03) - 24 | 1.40 * wide ; Y(0.03) ; footz(0.03) - 58
row 0 ; Y(0.20) ; zc(0.20) | backx(0.20) ; Y(0.20) ; zc(0.20) - 5 | mix(backx(0.20), side(0.20), 0.55) ; Y(0.20) ; mix(zc(0.20), footz(0.20), 0.5) | side(0.20) ; Y(0.20) ; footz(0.20) + 3 | side(0.20) + 0.10 * wide ; Y(0.20) ; footz(0.20) - 2 | side(0.20) + 0.26 * wide ; Y(0.20) ; footz(0.20) - 8 | 0.95 * wide ; Y(0.20) ; footz(0.20) - 22 | 1.40 * wide ; Y(0.20) ; footz(0.20) - 55
row 0 ; Y(0.38) ; zc(0.38) | backx(0.38) ; Y(0.38) ; zc(0.38) - 5 | mix(backx(0.38), side(0.38), 0.55) ; Y(0.38) ; mix(zc(0.38), footz(0.38), 0.5) | side(0.38) ; Y(0.38) ; footz(0.38) + 3 | side(0.38) + 0.10 * wide ; Y(0.38) ; footz(0.38) - 2 | side(0.38) + 0.26 * wide ; Y(0.38) ; footz(0.38) - 8 | 0.95 * wide ; Y(0.38) ; footz(0.38) - 20 | 1.40 * wide ; Y(0.38) ; footz(0.38) - 50
row 0 ; Y(0.54) ; zc(0.54) | backx(0.48) ; Y(0.54) ; zc(0.54) - 6 | mix(backx(0.48), side(0.54), 0.55) ; Y(0.54) ; mix(zc(0.54), footz(0.54), 0.5) | side(0.54) ; Y(0.54) ; footz(0.54) + 3 | side(0.54) + 0.10 * wide ; Y(0.54) ; footz(0.54) - 2 | side(0.54) + 0.26 * wide ; Y(0.54) ; footz(0.54) - 8 | 0.95 * wide ; Y(0.54) ; footz(0.54) - 18 | 1.40 * wide ; Y(0.54) ; footz(0.54) - 46
row 0 ; Y(0.66) ; zc(0.66) | 0.20 * wide ; Y(0.66) ; zc(0.66) - 6 | 0.31 * wide ; Y(0.665) ; zc(0.66) - 30 | 0.36 * wide ; Y(wt(21)) ; wz(21) | side(0.66) ; Y(wt(0)) ; wz(0) + 10 | 0.47 * wide ; Y(0.66) ; wz(0) - 7 | 0.95 * wide ; Y(0.66) ; wz(4) - 6 | 1.40 * wide ; Y(0.66) ; wz(4) - 36
row 0 ; Y(0.76) ; zc(0.76) | 0.19 * wide ; Y(0.77) ; zc(0.76) - 7 | 0.30 * wide ; Y(0.78) ; 0.55 * reach | 0.38 * wide ; Y(wt(19)) ; wz(19) - 4 | side(0.80) ; Y(0.80) ; -18 | 0.485 * wide ; Y(wt(3)) ; wz(3) | 0.95 * wide ; Y(0.78) ; wz(4) - 5 | 1.40 * wide ; Y(0.78) ; wz(4) - 33
row 0 ; Y(0.879) ; zc(0.879) | 0.11 * wide ; Y(0.872) ; nz(3) + 6 | 0.19 * wide ; Y(0.862) ; nz(4) | 0.29 * wide ; Y(wt(16)) ; wz(16) | side(0.84) ; Y(0.875) ; -12 | 0.49 * wide ; Y(wt(4)) ; wz(4) | 0.95 * wide ; Y(0.86) ; wz(4) - 6 | 1.40 * wide ; Y(0.86) ; wz(4) - 34
row 0 ; Y(0.972) ; zc(0.972) | 0.085 * wide ; Y(0.93) ; 0.38 * reach | 0.20 * wide ; Y(0.92) ; 10 | 0.32 * wide ; Y(wt(13)) ; wz(13) | 0.49 * wide ; Y(0.945) ; -24 | 0.48 * wide ; Y(wt(6)) ; wz(6) | 0.95 * wide ; Y(0.94) ; wz(4) - 6 | 1.40 * wide ; Y(0.94) ; wz(4) - 34
row 0 ; Y(0.989) ; zc(0.989) | 0.095 * wide ; Y(0.955) ; 5 | 0.18 * wide ; Y(0.95) ; 0 | 0.27 * wide ; Y(0.955) ; -6 | 0.42 * wide ; Y(wt(9)) ; wz(9) | 0.45 * wide ; Y(wt(8)) ; wz(8) - 8 | 0.95 * wide ; Y(1.0) ; wz(4) - 5 | 1.40 * wide ; Y(1.0) ; wz(4) - 33
row 0 ; Y(1.0) ; zc(1.0) | 0.10 * wide ; Y(1.0) ; zc(1.0) - 4 | 0.20 * wide ; Y(1.005) ; zc(1.0) - 10 | 0.30 * wide ; Y(1.01) ; -22 | 0.42 * wide ; Y(1.03) ; -50 | 0.52 * wide ; Y(1.04) ; -62 | 0.95 * wide ; Y(1.05) ; -76 | 1.40 * wide ; Y(1.05) ; -104
row 0 ; Y(1.15) ; zc(1.15) | 0.10 * wide ; Y(1.15) ; zc(1.15) - 2 | 0.20 * wide ; Y(1.15) ; zc(1.15) - 6 | 0.32 * wide ; Y(1.15) ; zc(1.15) - 14 | 0.45 * wide ; Y(1.15) ; zc(1.15) - 26 | 0.60 * wide ; Y(1.15) ; zc(1.15) - 40 | 0.95 * wide ; Y(1.15) ; zc(1.15) - 66 | 1.40 * wide ; Y(1.15) ; zc(1.15) - 98
row 0 ; Y(1.38) ; zc(1.38) | 0.10 * wide ; Y(1.38) ; zc(1.38) - 2 | 0.20 * wide ; Y(1.38) ; zc(1.38) - 6 | 0.32 * wide ; Y(1.38) ; zc(1.38) - 14 | 0.45 * wide ; Y(1.38) ; zc(1.38) - 26 | 0.60 * wide ; Y(1.38) ; zc(1.38) - 40 | 0.95 * wide ; Y(1.38) ; zc(1.38) - 66 | 1.40 * wide ; Y(1.38) ; zc(1.38) - 98

hole 7 1
hole 7 2
hole 8 1
hole 8 2
