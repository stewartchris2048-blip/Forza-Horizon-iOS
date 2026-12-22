#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <cstdio>
extern "C" int fhMetalProbe(void);
#define main fhMetalProbe
#include "../tools/cs/metal-probe.mm"
#undef main
