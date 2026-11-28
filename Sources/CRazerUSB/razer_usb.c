// Minimal IOKit transport for Razer HID-over-control-transfer reports.
// Ported from librazermacos (razercommon.c / razerdevice.c), trimmed to one device.
#include "razer_usb.h"

#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

struct razer_dev {
    IOUSBDeviceInterface **iface;
    int opened;
};

static CFMutableDictionaryRef matching(uint16_t vendor, uint16_t product) {
    CFMutableDictionaryRef dict = IOServiceMatching(kIOUSBDeviceClassName);
    if (!dict) return NULL;
    int32_t v = vendor, p = product;
    CFNumberRef vn = CFNumberCreate(NULL, kCFNumberSInt32Type, &v);
    CFNumberRef pn = CFNumberCreate(NULL, kCFNumberSInt32Type, &p);
    CFDictionarySetValue(dict, CFSTR(kUSBVendorID), vn);
    CFDictionarySetValue(dict, CFSTR(kUSBProductID), pn);
    CFRelease(vn);
    CFRelease(pn);
    return dict;
}

razer_dev *razer_open(uint16_t vendor, uint16_t product) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, matching(vendor, product));
    if (!service) return NULL;

    IOCFPlugInInterface **plugin = NULL;
    SInt32 score;
    kern_return_t kr = IOCreatePlugInInterfaceForService(
        service, kIOUSBDeviceUserClientTypeID, kIOCFPlugInInterfaceID, &plugin, &score);
    IOObjectRelease(service);
    if (kr != kIOReturnSuccess || !plugin) return NULL;

    IOUSBDeviceInterface **iface = NULL;
    HRESULT hr = (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&iface);
    (*plugin)->Release(plugin);
    if (hr || !iface) return NULL;

    razer_dev *dev = calloc(1, sizeof *dev);
    dev->iface = iface;
    // Control requests on EP0 work without exclusive access; open when we can (as librazermacos does).
    dev->opened = (*iface)->USBDeviceOpen(iface) == kIOReturnSuccess;
    return dev;
}

static IOReturn control(razer_dev *dev, int in, uint8_t *data) {
    IOUSBDevRequest req = {
        .bmRequestType = in ? USBmakebmRequestType(kUSBIn, kUSBClass, kUSBInterface)    // 0xA1
                            : USBmakebmRequestType(kUSBOut, kUSBClass, kUSBInterface),  // 0x21
        .bRequest = in ? 0x01 : 0x09,  // HID GET_REPORT / SET_REPORT
        .wValue = 0x0300,              // feature report, id 0
        .wIndex = 0,
        .wLength = RAZER_REPORT_LEN,
        .pData = data,
    };
    return (*dev->iface)->DeviceRequest(dev->iface, &req);
}

int razer_transfer(razer_dev *dev, const uint8_t *request, uint8_t *response) {
    uint8_t buf[RAZER_REPORT_LEN];
    memcpy(buf, request, RAZER_REPORT_LEN);
    IOReturn r = control(dev, 0, buf);
    if (r != kIOReturnSuccess) return r;
    for (int attempt = 0; attempt < 4; attempt++) {
        usleep(600 * (attempt + 1));
        r = control(dev, 1, response);
        if (r != kIOReturnSuccess || response[0] != 0x01) break;  // 0x01 = busy, read again
    }
    return r;
}

void razer_close(razer_dev *dev) {
    if (!dev) return;
    if (dev->opened) (*dev->iface)->USBDeviceClose(dev->iface);
    (*dev->iface)->Release(dev->iface);
    free(dev);
}

static void (*watch_cb)(void *, int);
static void *watch_ctx;

static void drain(void *attached, io_iterator_t it) {
    io_service_t s;
    int any = 0;
    while ((s = IOIteratorNext(it))) {
        IOObjectRelease(s);
        any = 1;
    }
    if (any && watch_cb) watch_cb(watch_ctx, attached != NULL);
}

int razer_watch(uint16_t vendor, uint16_t product, void (*cb)(void *ctx, int attached), void *ctx) {
    watch_cb = cb;
    watch_ctx = ctx;
    IONotificationPortRef port = IONotificationPortCreate(kIOMainPortDefault);
    CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port), kCFRunLoopDefaultMode);

    io_iterator_t added, removed;
    kern_return_t kr = IOServiceAddMatchingNotification(
        port, kIOFirstMatchNotification, matching(vendor, product), drain, (void *)1, &added);
    if (kr != KERN_SUCCESS) return kr;
    kr = IOServiceAddMatchingNotification(
        port, kIOTerminatedNotification, matching(vendor, product), drain, NULL, &removed);
    if (kr != KERN_SUCCESS) return kr;
    drain(NULL, removed);
    drain((void *)1, added);  // arms the notification and reports an already-connected device
    return 0;
}
