"""Only the plan: what is touched, the fence and plan.json, for the checks. A few seconds."""
import os; from layout import *; import export
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../out'; P.build(); S = P.solid().reshape(-1, 3); X = np.r_[S, S * [-1, 1, -1]].astype('<f4'); X.tofile(OUT + '/solid.bin'); export.fence(OUT + '/fence.bin'); export.plan(OUT + '/plan.json')
