#pragma once
#include <stdint.h>

#define RAZER_REPORT_LEN 90

typedef struct razer_dev razer_dev;

/// Opens the first USB device matching vendor/product. NULL if none.
razer_dev *razer_open(uint16_t vendor, uint16_t product);

/// Sends a 90-byte report and reads the 90-byte reply. Returns 0 on success, else an IOReturn.
int razer_transfer(razer_dev *dev, const uint8_t *request, uint8_t *response);

void razer_close(razer_dev *dev);

/// Calls cb(ctx, 1) on attach (also for devices already present) and cb(ctx, 0) on detach,
/// on the main run loop. Returns 0 on success.
int razer_watch(uint16_t vendor, uint16_t product, void (*cb)(void *ctx, int attached), void *ctx);
