// Light-path tables in polar coordinates around the shadow. Row = distance from the shadow edge,
// delta = |rho/rhoEdge - 1|: logarithmic near the edge, where the image repeats itself ever more
// finely, and linear towards the middle of the shadow. Column = angle, squeezed by "flat" so that
// columns are denser along the flattened disk. The light paths vary slowly in these coordinates, so a
// small table is enough for any screen size.
// Rows 0..NE-1 lie outside the shadow, NE..NE+NI-1 inside it (reaching a little past the centre).
const float TAU=6.28318530718;
const int NE=512, NI=384;
const float DMIN=3e-5, UMIN=-10.4143, HE=0.02796;         // UMIN = ln(DMIN); the last outside row is delta = 48,
                                                          // past the corner of any screen up to about 6:1 at full shift
const float IA=23.52, IB=106.0;                           // inside: row = IA*ln(delta/DMIN) + IB*delta
float insideDelta(float row){ float u=UMIN+row/IA; for(int i=0;i<12;i++){ float e=exp(u); u-=(IA*(u-UMIN)+IB*e-row)/(IA+IB*e); } return exp(u); }
