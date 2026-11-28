#include <BLEDevice.h>
#include <BLEAdvertising.h>

namespace {
constexpr char kServiceUuid[] = "CBB44291-EC02-435F-BF96-56A809BD2C17";
}

void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println("BLE tracker starting");

  // The built-in API requires a device-name argument; keep it empty so no
  // readable local name is published.
  BLEDevice::init("");

  BLEAdvertising *advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(kServiceUuid);
  advertising->setScanResponse(false);
  advertising->setAdvertisementType(ADV_TYPE_NONCONN_IND);
  if (advertising->start()) {
    Serial.print("BLE advertising start request accepted for service UUID: ");
    Serial.println(kServiceUuid);
  } else {
    Serial.println("BLE advertising start request rejected");
  }
}

void loop() {
  delay(1000);
}
