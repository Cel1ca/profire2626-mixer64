// Usage: pngdiff a.png b.png — number of differing pixels and their bounding box.
#import <Cocoa/Cocoa.h>
int main(int c, char **v) { @autoreleasepool { NSBitmapImageRep *a = (id)[NSBitmapImageRep imageRepWithContentsOfFile:@(v[1])], *b = (id)[NSBitmapImageRep imageRepWithContentsOfFile:@(v[2])]; if (a.pixelsWide != b.pixelsWide || a.pixelsHigh != b.pixelsHigh) { puts("sizes differ"); return 1; }
 long n = 0; int x0 = 1e6, y0 = 1e6, x1 = -1, y1 = -1; for (int y = 0; y < a.pixelsHigh; y++) for (int x = 0; x < a.pixelsWide; x++) { NSUInteger p[4] = {0}, q[4] = {0}; [a getPixel:p atX:x y:y]; [b getPixel:q atX:x y:y]; if (memcmp(p, q, sizeof p)) { n++; x0 = MIN(x0, x); x1 = MAX(x1, x); y0 = MIN(y0, y); y1 = MAX(y1, y); } }
 printf("%ld pixels differ, box %d,%d - %d,%d\n", n, x0, y0, x1, y1); } return 0; }
