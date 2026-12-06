"""zoom.py - ritaglia e ingrandisce una zona del frame, con griglia di coordinate.
Uso: python zoom.py <in.jpg> <out.jpg> x0 y0 x1 y1 [scala]
"""
import sys
import cv2

src, dst = sys.argv[1], sys.argv[2]
x0, y0, x1, y1 = map(int, sys.argv[3:7])
k = int(sys.argv[7]) if len(sys.argv) > 7 else 4
f = cv2.imread(src)
c = cv2.resize(f[y0:y1, x0:x1], None, fx=k, fy=k, interpolation=cv2.INTER_CUBIC)
for x in range(0, x1 - x0, 20):
    cv2.line(c, (x * k, 0), (x * k, c.shape[0]), (255, 255, 0), 1)
    cv2.putText(c, str(x0 + x), (x * k + 2, 18), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 0), 1)
for y in range(0, y1 - y0, 20):
    cv2.line(c, (0, y * k), (c.shape[1], y * k), (255, 0, 255), 1)
    cv2.putText(c, str(y0 + y), (2, y * k - 3), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 0, 255), 1)
cv2.imwrite(dst, c)
