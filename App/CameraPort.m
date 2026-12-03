#import "CameraPort.h"
#import <CoreMediaIO/CMIOHardware.h>
#import <CoreMedia/CoreMedia.h>

static CMIODeviceID device;
static CMIOStreamID sink;
static CMSimpleQueueRef queue;

static NSData *readIDs(CMIOObjectID object, CMIOObjectPropertySelector selector) {
    CMIOObjectPropertyAddress address = { selector, kCMIOObjectPropertyScopeGlobal, kCMIOObjectPropertyElementMain };
    UInt32 size = 0, used = 0;
    if (CMIOObjectGetPropertyDataSize(object, &address, 0, NULL, &size) || !size) return nil;
    NSMutableData *data = [NSMutableData dataWithLength:size];
    if (CMIOObjectGetPropertyData(object, &address, 0, NULL, size, &used, data.mutableBytes)) return nil;
    data.length = used;
    return data;
}
static void changed(CMIOStreamID stream, void *token, void *info) {}

BOOL VCOpenCamera(void) {
    NSData *ids = readIDs(kCMIOObjectSystemObject, kCMIOHardwarePropertyDevices);
    const CMIODeviceID *devices = ids.bytes;
    for (NSUInteger i = 0; i < ids.length / sizeof(*devices); i++) {
        CFStringRef uid = NULL;
        UInt32 used = 0;
        CMIOObjectPropertyAddress address = { kCMIODevicePropertyDeviceUID, kCMIOObjectPropertyScopeGlobal, kCMIOObjectPropertyElementMain };
        if (CMIOObjectGetPropertyData(devices[i], &address, 0, NULL, sizeof(uid), &used, &uid) || !uid) continue;
        BOOL match = CFStringCompare(uid, CFSTR("E2702014-C754-4E63-B0B4-8661D0CC7EDB"), kCFCompareCaseInsensitive) == kCFCompareEqualTo;
        CFRelease(uid);
        if (!match) continue;
        NSData *streams = readIDs(devices[i], kCMIODevicePropertyStreams);
        if (streams.length < 2 * sizeof(CMIOStreamID)) continue;
        sink = ((const CMIOStreamID *)streams.bytes)[1];
        if (CMIOStreamCopyBufferQueue(sink, changed, NULL, &queue) || !queue) return NO;
        if (CMIODeviceStartStream(devices[i], sink)) { CFRelease(queue); queue = NULL; return NO; }
        device = devices[i];
        return YES;
    }
    return NO;
}
void VCWriteFrame(CVPixelBufferRef pixel) {
    if (!queue || CMSimpleQueueGetCount(queue) >= CMSimpleQueueGetCapacity(queue)) return;
    CMVideoFormatDescriptionRef desc = NULL;
    if (CMVideoFormatDescriptionCreateForImageBuffer(NULL, pixel, &desc)) return;
    CMSampleTimingInfo timing = { CMTimeMake(1,15), CMClockGetTime(CMClockGetHostTimeClock()), kCMTimeInvalid };
    CMSampleBufferRef sample = NULL;
    if (!CMSampleBufferCreateForImageBuffer(NULL, pixel, true, NULL, NULL, desc, &timing, &sample)) {
        if (CMSimpleQueueEnqueue(queue, sample)) CFRelease(sample);
    }
    CFRelease(desc);
}
void VCCloseCamera(void) {
    if (device) CMIODeviceStopStream(device, sink);
    if (queue) CFRelease(queue);
    queue = NULL;
    device = 0;
}
