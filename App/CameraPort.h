#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>
BOOL VCOpenCamera(void);
void VCWriteFrame(CVPixelBufferRef _Nonnull pixel);
void VCCloseCamera(void);
